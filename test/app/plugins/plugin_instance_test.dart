import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/engine/jsf_engine.dart';
import 'package:mosaic/app/plugins/plugin_instance.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';

import '../../helpers/js_engine.dart';
import '../../helpers/plugins.dart';

/// 一个插件实例的接口和权限（docs/plugins/api.md、permissions.md）
void main() {
  group('插件实例', _tests, skip: skipWithoutJsEngine);
}

void _tests() {
  late MemoryKeyValueStore store;
  late List<String> toasts;
  late List<Uri> fetched;
  late List<String> copied;
  late DateTime now;

  setUp(() {
    store = MemoryKeyValueStore();
    toasts = [];
    fetched = [];
    copied = [];
    now = DateTime(2026);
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
        now: () => now,
      ),
      settings: SettingsService(store).scope('notes'),
      log: appLogger('test'),
    )..start(ui: p.files['ui.rfwtxt'], script: js);
    addTearDown(instance.dispose);
    return instance;
  }

  Future<void> turn() => Future<void>.delayed(const Duration(milliseconds: 30));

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
      now = now.add(PluginInstance.copyWindow + const Duration(seconds: 1));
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
