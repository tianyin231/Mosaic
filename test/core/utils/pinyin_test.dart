import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/utils/pinyin.dart';

void main() {
  test('常用字的拼音（不带声调，ü 写成 v）', () {
    String py(String s) => pinyinOf(s.runes.first)!;
    expect(py('周'), 'zhou');
    expect(py('杰'), 'jie');
    expect(py('伦'), 'lun');
    expect(py('绿'), 'lv');
    expect(py('晚'), 'wan');
    expect(pinyinOf('a'.runes.first), isNull);
    expect(pinyinOf('，'.runes.first), isNull);
  });

  test('排序：中英文按字母混排，数字和符号在最后', () {
    final names = [
      'Zebra',
      '周杰伦',
      'apple',
      '阿桑',
      '123',
      '林间信号',
      'Mira Sol',
      '#1',
    ];
    names.sort((a, b) => sortKeyOf(a).compareTo(sortKeyOf(b)));
    // 「阿桑」是 a sang，空格排在字母前面，所以在 apple 前面
    expect(names, [
      '阿桑',
      'apple',
      '林间信号',
      'Mira Sol',
      'Zebra',
      '周杰伦',
      '#1',
      '123',
    ]);
  });

  test('分组字母', () {
    expect(sectionOf('周杰伦'), 'Z');
    expect(sectionOf('apple'), 'A');
    expect(sectionOf('  林'), 'L'); // 开头的空格不算
    expect(sectionOf('7 Years'), '#');
    expect(sectionOf(''), '#');
  });

  test('搜索：原文、全拼、首字母都能搜到；每个词都要对上', () {
    final t = PinyinText.of('周杰伦 Jay - 晴天');
    expect(t.matches('周杰'), isTrue);
    expect(t.matches('jay'), isTrue);
    expect(t.matches('zhoujielun'), isTrue);
    expect(t.matches('zjl'), isTrue);
    expect(t.matches('zjl qt'), isTrue);
    expect(t.matches('qingtian'), isTrue);
    expect(t.matches('zjl 雨'), isFalse);
    expect(t.matches(''), isTrue);
    expect(t.full, 'zhoujielunjayqingtian');
    expect(t.initials, 'zjljqt');
  });
}
