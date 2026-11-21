import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/utils/search_match.dart';

void main() {
  test('开头 < 包含 < 只在关键词里', () {
    expect(matchScore('打开', '打开设置'), 0);
    expect(matchScore('设置', '打开设置'), 1);
    expect(matchScore('shezhi', '打开设置', ['settings', 'shezhi']), 2);
  });

  test('不分大小写；空格分开的每个词都要对上', () {
    expect(matchScore('DARK', '切换到深色模式', ['dark mode']), 2);
    expect(matchScore('打开 设置', '打开设置'), 1);
    expect(matchScore('打开 音乐', '打开设置'), isNull);
  });

  test('空的搜索词什么都能对上', () {
    expect(matchScore('  ', '打开设置'), 0);
  });

  test('对不上返回 null', () {
    expect(matchScore('视频', '打开设置', ['settings']), isNull);
  });
}
