/// 歌词（P2-8，docs/modules/music.md 第 2 节「歌词」）。
library;

/// 一行歌词。
class LyricLine {
  const LyricLine(this.time, this.text, [this.translation]);

  /// 这一行从什么时候开始（没有时间轴的歌词都是 0）
  final Duration time;

  /// 歌词。空字符串表示「间奏」（LRC 里用空行把上一句结束掉）
  final String text;

  /// 同一个时间的第二行（常见的是中文翻译），没有时是 null
  final String? translation;

  @override
  String toString() => 'LyricLine($time, $text, $translation)';
}

/// 一首歌的歌词。
class Lyrics {
  const Lyrics(this.lines, {required this.synced});

  /// 按时间排好（[synced] 为 false 时按原来的顺序）
  final List<LyricLine> lines;

  /// 有没有时间轴。没有时整段显示，不滚动高亮
  final bool synced;

  /// 放到 [position] 时该高亮第几行；还没到第一行时是 -1
  int indexAt(Duration position) {
    if (!synced) return -1;
    var lo = 0, hi = lines.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time <= position) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return found;
  }
}

final _stamp = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
final _leadingStamps = RegExp(r'^(\s*\[\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?\])+');
final _wordStamp = RegExp(r'<\d{1,3}:\d{1,2}(?:[.:]\d{1,3})?>');
final _tag = RegExp(r'^\s*\[([a-zA-Z#]+):(.*)\]\s*$');

/// 解析 LRC（或者没有时间轴的纯文本歌词）。没有任何内容时返回 null。
///
/// - 一行可以有好几个时间：`[00:12.00][01:30.50]副歌`
/// - 时间的小数可以是 1–3 位（十分之一秒 / 百分之一秒 / 毫秒），也有人用冒号分隔
/// - `[offset:+500]`：整体提前 500 毫秒（LRC 的约定：正数 = 歌词提前出现）
/// - `[ti:]`、`[ar:]` 这类信息标签忽略；增强格式里逐字的 `<00:12.30>` 去掉
/// - 时间完全相同的两行合成一行，第二行当翻译
/// - 一个时间都没有：当成纯文本歌词，按原样一行一行显示
Lyrics? parseLyrics(String text) {
  var source = text;
  if (source.startsWith('﻿')) source = source.substring(1);
  final rawLines = source.split(RegExp(r'\r\n|\r|\n'));

  var offsetMs = 0;
  final timed = <(Duration, int, String)>[]; // 时间、原来第几行（排序稳定）、文字
  final plain = <String>[];
  for (var i = 0; i < rawLines.length; i++) {
    final line = rawLines[i];
    final lead = _leadingStamps.firstMatch(line);
    if (lead != null) {
      final words = line.substring(lead.end).replaceAll(_wordStamp, '').trim();
      for (final m in _stamp.allMatches(lead.group(0)!)) {
        timed.add((_parseTime(m), i, words));
      }
      continue;
    }
    final tag = _tag.firstMatch(line);
    if (tag != null) {
      if (tag.group(1)!.toLowerCase() == 'offset') {
        offsetMs = int.tryParse(tag.group(2)!.trim().replaceAll('+', '')) ?? 0;
      }
      continue;
    }
    plain.add(line.trim());
  }

  if (timed.isEmpty) {
    // 去掉开头结尾的空行，中间连续的空行只留一个
    final lines = <LyricLine>[];
    for (final t in plain) {
      if (t.isEmpty && (lines.isEmpty || lines.last.text.isEmpty)) continue;
      lines.add(LyricLine(Duration.zero, t));
    }
    while (lines.isNotEmpty && lines.last.text.isEmpty) {
      lines.removeLast();
    }
    return lines.isEmpty ? null : Lyrics(lines, synced: false);
  }

  timed.sort((a, b) {
    final c = a.$1.compareTo(b.$1);
    return c != 0 ? c : a.$2.compareTo(b.$2);
  });
  final offset = Duration(milliseconds: offsetMs);
  final lines = <LyricLine>[];
  for (final (time, _, words) in timed) {
    final at = time - offset;
    final t = at < Duration.zero ? Duration.zero : at;
    final last = lines.isEmpty ? null : lines.last;
    if (last != null && last.time == t && words.isNotEmpty) {
      if (last.text.isEmpty) {
        lines[lines.length - 1] = LyricLine(t, words, last.translation);
        continue;
      }
      if (last.translation == null) {
        lines[lines.length - 1] = LyricLine(t, last.text, words);
        continue;
      }
    }
    if (last != null && last.time == t && words.isEmpty) continue;
    lines.add(LyricLine(t, words));
  }
  // 只有空行（只有时间没有字）：当成没有歌词
  if (lines.every((l) => l.text.isEmpty)) return null;
  return Lyrics(lines, synced: true);
}

Duration _parseTime(RegExpMatch m) {
  final min = int.parse(m.group(1)!);
  final sec = int.parse(m.group(2)!);
  final frac = m.group(3);
  var ms = 0;
  if (frac != null) {
    ms = switch (frac.length) {
      1 => int.parse(frac) * 100,
      2 => int.parse(frac) * 10,
      _ => int.parse(frac),
    };
  }
  return Duration(minutes: min, seconds: sec, milliseconds: ms);
}
