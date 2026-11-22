/// 汉字转拼音（不带声调），给排序和搜索用（P2-5，docs/modules/music.md 第 10 节）。
///
/// 对照表从 Unicode 的 Unihan 数据生成（`tools/dev/pinyin/gen_pinyin.py`），覆盖 U+3400–U+9FFF。
/// 多音字只取最常用的读音（「重庆」会是 zhong qing），排序和搜索够用了。
library;

part 'pinyin_data.dart';

/// 一个汉字的拼音（小写、不带声调，ü 写成 v）；不是汉字或者表里没有时返回 null。
String? pinyinOf(int codePoint) {
  if (codePoint < _first || codePoint > _last) return null;
  final i = _table.codeUnitAt(codePoint - _first) - _base;
  return i == 0 ? null : _syllables[i];
}

/// 一段文字的拼音形式（搜索用）：
/// - [full]：汉字换成拼音、全部小写、去掉空格和符号，比如「周杰伦 Jay」→ `zhoujielunjay`
/// - [initials]：每个汉字取拼音首字母、每个英文单词取首字母，比如「周杰伦 Jay」→ `zjlj`
/// - [plain]：原文的小写（直接搜汉字、英文时用）
class PinyinText {
  PinyinText._(this.plain, this.full, this.initials);

  factory PinyinText.of(String text) {
    final plain = text.toLowerCase();
    final full = StringBuffer();
    final initials = StringBuffer();
    var inWord = false;
    for (final rune in plain.runes) {
      final py = pinyinOf(rune);
      if (py != null) {
        full.write(py);
        initials.write(py[0]);
        inWord = false;
      } else if (_isAlnum(rune)) {
        full.writeCharCode(rune);
        if (!inWord) initials.writeCharCode(rune);
        inWord = true;
      } else {
        inWord = false;
      }
    }
    return PinyinText._(plain, full.toString(), initials.toString());
  }

  final String plain;
  final String full;
  final String initials;

  /// [query] 里每个词（空格分开）都要对上：原文包含、全拼包含、或者首字母包含。
  /// [query] 要先转成小写（调用方一般只转一次，用在很多条上）
  bool matches(String query) {
    for (final word in query.split(' ')) {
      if (word.isEmpty) continue;
      if (plain.contains(word)) continue;
      // 拼音搜索只看字母和数字（「zhou jie」也能搜到「周杰伦」）
      if (_isAsciiAlnum(word) &&
          (full.contains(word) || initials.contains(word))) {
        continue;
      }
      return false;
    }
    return true;
  }
}

/// 排序用的键：汉字换成拼音（字之间空一格），英文、数字照常，都小写。
/// 以字母开头的排在前面，以数字和符号开头的排在最后（和通讯录一样，「#」组在最后）。
///
/// 这样中英文混排：「周杰伦」和「Zebra」都在 Z 组。
String sortKeyOf(String text) {
  final b = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    final py = pinyinOf(rune);
    if (py != null) {
      if (b.isNotEmpty) b.write(' ');
      b.write(py);
      b.write(' ');
    } else {
      b.writeCharCode(rune);
    }
  }
  final key = b.toString().trim();
  final first = key.isEmpty ? 0 : key.codeUnitAt(0);
  final letter = first >= 0x61 && first <= 0x7A;
  return '${letter ? '0' : '1'}$key';
}

/// 分组的字母：A–Z，其他的是「#」。
String sectionOf(String text) {
  final key = sortKeyOf(text);
  return key.startsWith('0') ? key[1].toUpperCase() : '#';
}

bool _isAlnum(int r) =>
    (r >= 0x30 && r <= 0x39) ||
    (r >= 0x61 && r <= 0x7A) ||
    // 其他文字（日文假名、韩文、带音标的拉丁字母……）也算词的一部分
    (r > 0x7F && pinyinOf(r) == null && !_isPunct(r));

bool _isAsciiAlnum(String s) {
  for (final c in s.codeUnits) {
    if (!((c >= 0x30 && c <= 0x39) || (c >= 0x61 && c <= 0x7A))) return false;
  }
  return true;
}

// 常见的全角标点和符号
bool _isPunct(int r) =>
    (r >= 0x2000 && r <= 0x206F) ||
    (r >= 0x3000 && r <= 0x303F) ||
    (r >= 0xFF00 && r <= 0xFF0F) ||
    (r >= 0xFF1A && r <= 0xFF20);
