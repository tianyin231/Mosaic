import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/engine/jsf_engine.dart';
import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/app/plugins/plugin_notifications.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/plugin_logs.dart';
import 'package:mosaic/core/services/media/audio_focus.dart';
import 'package:mosaic/core/services/media/media_session.dart';
import 'package:mosaic/core/services/media/playback_coordinator.dart';
import 'package:mosaic/core/services/notifications/system_notifications.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';

import '../../helpers/fake_media.dart';
import '../../helpers/images.dart';
import '../../helpers/js_engine.dart';
import '../../helpers/notifications.dart';
import '../../helpers/plugins.dart';

/// 图片的宽高
Future<(int, int)> sizeOf(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final size = (frame.image.width, frame.image.height);
  frame.image.dispose();
  codec.dispose();
  return size;
}

/// 一个插件实例的接口和权限（docs/plugins/api.md、permissions.md）
void main() {
  // 解码图片要用
  TestWidgetsFlutterBinding.ensureInitialized();
  group('插件实例', _tests, skip: skipWithoutJsEngine);
}

void _tests() {
  late MemoryKeyValueStore store;
  late List<String> toasts;
  late List<Uri> fetched;
  late List<String> copied;
  late DateTime now;
  late Directory dir;
  late FakeSystemNotifications system;
  late PluginNotifications notifications;
  late FakeMediaSession session;
  late FakeAudioFocus focus;
  late PlaybackCoordinator playback;

  /// 插件创建的播放引擎（没放过声音时是空的）
  late List<FakeMediaPlayer> players;

  /// 选择框：下一次给什么；记下怎么问的
  late Future<PickedPluginFile?> Function() pick;
  late List<(String title, PluginPickKind kind, List<String> types)> asked;

  setUp(() {
    store = MemoryKeyValueStore();
    toasts = [];
    fetched = [];
    copied = [];
    now = DateTime(2026);
    asked = [];
    pick = () async => null;
    system = FakeSystemNotifications();
    notifications = PluginNotifications(
      system: system,
      settings: SettingsService(store).scope('shell'),
      now: () => now,
    );
    session = FakeMediaSession();
    focus = FakeAudioFocus();
    playback = PlaybackCoordinator(session: session, focus: focus);
    addTearDown(playback.dispose);
    players = [];
    dir = Directory.systemTemp.createTempSync('mosaic_images_');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  PluginInstance start(
    String js, {
    List<String> permissions = const [],
    Future<String> Function(Uri uri)? fetch,
    String? ui,
    int api = 1,
  }) {
    final manifest = {'api': api, 'permissions': permissions};
    final p = ui == null
        ? testPlugin('notes', manifest: manifest)
        : testPlugin('notes', manifest: manifest, ui: ui);
    final instance = PluginInstance(
      manifest: p.manifest,
      services: PluginServices(
        l10n: pluginL10n,
        createEngine: JsfEngine.new,
        fetch: (uri) {
          fetched.add(uri);
          return fetch?.call(uri) ?? Future.value('内容');
        },
        toast: toasts.add,
        copy: copied.add,
        pickFile: ({required title, required kind, types = const []}) {
          asked.add((title, kind, types));
          return pick();
        },
        notifications: notifications,
        playback: playback,
        createPlayer: () {
          final p = FakeMediaPlayer();
          players.add(p);
          return p;
        },
        logs: PluginLogBook(),
        now: () => now,
      ),
      images: PluginImages(Directory('${dir.path}/images')),
      // 改小：测试里不用造 100 MB 的文件
      sounds: PluginSounds(Directory('${dir.path}/sounds'), maxBytes: 4096),
      settings: SettingsService(store).scope('notes'),
      log: appLogger('test'),
    )..start(ui: p.files['ui.rfwtxt'], script: js);
    addTearDown(instance.dispose);
    return instance;
  }

  Future<void> turn() => Future<void>.delayed(const Duration(milliseconds: 30));

  /// 等到 [done] 成立，最多 2 秒（真的时间）。脚本的 Promise 要来回好几步，
  /// 全部测试一起跑、机器忙的时候 [turn] 的 30 毫秒不一定够
  Future<void> until(bool Function() done) async {
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (!done() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  List<String> problems(PluginInstance i) => i.status.value.problems;

  /// 脚本把结果用 toast 说出来
  test('事件：带参数，能处理异步', () async {
    final i = start(
      'mosaic.on("add", async (a) => { await null; mosaic.toast(a.by + a.text); });',
    )..dispatch('add', {'by': 2, 'text': "'\"\\\n</script>"});
    await turn();
    expect(toasts, ["2'\"\\\n</script>"]);
    expect(problems(i), isEmpty);
  });

  test('事件的参数不会被当成代码', () {
    start('mosaic.on("x", (a) => mosaic.toast(a.v));')
      ..dispatch('x', {'v': '"); mosaic.toast("注入'})
      ..dispatch('x"); mosaic.toast("注入', {});
    expect(toasts, ['"); mosaic.toast("注入']);
  });

  test('命令；没有处理的事件、命令算错误', () {
    final i = start('mosaic.onCommand("go", () => mosaic.toast("走"));')
      ..runCommand('go')
      ..runCommand('nope')
      ..dispatch('nope', {})
      ..dispatch('toString', {});
    expect(toasts, ['走']);
    expect(problems(i), hasLength(3));
    expect(problems(i).first, contains('nope'));
  });

  test('setState：给界面的数据；null 说清楚是哪一项', () {
    final i = start(
      'mosaic.setState({ a: 1, b: { c: ["x"] } });\n'
      'mosaic.setState({ ok: true, bad: { x: [null] }, gone: null });\n'
      'mosaic.setState("不是对象");',
    );
    Object? got;
    i.content.subscribe(['b', 'c', 0], (v) => got = v);
    expect(i.content.subscribe(['a'], (_) {}), 1);
    expect(i.content.subscribe(['b', 'c', 0], (v) => got = v), 'x');
    expect(i.content.subscribe(['ok'], (_) {}), true);
    expect(problems(i), hasLength(3));
    expect(problems(i)[0], contains('bad'));
    expect(problems(i)[1], contains('gone'));
    i.content.update('b', <String, Object?>{
      'c': <Object?>['y'],
    });
    expect(got, 'y');
  });

  group('存储', () {
    test('存了能读，重新启动以后还在，存在自己的命名空间里', () {
      start(
        'mosaic.storage.set("list", [1, { a: "b" }]);',
        permissions: ['storage'],
      );
      expect(store.keys, ['notes.data.list']);
      start(
        'mosaic.toast(JSON.stringify(mosaic.storage.get("list")) + '
        'typeof mosaic.storage.get("没有"));',
        permissions: ['storage'],
      );
      expect(toasts, ['[1,{"a":"b"}]undefined']);
    });

    test('没有权限：读不到、写不进去，说清楚', () {
      store = MemoryKeyValueStore({'notes.data.a': '"秘密"'});
      final i = start(
        'mosaic.storage.set("b", 1); mosaic.toast(String(mosaic.storage.get("a")));',
      );
      expect(toasts, ['undefined']);
      expect(store.keys, ['notes.data.a']);
      expect(problems(i), hasLength(2));
      expect(problems(i).first, contains('「storage」'));
    });

    test('读不到别的命名空间', () {
      store = MemoryKeyValueStore({
        'shell.themeMode': 'dark',
        'music.data.a': '1',
      });
      start(
        'for (const k of ["shell.themeMode", "../shell.themeMode", "music.data.a"])'
        ' mosaic.toast(String(mosaic.storage.get(k)));',
        permissions: ['storage'],
      );
      expect(toasts, ['undefined', 'undefined', 'undefined']);
    });
  });

  group('联网', () {
    test('拿到内容', () async {
      start(
        'mosaic.fetch("https://example.com/a").then((t) => mosaic.toast(t));',
        permissions: ['network'],
      );
      await turn();
      expect(toasts, ['内容']);
      expect(fetched, [Uri.parse('https://example.com/a')]);
    });

    test('没有权限：不发请求，抛出错误', () async {
      final i = start(
        'mosaic.fetch("https://example.com").catch((e) => mosaic.toast(e.message));',
      );
      await turn();
      expect(fetched, isEmpty);
      expect(toasts.single, contains('「network」'));
      expect(problems(i).single, contains('「network」'));
    });

    test('只能 http / https', () async {
      start(
        'for (const u of ["file:///etc/passwd", "ftp://a.b", "https://", "abc"])'
        ' mosaic.fetch(u).catch((e) => mosaic.toast("拒绝"));',
        permissions: ['network'],
      );
      await turn();
      expect(fetched, isEmpty);
      expect(toasts, ['拒绝', '拒绝', '拒绝', '拒绝']);
    });

    test('失败：原因交给脚本；没接住的显示成错误', () async {
      final i = start(
        'mosaic.fetch("https://a.b").catch((e) => mosaic.toast(e.message));\n'
        'mosaic.fetch("https://c.d");',
        permissions: ['network'],
        fetch: (_) async => throw const HttpException('HTTP 404'),
      );
      await turn();
      expect(toasts, ['HTTP 404']);
      expect(problems(i).single, contains('HTTP 404'));
    });

    test('关掉以后才回来：什么也不做', () async {
      final i = start(
        'mosaic.fetch("https://a.b").then(() => mosaic.toast("晚了"));',
        permissions: ['network'],
        fetch: (_) =>
            Future.delayed(const Duration(milliseconds: 20), () => '内容'),
      );
      await turn();
      i.dispose();
      await turn();
      expect(toasts.length, lessThanOrEqualTo(1));
    });
  });

  group('定时器', () {
    PluginInstance timers(String js) =>
        start(js, permissions: ['timer'], api: 2);

    test('到时间跑一次，带参数；可以取消', () async {
      final i = timers(
        'setTimeout((a, b) => mosaic.toast(a + b), 20, "甲", "乙");\n'
        'const id = setTimeout(() => mosaic.toast("不该跑"), 20);\n'
        'clearTimeout(id); clearTimeout(id); clearTimeout(12345);',
      );
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(toasts, ['甲乙']);
      expect(problems(i), isEmpty);
    });

    test('重复的：自己停', () async {
      timers(
        'let n = 0;\n'
        'const id = setInterval(() => {\n'
        '  mosaic.toast(String(++n)); if (n === 2) clearInterval(id);\n'
        '}, 100);',
      );
      await Future<void>.delayed(const Duration(milliseconds: 520));
      expect(toasts, ['1', '2']);
    });

    test('重复的最短 0.1 秒', () async {
      timers('setInterval(() => mosaic.toast("x"), 1);');
      await Future<void>.delayed(const Duration(milliseconds: 360));
      expect(toasts.length, inInclusiveRange(1, 4));
    });

    test('没有权限、接口版本是 1：不能用', () async {
      final i = start('setTimeout(() => mosaic.toast("x"), 10);', api: 2);
      await turn();
      expect(toasts, isEmpty);
      expect(problems(i).single, contains('「timer」'));

      final old = start(
        'mosaic.toast(typeof setTimeout + typeof mosaic.copy);',
      );
      expect(toasts, ['undefinedundefined']);
      expect(problems(old), isEmpty);
    });

    test('太多了：多的不跑，说清楚', () async {
      final i = timers(
        'for (let n = 0; n < 40; n++) setTimeout(() => mosaic.toast("x"), 20);',
      );
      expect(problems(i), hasLength(8));
      expect(problems(i).first, contains('32'));
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(toasts, hasLength(32));
    });

    test('关掉、卡住以后不再跑', () async {
      final i = timers('setInterval(() => mosaic.toast("x"), 100);');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      i.dispose();
      final n = toasts.length;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(toasts.length, n);

      toasts.clear();
      final j = timers(
        'setInterval(() => mosaic.toast("x"), 100);\n'
        'setTimeout(() => { while (true) {} }, 20);',
      );
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      expect(j.status.value.stopped, pluginL10n.shell_pluginHung);
      final m = toasts.length;
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(toasts.length, m);
    });

    test('写错了：错误显示，别的定时器照跑', () async {
      final i = timers(
        'setTimeout(() => notDefined(), 10);\n'
        'setTimeout(() => mosaic.toast("好"), 60);\n'
        'try { setTimeout("代码", 10); } catch (e) { mosaic.toast("要函数"); }',
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(toasts, ['要函数', '好']);
      expect(problems(i).single, contains('notDefined'));
    });

    test('一直很忙：停下来', () async {
      // 每次跑 0.4 秒左右（不到 1 秒，不会被打断），一直重复
      final i = timers(
        'setInterval(() => { const t = Date.now(); while (Date.now() - t < 400) {} }, 100);',
      );
      final sw = Stopwatch()..start();
      while (i.isRunning && sw.elapsed < const Duration(seconds: 15)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(i.status.value.stopped, pluginL10n.shell_pluginBusy);
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  group('复制', () {
    const js =
        'mosaic.on("copy", (a) => mosaic.toast(String(mosaic.copy(a.text))));';

    test('点了之后能写', () {
      start(
        js,
        permissions: ['clipboardWrite'],
        api: 2,
      ).dispatch('copy', {'text': '内容'});
      expect(copied, ['内容']);
      expect(toasts, ['true']);
    });

    test('没点过、点了很久：不能写（不能在后台偷偷换掉剪贴板）', () async {
      final i = start(
        'mosaic.copy("一启动就写");\n'
        'let later; mosaic.on("arm", () => {}); mosaic.on("x", () => {});\n'
        'setInterval(() => mosaic.copy("后台写"), 100);',
        permissions: ['clipboardWrite', 'timer'],
        api: 2,
      );
      expect(copied, isEmpty);
      expect(problems(i).single, contains('点了之后'));
      i.dispatch('arm', {});
      now = now.add(PluginInstance.tapWindow + const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(copied, isEmpty);
    });

    test('点了之后等一会儿（联网拿到结果）还能写', () async {
      start(
        'mosaic.on("go", async () => mosaic.copy(await mosaic.fetch("https://a.b")));',
        permissions: ['clipboardWrite', 'network'],
        api: 2,
      ).dispatch('go', {});
      now = now.add(const Duration(seconds: 2));
      await turn();
      expect(copied, ['内容']);
    });

    test('没有权限、太长', () {
      final i = start(js, api: 2)..dispatch('copy', {'text': 'x'});
      expect(problems(i).single, contains('「clipboardWrite」'));
      final j = start(js, permissions: ['clipboardWrite'], api: 2)
        ..dispatch('copy', {'text': 'x' * 100001});
      expect(problems(j).single, contains('太长'));
      expect(copied, isEmpty);
      expect(toasts, ['false', 'false']);
    });

    test('读不到剪贴板', () {
      start(
        'mosaic.toast([typeof mosaic.paste, typeof mosaic.clipboard, typeof navigator].join());',
        permissions: ['clipboardWrite'],
        api: 2,
      );
      expect(toasts, ['undefined,undefined,undefined']);
    });
  });

  PickedPluginFile fileOf(
    List<int> bytes, {
    String name = 'a.txt',
    int? size,
  }) => PickedPluginFile(
    name: name,
    length: size ?? bytes.length,
    read: () async => Uint8List.fromList(bytes),
  );

  PluginInstance files(String js, {List<String>? permissions}) =>
      start(js, permissions: permissions ?? ['pickFile'], api: 3);

  group('选文件', () {
    const js =
        'mosaic.on("open", async (a) => {\n'
        '  try {\n'
        '    const f = await mosaic.pickFile({ types: a.types });\n'
        '    if (!f) return mosaic.toast("取消");\n'
        '    mosaic.toast(Object.keys(f).sort().join() + "|" + f.name + "|" + f.size);\n'
        '    mosaic.toast(await f.text());\n'
        '  } catch (e) { mosaic.toast("失败：" + e.message); }\n'
        '});';

    test('选了才给，只有名字、大小、内容，没有路径', () async {
      pick = () async => fileOf(utf8.encode('你好\n"引号"'), name: '笔记.txt');
      files(js).dispatch('open', {
        'types': ['txt', '.MD', '../x', 'a b', ''],
      });
      await turn();
      expect(toasts, ['name,size,text|笔记.txt|15', '你好\n"引号"']);
      expect(asked.single.$1, contains('插件 notes'));
      expect(asked.single.$2, PluginPickKind.file);
      // 写得不对的扩展名不要
      expect(asked.single.$3, ['txt', 'md']);
    });

    test('取消；GBK 的也能读', () async {
      final i = files(js)..dispatch('open', {});
      await until(() => toasts.isNotEmpty);
      expect(toasts, ['取消']);
      pick = () async => fileOf([0xd6, 0xd0, 0xce, 0xc4]);
      i.dispatch('open', {});
      await until(() => toasts.length >= 3);
      expect(toasts.last, '中文');
    });

    test('太大不读、二进制不给', () async {
      var reads = 0;
      pick = () async => PickedPluginFile(
        name: 'big.txt',
        length: PluginInstance.maxTextBytes + 1,
        read: () async {
          reads++;
          return Uint8List(0);
        },
      );
      final i = files(js)..dispatch('open', {});
      await turn();
      expect(toasts.last, contains('太大'));
      expect(reads, 0);

      // 系统没说大小：读完再看一次
      pick = () async => PickedPluginFile(
        name: 'big.txt',
        length: null,
        read: () async => Uint8List(PluginInstance.maxTextBytes + 1),
      );
      i.dispatch('open', {});
      await turn();
      expect(toasts.last, contains('太大'));

      pick = () async => fileOf([1, 0, 2]);
      i.dispatch('open', {});
      await turn();
      expect(toasts.last, contains('不是文本'));
    });

    test('没有权限、没点过：不弹选择框', () async {
      final i = files(js, permissions: [])..dispatch('open', {});
      await turn();
      expect(problems(i).single, contains('「pickFile」'));
      expect(toasts.single, contains('「pickFile」'));

      final j = files(
        'mosaic.pickFile().catch((e) => mosaic.toast(e.message));',
      );
      await turn();
      expect(problems(j).single, contains('点了之后'));
      expect(asked, isEmpty);
    });

    test('一次只有一个选择框', () async {
      final gate = Completer<PickedPluginFile?>();
      pick = () => gate.future;
      files(js)
        ..dispatch('open', {})
        ..dispatch('open', {});
      await turn();
      expect(asked, hasLength(1));
      expect(toasts.single, contains('已经有一个'));
      gate.complete(null);
      await turn();
      expect(toasts.last, '取消');
    });

    test('猜编号读不到没选过的', () async {
      files(
        'mosaic.on("x", async () => {\n'
        '  for (const n of [0, 1, 2, "1", -1]) {\n'
        '    const f = await mosaic.pickFile(); \n'
        '    mosaic.toast(String(f));\n'
        '  }\n'
        '});',
      ).dispatch('x', {});
      await turn();
      // 取消时拿不到任何句柄，也没有按编号读的接口
      expect(toasts.toSet(), {'null'});
    });

    test('读的时候出错：不崩，只说失败', () async {
      pick = () async => PickedPluginFile(
        name: 'a',
        length: 1,
        read: () async => throw const FileSystemException('/秘密/路径'),
      );
      files(js).dispatch('open', {});
      await turn();
      expect(toasts.last, contains('失败'));
      expect(toasts.last, isNot(contains('秘密')));
    });

    test('接口版本低：没有这些', () {
      start(
        'mosaic.toast(typeof mosaic.pickFile + typeof mosaic.images);',
        api: 2,
      );
      expect(toasts, ['undefinedundefined']);
    });
  });

  group('图片', () {
    const js =
        'mosaic.on("pick", async () => {\n'
        '  try { mosaic.toast("得到 " + typeof (await mosaic.images.pick())); }\n'
        '  catch (e) { mosaic.toast("失败：" + e.message); }\n'
        '});\n'
        'mosaic.on("list", async () => mosaic.toast("有 " + (await mosaic.images.list()).length));\n'
        'mosaic.on("remove", async (a) => { await mosaic.images.remove(a.id); mosaic.toast("删了"); });';

    Future<void> settled() =>
        Future<void>.delayed(const Duration(milliseconds: 250));

    test('存缩小的副本，只给 id', () async {
      pick = () async => fileOf(await makePng(3000, 1500), name: '照片.png');
      final i = files(js)..dispatch('pick', {});
      // 大图缩小要一会儿
      for (var n = 0; n < 50 && toasts.isEmpty; n++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(toasts, ['得到 string']);
      expect(asked.single.$2, PluginPickKind.image);
      final ids = await i.images.list();
      final saved = await i.images.file(ids.single)!.readAsBytes();
      expect(await sizeOf(saved), (PluginImages.maxSide, 600));
      i.dispatch('list', {});
      await settled();
      i.dispatch('remove', {'id': ids.single});
      await settled();
      expect(toasts.skip(1), ['有 1', '删了']);
      expect(await i.images.list(), isEmpty);
    });

    test('不是图片、太大、没有权限', () async {
      pick = () async => fileOf(utf8.encode('不是图片'));
      final i = files(js)..dispatch('pick', {});
      await settled();
      expect(toasts.last, contains('打不开'));
      pick = () async => fileOf([1], size: PluginInstance.maxImageBytes + 1);
      i.dispatch('pick', {});
      await settled();
      expect(toasts.last, contains('太大'));
      expect(await i.images.list(), isEmpty);
      // 不留下写到一半的
      final left = Directory('${dir.path}/images');
      expect(
        left.existsSync() ? left.listSync() : const <FileSystemEntity>[],
        isEmpty,
      );

      files(js, permissions: []).dispatch('pick', {});
      await settled();
      expect(toasts.last, contains('「pickFile」'));
      expect(asked, hasLength(2));
    });

    test('选的时候插件关掉了：不留下图片', () async {
      final gate = Completer<PickedPluginFile?>();
      pick = () => gate.future;
      final i = files(js)..dispatch('pick', {});
      await turn();
      i.dispose();
      gate.complete(fileOf(await makePng(10, 10)));
      await settled();
      expect(await i.images.list(), isEmpty);
    });

    test('id 拼不出别处的路径：读不到、删不掉', () async {
      final secret = File('${dir.path}/secret.png')..writeAsBytesSync([1]);
      final i = files(js);
      for (final id in [
        '../secret',
        r'..\secret',
        '/etc/passwd',
        '',
        '.',
        'a' * 36 + '/../../secret',
      ]) {
        expect(i.images.file(id), isNull, reason: id);
        i.dispatch('remove', {'id': id});
      }
      await settled();
      expect(secret.existsSync(), isTrue);
      expect(await i.images.list(), isEmpty);
    });

    test('脚本拿不到图片内容', () async {
      files('mosaic.toast(Object.keys(mosaic.images).sort().join());');
      expect(toasts, ['list,pick,remove']);
    });
  });

  group('通知', () {
    /// 脚本里的 Date.now() 是真的时间，这里也用真的
    PluginInstance notifier(String js, {List<String>? permissions}) {
      now = DateTime.now();
      return start(js, permissions: permissions ?? ['notification'], api: 4);
    }

    int msLater(Duration d) => DateTime.now().add(d).millisecondsSinceEpoch;

    test('马上弹：带插件的名字，点了回到这个插件；返回 true', () async {
      notifier(
        'mosaic.notify({ title: " 好了 ", body: "3 个文件" })'
        '.then((r) => mosaic.toast(String(r)));',
      );
      await until(() => toasts.isNotEmpty);
      expect(toasts, ['true']);
      final n = system.shown.values.single;
      expect((n.title, n.body, n.source), ('好了', '3 个文件', '插件 notes'));
      expect(pluginIdFromPayload(n.payload!), 'notes');
    });

    test('不写标题就用插件的名字', () async {
      notifier('mosaic.notify();');
      await until(() => system.shown.isNotEmpty);
      expect(system.shown.values.single.title, '插件 notes');
      expect(system.shown.values.single.body, '');
    });

    test('排到以后：毫秒数、Date 都行；同一个 id 换掉前一条；取消', () async {
      final at = msLater(const Duration(minutes: 25));
      final i = notifier(
        'mosaic.on("a", () => mosaic.notify({ id: "end", title: "到了", at: $at }));\n'
        'mosaic.on("b", () => mosaic.notify({ id: "end", title: "到了", at: new Date(${at + 60000}) }));\n'
        'mosaic.on("c", () => mosaic.notify.cancel("end"));',
      )..dispatch('a', {});
      await until(() => system.scheduled.isNotEmpty);
      expect(system.scheduled.single.$3.millisecondsSinceEpoch, at);
      expect(system.shown, isEmpty);
      i.dispatch('b', {});
      await until(
        () => system.scheduled.any(
          (s) => s.$3.millisecondsSinceEpoch == at + 60000,
        ),
      );
      expect(system.scheduled.single.$3.millisecondsSinceEpoch, at + 60000);
      i.dispatch('c', {});
      await until(() => system.scheduled.isEmpty);
      expect(system.scheduled, isEmpty);
      expect(problems(i), isEmpty);
    });

    test('系统里关掉了：返回 false，不算错', () async {
      system.enabled = false;
      final i = notifier(
        'mosaic.notify({ title: "x" }).then((r) => mosaic.toast(String(r)));',
      );
      await until(() => toasts.isNotEmpty);
      expect(toasts, ['false']);
      expect(problems(i), isEmpty);
    });

    test('没有权限：不弹，说清楚', () async {
      final i = notifier(
        'mosaic.notify({ title: "x" }).catch((e) => mosaic.toast(e.message));',
        permissions: [],
      );
      await until(() => toasts.isNotEmpty);
      expect(system.shown, isEmpty);
      expect(problems(i).single, contains('「notification」'));
      expect(toasts.single, contains('「notification」'));
    });

    test('用错了：时间不对、太长、太远、排太多', () async {
      final far = msLater(const Duration(days: 400));
      final soon = msLater(const Duration(hours: 1));
      final i = notifier(
        'const t = (p) => p.then((r) => mosaic.toast("好 " + r), '
        '(e) => mosaic.toast("错 " + e.name + " " + e.message));\n'
        'mosaic.on("go", async () => {\n'
        '  await t(mosaic.notify({ at: "明天" }));\n'
        '  await t(mosaic.notify({ title: "长".repeat(101) }));\n'
        '  await t(mosaic.notify({ id: "x".repeat(65) }));\n'
        '  await t(mosaic.notify({ at: $far }));\n'
        '  for (let k = 0; k < 9; k++) await t(mosaic.notify({ id: "k" + k, at: $soon }));\n'
        '});',
      )..dispatch('go', {});
      await until(() => toasts.length >= 13);
      expect(toasts, hasLength(13));
      expect(toasts[0], startsWith('错 TypeError'));
      expect(toasts[1], contains('最多 100'));
      expect(toasts[2], contains('64'));
      expect(toasts[3], contains('366 天'));
      expect(toasts.sublist(4, 12), everyElement('好 true'));
      expect(toasts[12], contains('最多 8 条'));
      expect(system.scheduled, hasLength(8));
      expect(system.shown, isEmpty);
      // TypeError 是脚本那边自己抛的；其余四个也显示在界面下面
      expect(problems(i), hasLength(4));
    });

    test('碰不到别的插件的通知', () async {
      now = DateTime.now();
      await notifications.send(
        'pomodoro',
        key: 'end',
        notification: const SystemNotification(title: '番茄'),
        at: now.add(const Duration(minutes: 5)),
      );
      notifier('mosaic.notify.cancel("end"); mosaic.notify({ id: "end" });');
      await until(() => system.shown.isNotEmpty);
      expect(system.scheduled.single.$2.title, '番茄');
      expect(system.shown, hasLength(1));
      expect(system.cancelled, isEmpty);
    });

    test('接口版本低：没有 notify', () {
      start('mosaic.toast(typeof mosaic.notify);', api: 3);
      expect(toasts, ['undefined']);
    });
  });

  group('放声音', () {
    const url = 'https://a.test/1.mp3';

    PluginInstance audio(String js, {List<String>? permissions}) =>
        start(js, permissions: permissions ?? ['audio', 'network'], api: 5);

    /// 别的在放的（比如音乐）
    final music = _OtherClient();

    const play =
        'mosaic.on("go", (a) => mosaic.audio.play({ url: a.url ?? "$url", title: "第 1 集", artist: "播客", loop: a.loop === true })'
        '.then((r) => mosaic.toast("play " + r), (e) => mosaic.toast("错 " + e.message)));\n'
        'mosaic.audio.on("state", (s) => mosaic.toast("state " + s.playing + " " + s.duration));\n'
        'mosaic.audio.on("ended", () => mosaic.audio.play({ url: "https://a.test/2.mp3" })'
        '.then(() => mosaic.toast("下一集"), (e) => mosaic.toast("错 " + e.message)));\n'
        'mosaic.audio.on("next", () => mosaic.toast("next"));\n'
        'mosaic.audio.on("error", () => mosaic.toast("放不了"));\n';

    test('网址：放出来；系统控制上带插件名；拿到播放权；state 事件', () async {
      final i = audio(play)..dispatch('go', {});
      await until(() => toasts.contains('play true'));
      final p = players.single;
      expect(p.openedPath, url);
      expect(p.isPlaying, isTrue);
      expect(session.shown!.title, '第 1 集');
      expect(session.shown!.artist, '播客 · 插件 notes');
      expect(session.playing, isTrue);
      expect(playback.owner, isNotNull);
      expect(toasts, contains('state true 0'));

      p.emitDuration(const Duration(minutes: 3));
      await until(() => toasts.contains('state true 180000'));
      expect(session.shown!.duration, const Duration(minutes: 3));
      // 放的时候每秒告诉一次进度，不是每次都告诉
      final before = toasts.length;
      p
        ..emitPosition(const Duration(milliseconds: 400))
        ..emitPosition(const Duration(milliseconds: 1100));
      await turn();
      expect(toasts.length, before + 1);
      expect(problems(i), isEmpty);
    });

    test('放之前调的音量也算数', () async {
      audio(
        'mosaic.on("go", async () => { await mosaic.audio.setVolume(0.3); await mosaic.audio.play({ url: "$url" }); mosaic.toast("好"); });',
      ).dispatch('go', {});
      await until(() => toasts.isNotEmpty);
      expect(players.single.volume, 0.3);
    });

    test('网址要联网权限、要是 http / https', () async {
      final i = audio(play, permissions: ['audio'])..dispatch('go', {});
      await until(() => toasts.isNotEmpty);
      expect(toasts.single, contains('「network」'));
      i.dispatch('go', {'url': 'file:///etc/passwd'});
      await until(() => toasts.length > 1);
      expect(toasts.last, startsWith('错 '));
      expect(players, isEmpty);
    });

    test('没有 audio 权限：不放；第 4 版没有 mosaic.audio', () async {
      final i = audio(play, permissions: ['network'])..dispatch('go', {});
      await until(() => toasts.isNotEmpty);
      expect(problems(i).single, contains('「audio」'));
      expect(players, isEmpty);
      start('mosaic.toast(typeof mosaic.audio);', api: 4);
      expect(toasts.last, 'undefined');
    });

    test('不能自己突然出声；放完接下一集可以；被音乐接管后就不行了', () async {
      audio(
        '$play mosaic.audio.play({ url: "$url" }).catch((e) => mosaic.toast("自己放 " + e.message));',
      );
      await until(() => toasts.isNotEmpty);
      expect(toasts.single, contains('点了之后'));
      expect(players, isEmpty);
    });

    test('放完接下一集不用点；音乐接管：插件暂停、之后不能自己接着放', () async {
      final i = audio(play)..dispatch('go', {});
      await until(() => toasts.contains('play true'));
      now = now.add(const Duration(minutes: 1));
      players.single.emitCompleted();
      await until(() => toasts.contains('下一集'));
      expect(players.single.openedPath, 'https://a.test/2.mp3');

      expect(await playback.claim(music), isTrue);
      expect(players.single.isPlaying, isFalse);
      expect(toasts.last, startsWith('state false'));
      players.single.emitCompleted();
      await until(() => toasts.last.startsWith('错 '));
      expect(toasts.last, contains('点了之后'));
      expect(players.single.openedPath, 'https://a.test/2.mp3');
      expect(problems(i).last, contains('点了之后'));
    });

    test('系统控制：暂停、继续、拖进度由 App 做；下一首交给插件', () async {
      audio(play).dispatch('go', {});
      await until(() => toasts.contains('play true'));
      final p = players.single;
      session.send(const MediaPause());
      await turn();
      expect(p.isPlaying, isFalse);
      session.send(const MediaPlay());
      await turn();
      expect(p.isPlaying, isTrue);
      session.send(const MediaSeek(Duration(seconds: 30)));
      await turn();
      expect(p.calls, contains('seek 0:00:30.000000'));
      session.send(const MediaSkipNext());
      await until(() => toasts.contains('next'));
      focus.send(AudioFocusEvent.becomingNoisy);
      await turn();
      expect(p.isPlaying, isFalse);
    });

    test('卡住停下来、释放：声音马上停，交出播放权', () async {
      final i = audio('$play mosaic.on("loop", () => { while (true) {} });')
        ..dispatch('go', {});
      await until(() => toasts.contains('play true'));
      i.dispatch('loop', {});
      await turn();
      expect(i.isRunning, isFalse);
      expect(players.single.disposed, isTrue);
      expect(playback.owner, isNull);
      expect(session.shown, isNull);
    });

    PickedPluginFile soundFile(String name, int size) => PickedPluginFile(
      name: name,
      length: size,
      read: () async => Uint8List(size),
      readStream: () => Stream.value(List.filled(size, 1)),
    );

    const pickJs =
        'mosaic.on("pick", async () => {\n'
        '  try {\n'
        '    const s = await mosaic.audio.pick();\n'
        '    if (!s) return mosaic.toast("取消");\n'
        '    mosaic.toast(Object.keys(s).sort().join() + "|" + s.name);\n'
        '    await mosaic.audio.play({ sound: s.id, loop: true });\n'
        '    const all = await mosaic.audio.sounds();\n'
        '    mosaic.toast("共 " + all.length);\n'
        '  } catch (e) { mosaic.toast("错 " + e.message); }\n'
        '});\n'
        'mosaic.on("removeAll", async () => {\n'
        '  for (const s of await mosaic.audio.sounds()) await mosaic.audio.remove(s.id);\n'
        '  mosaic.toast("删完 " + (await mosaic.audio.sounds()).length);\n'
        '});';

    test('选的音频：存副本、只给 id 和名字；循环放；删掉时先停', () async {
      pick = () async => soundFile('雨声.mp3', 2048);
      final i = audio(pickJs, permissions: ['audio'])..dispatch('pick', {});
      await until(() => toasts.any((t) => t.startsWith('共')));
      expect(toasts, ['id,name|雨声.mp3', '共 1']);
      expect(asked.single.$2, PluginPickKind.audio);
      final p = players.single;
      expect(p.openedPath, startsWith('${dir.path}/sounds/'));
      expect(p.openedPath, endsWith('.mp3'));
      expect(File(p.openedPath!).lengthSync(), 2048);
      expect(p.looping, isTrue);
      expect(session.shown!.title, '雨声.mp3');

      i.dispatch('removeAll', {});
      await until(() => toasts.last.startsWith('删完'));
      expect(toasts.last, '删完 0');
      expect(p.calls, contains('stop'));
      expect(File(p.openedPath!).existsSync(), isFalse);
      expect(playback.owner, isNull);
    });

    test('太大的不存（读到一半超了也不留下半个文件）；猜 id 放不了', () async {
      pick = () async => soundFile('大.mp3', 4097);
      final i = audio(pickJs, permissions: ['audio'])..dispatch('pick', {});
      await until(() => toasts.isNotEmpty);
      expect(toasts.single, contains('100 MB'));

      // 系统没说大小，读的时候才发现
      pick = () async => PickedPluginFile(
        name: '大.mp3',
        length: null,
        read: () async => Uint8List(0),
        readStream: () => Stream.fromIterable([
          List.filled(4096, 0),
          [1],
        ]),
      );
      i.dispatch('pick', {});
      await until(() => toasts.length > 1);
      expect(toasts, hasLength(2));
      expect(toasts.last, contains('100 MB'));
      expect(Directory('${dir.path}/sounds').listSync(), isEmpty);

      start(
        'mosaic.on("x", () => mosaic.audio.play({ sound: "../../plugin" }).catch((e) => mosaic.toast(e.message)));',
        permissions: ['audio'],
        api: 5,
      ).dispatch('x', {});
      await until(() => toasts.length > 2);
      expect(toasts.last, contains('找不到'));
      expect(players, isEmpty);
    });
  });

  group('绕不过去', () {
    test('拿不到底层的通道，改不了 mosaic', () {
      start(
        'mosaic.toast([typeof __mosaicSend, typeof fetch].join());\n'
        'try { mosaic.storage.get = () => 1; } catch (e) {}\n'
        'mosaic = 1;\n'
        'mosaic.toast(typeof mosaic.storage.get);',
      );
      expect(toasts.first, 'undefined,undefined');
    });

    test('改了 JSON 也拿不到数据：权限在 Dart 这边检查', () {
      store = MemoryKeyValueStore({'notes.data.a': '"秘密"'});
      final i = start(
        'JSON.stringify = () => \'{"op":"storageGet","key":"a"}\';\n'
        'JSON.parse = (t) => t;\n'
        'let r; try { r = mosaic.storage.get("a"); } catch (e) { r = "失败"; }\n'
        'mosaic.toast(String(r));',
      );
      expect(toasts.join(), isNot(contains('秘密')));
      expect(problems(i), isNotEmpty);
    });
  });

  group('出错', () {
    test('脚本一开始就出错：界面还在，别的事件还能用', () {
      final i = start('mosaic.on("a", () => mosaic.toast("好")); foo();')
        ..dispatch('a', {});
      expect(problems(i).single, contains("'foo' is not defined"));
      expect(i.isRunning, isTrue);
      expect(toasts, ['好']);
    });

    test('错误只留最近的', () {
      final i = start('');
      for (var n = 0; n < 50; n++) {
        i.dispatch('e$n', {});
      }
      expect(problems(i), hasLength(20));
      expect(problems(i).last, contains('e49'));
    });

    test('界面文件不对：停下来，不跑脚本', () {
      final i = start(
        'mosaic.toast("跑了");',
        ui: 'import core; widget Page = Row();',
      );
      expect(i.isRunning, isTrue);
      final p = testPlugin('notes');
      final broken = PluginInstance(
        manifest: p.manifest,
        services: i.services,
        settings: i.settings,
        images: i.images,
        sounds: i.sounds,
        log: i.log,
      );
      addTearDown(broken.dispose);
      toasts.clear();
      broken.start(ui: '写错了', script: 'mosaic.toast("跑了");');
      expect(broken.status.value.stopped, contains('ui.rfwtxt'));
      expect(broken.hasUi, isFalse);
      expect(toasts, isEmpty);
    });

    test('卡住：停下来，之后的事件不再跑', () async {
      final i = start(
        'mosaic.on("loop", () => { while (true) {} });\n'
        'mosaic.on("a", () => mosaic.toast("还在跑"));',
      );
      var notified = 0;
      i.status.addListener(() => notified++);
      i.dispatch('loop', {});
      expect(i.status.value.stopped, pluginL10n.shell_pluginHung);
      expect(i.isRunning, isFalse);
      expect(notified, 1);
      i.dispatch('a', {});
      await turn();
      expect(toasts, isEmpty);
    });

    test('Promise 里卡住也停下来', () async {
      final i = start('Promise.resolve().then(() => { while (true) {} });');
      await turn();
      expect(i.status.value.stopped, pluginL10n.shell_pluginHung);
    });

    test('释放两次、释放以后触发事件都没事', () {
      final i = start('mosaic.on("a", () => mosaic.toast("x"));');
      i
        ..dispose()
        ..dispose()
        ..dispatch('a', {});
      expect(toasts, isEmpty);
    });
  });
}

class _OtherClient implements PlaybackClient {
  @override
  void onYield() {}

  @override
  void onMediaCommand(MediaCommand command) {}

  @override
  void onAudioFocus(AudioFocusEvent event) {}
}
