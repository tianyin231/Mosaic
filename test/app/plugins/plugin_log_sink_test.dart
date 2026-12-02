import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/app/plugins/plugin_module.dart';
import 'package:mosaic/core/module/plugin_logs.dart';

/// 插件的日志：同时交给 App 的日志和调试日志面板（P4-5a）
void main() {
  late PluginLogBook book;
  late List<LogRecord> forwarded;
  late PluginLogSink sink;

  setUp(() {
    book = PluginLogBook();
    addTearDown(book.dispose);
    forwarded = [];
    final app = Logger('module.test_sink');
    final sub = Logger.root.onRecord
        .where((r) => r.loggerName == app.fullName)
        .listen(forwarded.add);
    addTearDown(sub.cancel);
    sink = PluginLogSink(id: 'notes', book: book, forward: app);
    addTearDown(sink.close);
  });

  test('正式版（App 只记警告以上）也记下 console.log', () {
    final before = Logger.root.level;
    Logger.root.level = Level.WARNING;
    addTearDown(() => Logger.root.level = before);
    sink.log
      ..info('你好')
      ..severe('出错了');
    expect([for (final e in book.entries('notes')) e.message], ['你好', '出错了']);
    // App 的日志照常按自己的级别过滤
    expect([for (final r in forwarded) r.message], ['出错了']);
  });

  test('级别：severe 以上是错误，warning 是注意，其余是信息；带上错误内容', () {
    sink.log
      ..fine('细节')
      ..info('一')
      ..warning('请求失败', 'SocketException')
      ..severe('停下了')
      ..shout('很严重');
    expect(
      [for (final e in book.entries('notes')) e.level],
      [
        PluginLogLevel.info,
        PluginLogLevel.info,
        PluginLogLevel.warning,
        PluginLogLevel.error,
        PluginLogLevel.error,
      ],
    );
    expect(book.entries('notes')[2].message, '请求失败：SocketException');
  });

  test('关掉以后不再记', () async {
    await sink.close();
    sink.log.info('关掉以后');
    expect(book.entries('notes'), isEmpty);
  });
}
