import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/plugin_logs.dart';

/// 脚本插件的调试日志（P4-5a）
void main() {
  late PluginLogBook book;
  late int changes;

  setUp(() {
    book = PluginLogBook(now: () => DateTime(2026, 12, 2, 9, 5, 7, 42));
    addTearDown(book.dispose);
    changes = 0;
    book.addListener(() => changes++);
  });

  test('按插件分开记，旧的在前；每次变了都通知', () {
    book
      ..add('a', PluginLogLevel.info, '一')
      ..add('b', PluginLogLevel.error, '别人的')
      ..add('a', PluginLogLevel.warning, '二');
    expect([for (final e in book.entries('a')) e.message], ['一', '二']);
    expect(book.entries('b').single.level, PluginLogLevel.error);
    expect(book.entries('c'), isEmpty);
    expect(changes, 3);
  });

  test('最多留 maxEntries 条，丢掉最旧的', () {
    for (var i = 0; i < PluginLogBook.maxEntries + 5; i++) {
      book.add('a', PluginLogLevel.info, '$i');
    }
    final entries = book.entries('a');
    expect(entries, hasLength(PluginLogBook.maxEntries));
    expect(entries.first.message, '5');
    expect(entries.last.message, '${PluginLogBook.maxEntries + 4}');
  });

  test('太长的截掉', () {
    book.add(
      'a',
      PluginLogLevel.info,
      'x' * (PluginLogBook.maxMessageLength + 10),
    );
    expect(
      book.entries('a').single.message,
      '${'x' * PluginLogBook.maxMessageLength}…',
    );
  });

  test('清空：只清这个插件；本来就没有时不通知', () {
    book
      ..add('a', PluginLogLevel.info, '一')
      ..add('b', PluginLogLevel.info, '二');
    changes = 0;
    book.clear('a');
    expect(book.entries('a'), isEmpty);
    expect(book.entries('b'), hasLength(1));
    expect(changes, 1);
    book.clear('a');
    expect(changes, 1);
  });

  test('拿到的列表改不了', () {
    book.add('a', PluginLogLevel.info, '一');
    expect(() => book.entries('a').clear(), throwsUnsupportedError);
  });

  test('复制出来一行一条：时间、级别、内容', () {
    book
      ..add('a', PluginLogLevel.info, '开始')
      ..add('a', PluginLogLevel.error, '出错了');
    expect(
      formatPluginLogs(book.entries('a')),
      '09:05:07.042 [info] 开始\n09:05:07.042 [error] 出错了',
    );
  });
}
