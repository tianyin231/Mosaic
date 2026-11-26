import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:val_highlight/languages/all.dart' as langs;
import 'package:val_highlight/themes/dark.dart' as dark_theme;
import 'package:val_highlight/themes/light.dart' as light_theme;
import 'package:val_highlight/val_highlight.dart' as val;

import 'package:mosaic/core/utils/text_decode.dart';

/// 一种颜色 / 字重（来自高亮主题）。[color] 为 null 时用页面的正文颜色
@immutable
class TextRunStyle {
  const TextRunStyle({this.color, this.bold = false, this.italic = false});

  final int? color;
  final bool bold;
  final bool italic;
}

/// 读好、高亮好的文本（P3-4）。都在后台 isolate 里算好，界面只按行画。
///
/// 每一行的片段是 [runs] 里的 `[开始, 结束, 样式下标]` 三个一组（开始、结束是在 [text] 里的位置）。
/// 不高亮时 [runs] 是空的，整行用正文颜色。
@immutable
class TextDocument {
  const TextDocument({
    required this.text,
    required this.lineStarts,
    required this.runs,
    required this.styles,
    required this.truncated,
    required this.maxColumns,
    this.language,
  });

  final String text;

  /// 每一行在 [text] 里从哪开始（最后一行之后不算）
  final Int32List lineStarts;

  final List<Int32List> runs;
  final List<TextRunStyle> styles;

  /// 文件太大，只读了前面 [TextDocuments.maxBytes]
  final bool truncated;

  /// 最长那一行有多宽（按等宽字符算，中文算两个）
  final int maxColumns;

  /// 高亮用的语言名（不高亮时是 null）
  final String? language;

  int get lineCount => lineStarts.length;

  /// 第 [i] 行的文字（不含换行；太长的截断）
  String line(int i) {
    final (s, e) = lineRange(i);
    return text.substring(s, e);
  }

  (int, int) lineRange(int i) {
    final s = lineStarts[i];
    var e = i + 1 < lineStarts.length ? lineStarts[i + 1] - 1 : text.length;
    if (e > s && text.codeUnitAt(e - 1) == 0x0D) e--;
    if (e - s > TextDocuments.maxLineLength) {
      e = s + TextDocuments.maxLineLength;
    }
    return (s, e);
  }
}

/// 读不出来的原因
enum TextLoadError { binary, unreadable }

abstract final class TextDocuments {
  /// 最多读多少（再大只显示前面，docs/modules/files.md 第 2 节）
  static const int maxBytes = 10 * 1024 * 1024;

  /// 超过这么长的一行只显示前面（压缩过的 js、json 一行几 MB，排版会很慢）
  static const int maxLineLength = 4000;

  /// 读文件、判断编码、按需高亮。二进制文件返回 [TextLoadError.binary]
  static Future<Object> load(
    String path, {
    required bool highlight,
    required bool dark,
  }) => Isolate.run(() => loadSync(path, highlight: highlight, dark: dark));

  /// 同步版本（在后台 isolate 里跑；测试直接调）。返回 [TextDocument] 或 [TextLoadError]
  static Object loadSync(
    String path, {
    required bool highlight,
    required bool dark,
  }) {
    final Uint8List bytes;
    final bool truncated;
    try {
      final file = File(path).openSync();
      try {
        final len = file.lengthSync();
        truncated = len > maxBytes;
        bytes = file.readSync(truncated ? maxBytes : len);
      } finally {
        file.closeSync();
      }
    } on FileSystemException {
      return TextLoadError.unreadable;
    }
    if (looksBinary(bytes)) return TextLoadError.binary;
    final text = decodeTextBytes(bytes, truncated: truncated);
    return fromText(
      text,
      path: path,
      highlight: highlight,
      dark: dark,
    )._withTruncated(truncated);
  }

  /// 已经有文字时（Markdown 里的代码块）直接切行、高亮
  static TextDocument fromText(
    String text, {
    required String path,
    required bool highlight,
    required bool dark,
  }) {
    final starts = _lineStarts(text);
    final maxCols = _maxColumns(text, starts);
    if (!highlight) {
      return TextDocument(
        text: text,
        lineStarts: starts,
        runs: const [],
        styles: const [],
        truncated: false,
        maxColumns: maxCols,
      );
    }
    final grammar = _registry.resolveFileName(path)!;
    final result = const val.Highlighter().highlight(text, language: grammar);
    final theme = dark ? dark_theme.darkTheme : light_theme.lightTheme;
    final resolved = theme.resolve(result.scopes);
    final rootColor = theme.root.color;
    final styles = [
      for (final s in resolved)
        TextRunStyle(
          // 和主题的默认颜色一样时用我们自己的正文颜色
          color: s.color == rootColor ? null : s.color,
          bold: s.bold ?? false,
          italic: s.italic ?? false,
        ),
    ];
    final runs = <Int32List>[];
    for (var line = 0; line < result.lineCount; line++) {
      final parts = <int>[];
      result.forEachSegment(line, (start, end, stack) {
        parts
          ..add(start)
          ..add(end)
          ..add(stack);
      });
      runs.add(Int32List.fromList(parts));
    }
    return TextDocument(
      text: text,
      lineStarts: starts,
      runs: runs,
      styles: styles,
      truncated: false,
      maxColumns: maxCols,
      // 认不出语言时用的是通用规则，不显示名字
      language: grammar == langs.genericLanguage ? null : grammar.name,
    );
  }

  static final _registry = langs.allLanguagesRegistry();

  static Int32List _lineStarts(String text) {
    final out = <int>[0];
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) == 0x0A) out.add(i + 1);
    }
    return Int32List.fromList(out);
  }

  /// 中日韩字符和全角符号算两格宽
  static int _maxColumns(String text, Int32List starts) {
    var max = 0;
    for (var l = 0; l < starts.length; l++) {
      final s = starts[l];
      var e = l + 1 < starts.length ? starts[l + 1] - 1 : text.length;
      if (e - s > maxLineLength) e = s + maxLineLength;
      var cols = 0;
      for (var i = s; i < e; i++) {
        final c = text.codeUnitAt(i);
        cols += c == 0x09 ? 4 : (c >= 0x1100 ? 2 : 1);
      }
      if (cols > max) max = cols;
    }
    return max;
  }
}

extension on TextDocument {
  TextDocument _withTruncated(bool truncated) => truncated
      ? TextDocument(
          text: text,
          lineStarts: lineStarts,
          runs: runs,
          styles: styles,
          truncated: true,
          maxColumns: maxColumns,
          language: language,
        )
      : this;
}
