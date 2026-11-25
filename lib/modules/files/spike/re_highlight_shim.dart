// P3-1 验证页：re_highlight 单独放一个文件（它的 HighlightResult 等名字和 val_highlight 重名）。
import 'package:flutter/painting.dart';
import 'package:re_highlight/languages/all.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/styles/github-dark.dart';
import 'package:re_highlight/styles/github.dart';

final Highlight _hl = Highlight()..registerLanguages(builtinAllLanguages);

/// 按扩展名找语言（highlight.js 的别名里有常见扩展名），找不到就当纯文本。返回（内容，语言名）
(TextSpan, String) highlightRe(
  String text,
  String path,
  TextStyle base, {
  required bool dark,
}) {
  final dot = path.lastIndexOf('.');
  final ext = dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
  final lang = _hl.getLanguage(ext) != null ? ext : 'plaintext';
  final result = _hl.highlight(code: text, language: lang);
  final renderer = TextSpanRenderer(base, dark ? githubDarkTheme : githubTheme);
  result.render(renderer);
  return (renderer.span ?? TextSpan(text: text, style: base), lang);
}
