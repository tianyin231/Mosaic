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

  setUp(() {
    store = MemoryKeyValueStore();
    toasts = [];
    fetched = [];
  });

  PluginInstance start(
    String js, {
    List<String> permissions = const [],
    Future<String> Function(Uri uri)? fetch,
    String? ui,
  }) {
    final p = ui == null
        ? testPlugin('notes', manifest: {'permissions': permissions})
        : testPlugin('notes', manifest: {'permissions': permissions}, ui: ui);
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
