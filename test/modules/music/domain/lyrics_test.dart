import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/domain/lyrics.dart';

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  test('普通 LRC：信息标签忽略，按时间排', () {
    final l = parseLyrics('''
[ti:晚风停靠]
[ar:林间信号]
[00:12.30]第一句
[00:15.5]第二句
[01:02.345]第三句
''')!;
    expect(l.synced, isTrue);
    expect([for (final x in l.lines) x.text], ['第一句', '第二句', '第三句']);
    expect(
      [for (final x in l.lines) x.time],
      [ms(12300), ms(15500), ms(62345)],
    );
  });

  test('一行好几个时间（副歌重复）；冒号分隔的小数；增强格式的逐字时间去掉', () {
    final l = parseLyrics('''
[00:10.00][00:40.00]副歌
[00:20:50]主歌
[00:30.00]<00:30.00>逐<00:30.50>字
''')!;
    expect(
      [for (final x in l.lines) (x.time, x.text)],
      [
        (ms(10000), '副歌'),
        (ms(20500), '主歌'),
        (ms(30000), '逐字'),
        (ms(40000), '副歌'),
      ],
    );
  });

  test('同一个时间的第二行当翻译', () {
    final l = parseLyrics('''
[00:01.00]Hello
[00:01.00]你好
[00:02.00]World
''')!;
    expect(l.lines, hasLength(2));
    expect(l.lines[0].text, 'Hello');
    expect(l.lines[0].translation, '你好');
    expect(l.lines[1].translation, isNull);
  });

  test('offset：正数让歌词提前；不会早于 0', () {
    final l = parseLyrics('[offset:+500]\n[00:00.30]a\n[00:02.00]b')!;
    expect([for (final x in l.lines) x.time], [Duration.zero, ms(1500)]);
    final later = parseLyrics('[offset:-250]\n[00:01.00]a')!;
    expect(later.lines.single.time, ms(1250));
  });

  test('空的时间行是间奏，保留；只有空行时当没有歌词', () {
    final l = parseLyrics('[00:01.00]a\n[00:05.00]\n[00:09.00]b')!;
    expect([for (final x in l.lines) x.text], ['a', '', 'b']);
    expect(parseLyrics('[00:01.00]\n[00:02.00]'), isNull);
  });

  test('没有时间轴：纯文本，空行整理一下', () {
    final l = parseLyrics('﻿\n\n第一段\n第二行\n\n\n第二段\n\n')!;
    expect(l.synced, isFalse);
    expect([for (final x in l.lines) x.text], ['第一段', '第二行', '', '第二段']);
    expect(l.indexAt(ms(5000)), -1);
    expect(parseLyrics('  \n\n'), isNull);
    expect(parseLyrics('[ti:只有标签]'), isNull);
  });

  test('indexAt：当前该高亮哪一行', () {
    final l = parseLyrics('[00:01.00]a\n[00:03.00]b\n[00:05.00]c')!;
    expect(l.indexAt(ms(500)), -1);
    expect(l.indexAt(ms(1000)), 0);
    expect(l.indexAt(ms(2999)), 0);
    expect(l.indexAt(ms(3000)), 1);
    expect(l.indexAt(ms(99000)), 2);
  });

  test('Windows 换行（\\r\\n）', () {
    final l = parseLyrics('[00:01.00]a\r\n[00:02.00]b\r\n')!;
    expect([for (final x in l.lines) x.text], ['a', 'b']);
  });
}
