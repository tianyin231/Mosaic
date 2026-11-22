#!/usr/bin/env python3
"""生成 lib/core/utils/pinyin_data.dart：常用汉字 → 拼音（不带声调）的对照表。

数据来源：Unicode 的 Unihan 数据库（Unihan_Readings.txt 里的 kMandarin，取第一个读音，
也就是最常用的读音）。Unicode 数据的许可证允许这样使用（https://www.unicode.org/license.txt）。

用法：
  1. 下载 https://www.unicode.org/Public/UCD/latest/ucd/Unihan.zip 并解压
  2. python3 tools/dev/pinyin/gen_pinyin.py <解压目录>/Unihan_Readings.txt

范围：U+3400–U+9FFF（扩展 A + 基本区，歌名、人名基本都在这里）。
编码：每个汉字对应一个字符，码位 = 0x100 + 读音编号（0 表示没有读音），
这样整张表是一串 2 字节的 UTF-8 字符，源文件大约 55 KB。
"""
import re
import sys
import unicodedata

FIRST = 0x3400
LAST = 0x9FFF
BASE = 0x100

TONE = str.maketrans({
    'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
    'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e', 'ê': 'e',
    'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
    'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
    'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
    'ǖ': 'v', 'ǘ': 'v', 'ǚ': 'v', 'ǜ': 'v', 'ü': 'v',
    'ń': 'n', 'ň': 'n', 'ǹ': 'n', 'ḿ': 'm',
})


def toneless(s: str) -> str:
    s = unicodedata.normalize('NFC', s).translate(TONE)
    # 少数读音带组合附加符号，去掉
    s = ''.join(c for c in unicodedata.normalize('NFD', s) if not unicodedata.combining(c))
    return s.lower()


def main(path: str) -> None:
    readings = {}
    with open(path, encoding='utf-8') as f:
        for line in f:
            m = re.match(r'U\+([0-9A-F]+)\tkMandarin\t(\S+)', line)
            if not m:
                continue
            cp = int(m.group(1), 16)
            if FIRST <= cp <= LAST:
                readings[cp] = toneless(m.group(2))
    syllables = sorted(set(readings.values()))
    assert all(re.fullmatch(r'[a-z]+', s) for s in syllables), syllables
    assert len(syllables) + 1 < 0x200, len(syllables)  # 0x100–0x2FF：不碰组合附加符号（0x300 起）
    index = {s: i + 1 for i, s in enumerate(syllables)}
    table = ''.join(
        chr(BASE + (index[readings[cp]] if cp in readings else 0))
        for cp in range(FIRST, LAST + 1)
    )

    out = []
    out.append('// 自动生成，不要手改：python3 tools/dev/pinyin/gen_pinyin.py <Unihan_Readings.txt>')
    out.append('// 数据来源：Unicode Unihan 数据库（kMandarin），许可证 https://www.unicode.org/license.txt')
    out.append('// ignore_for_file: lines_longer_than_80_chars')
    out.append('')
    out.append("part of 'pinyin.dart';")
    out.append('')
    out.append(f'const int _first = 0x{FIRST:04X};')
    out.append(f'const int _last = 0x{LAST:04X};')
    out.append(f'const int _base = 0x{BASE:X};')
    out.append('')
    out.append('/// 读音表，编号从 1 开始（0 表示没有读音）')
    out.append('const List<String> _syllables = [')
    out.append("  '',")
    line = '  '
    for s in syllables:
        item = f"'{s}', "
        if len(line) + len(item) > 78:
            out.append(line.rstrip())
            line = '  '
        line += item
    out.append(line.rstrip())
    out.append('];')
    out.append('')
    out.append('/// 第 i 个字符对应 U+3400 + i，值是 _base + 读音编号')
    out.append('const String _table =')
    chunk = 60
    parts = [table[i:i + chunk] for i in range(0, len(table), chunk)]
    for i, p in enumerate(parts):
        end = ';' if i == len(parts) - 1 else ''
        out.append(f"    '{p}'{end}")
    with open('lib/core/utils/pinyin_data.dart', 'w', encoding='utf-8') as f:
        f.write('\n'.join(out) + '\n')
    print(f'{len(readings)} 个汉字，{len(syllables)} 个读音')


if __name__ == '__main__':
    main(sys.argv[1])
