// P3-1 技术验证页的预览部分（只在分支 spike/p3-1 上，不合并）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:mosaic/modules/files/spike/re_highlight_shim.dart' as re;
import 'package:val_highlight/languages/all.dart' as val_langs;
import 'package:val_highlight/themes/dark.dart' as val_dark;
import 'package:val_highlight/themes/light.dart' as val_light;
import 'package:val_highlight/val_highlight.dart' as val;

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/color_math.dart';
import 'package:mosaic/design/tokens/spacing.dart';

enum _Kind { pdf, image, markdown, text, other }

const _imageExt = {'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif'};
const _textExt = {
  'txt', 'log', 'csv', 'json', 'yaml', 'yml', 'xml', 'html', 'htm', 'css', //
  'js', 'ts', 'jsx', 'tsx', 'dart', 'py', 'java', 'kt', 'c', 'h', 'cpp',
  'hpp', 'cs', 'go', 'rs', 'swift', 'sh', 'bat', 'ps1', 'sql', 'ini', 'toml',
  'gradle', 'kts', 'lua', 'php', 'rb', 'vue', 'cmake', 'lrc', 'srt', 'iss',
};

String _ext(String path) {
  final i = path.lastIndexOf('.');
  return i < 0 ? '' : path.substring(i + 1).toLowerCase();
}

_Kind _kindOf(String path) {
  final e = _ext(path);
  if (e == 'pdf') return _Kind.pdf;
  if (_imageExt.contains(e)) return _Kind.image;
  if (e == 'md' || e == 'markdown') return _Kind.markdown;
  if (_textExt.contains(e)) return _Kind.text;
  return _Kind.other;
}

bool _isDark(BuildContext context) =>
    ColorMath.luminance(context.tokens.colors.bgBase) < 0.5;

/// 显示的部分最多 300 KB（再大一个 Text 排版会很慢，正式版要按行虚拟滚动）
const _displayLimit = 300 * 1024;

class SpikePreviewPage extends StatelessWidget {
  const SpikePreviewPage({super.key, required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = file.path.substring(
      file.path.lastIndexOf(Platform.pathSeparator) + 1,
    );
    final Widget body = switch (_kindOf(file.path)) {
      _Kind.pdf => PdfViewer.file(
        file.path,
        params: PdfViewerParams(backgroundColor: t.colors.fill),
      ),
      _Kind.image => InteractiveViewer(
        maxScale: 8,
        child: Center(
          child: Image.file(file, errorBuilder: (_, e, _) => Text('图片打不开：$e')),
        ),
      ),
      _Kind.markdown => _MarkdownSpike(file: file),
      _Kind.text => _CodeSpike(file: file),
      _Kind.other => Center(child: Text('这个格式先不预览（.${_ext(file.path)}）')),
    };
    return ColoredBox(
      color: t.colors.bgBase,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPageHeader(title: name),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// 读文本：UTF-8（读不了的字节替换掉；正式版再加 GBK）。太大的只取前面
Future<(String, bool)> _readText(File file) async {
  final bytes = await file.readAsBytes();
  final cut = bytes.length > _displayLimit;
  final text = utf8.decode(
    cut ? bytes.sublist(0, _displayLimit) : bytes,
    allowMalformed: true,
  );
  return (text, cut);
}

enum _Engine { re, val }

class _CodeSpike extends StatefulWidget {
  const _CodeSpike({required this.file});

  final File file;

  @override
  State<_CodeSpike> createState() => _CodeSpikeState();
}

class _CodeSpikeState extends State<_CodeSpike> {
  String? _text;
  bool _cut = false;
  _Engine _engine = _Engine.val;
  TextSpan? _span;
  String _info = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final (text, cut) = await _readText(widget.file);
    if (!mounted) return;
    _text = text;
    _cut = cut;
    _highlight();
  }

  void _highlight() {
    final text = _text;
    if (text == null) return;
    final t = context.tokens;
    final base = t.text.callout.copyWith(
      fontFamily: 'monospace',
      color: t.colors.textPrimary,
      height: 1.4,
    );
    final watch = Stopwatch()..start();
    final (span, lang) = _engine == _Engine.re
        ? re.highlightRe(text, widget.file.path, base, dark: _isDark(context))
        : highlightVal(text, widget.file.path, base, dark: _isDark(context));
    setState(() {
      _span = span;
      _info =
          '${_engine.name}_highlight · 语言 $lang · ${text.length} 个字符'
          '${_cut ? '（只读了前 300 KB）' : ''} · 高亮用了 ${watch.elapsedMilliseconds} ms';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: SegmentedControl<_Engine>(
            segments: const [
              AppSegment(value: _Engine.val, label: 'val_highlight'),
              AppSegment(value: _Engine.re, label: 're_highlight'),
            ],
            selected: _engine,
            onChanged: (e) {
              _engine = e;
              _highlight();
            },
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _info,
          style: t.text.caption.copyWith(color: t.colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: _span == null
              ? const SizedBox.shrink()
              : SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Text.rich(_span!),
                  ),
                ),
        ),
      ],
    );
  }
}

/// val_highlight：按文件名找语言，按主题给每个片段上色。返回（内容，语言名）
(TextSpan, String) highlightVal(
  String text,
  String path,
  TextStyle base, {
  required bool dark,
}) {
  final registry = _valRegistry;
  final grammar = registry.resolveFileName(path)!;
  final result = const val.Highlighter().highlight(text, language: grammar);
  final theme = dark ? val_dark.darkTheme : val_light.lightTheme;
  final styles = theme.resolve(result.scopes);
  final children = <TextSpan>[
    for (final tok in result.tokens)
      TextSpan(text: tok.text, style: _valStyle(styles[tok.stack])),
  ];
  return (TextSpan(style: base, children: children), grammar.name);
}

final _valRegistry = val_langs.allLanguagesRegistry();

TextStyle? _valStyle(val.Style s) {
  if (s.isEmpty) return null;
  return TextStyle(
    color: s.color == null ? null : Color(s.color!),
    fontWeight: s.bold == true ? FontWeight.w600 : null,
    fontStyle: s.italic == true ? FontStyle.italic : null,
    decoration: s.underline == true ? TextDecoration.underline : null,
  );
}

class _MarkdownSpike extends StatefulWidget {
  const _MarkdownSpike({required this.file});

  final File file;

  @override
  State<_MarkdownSpike> createState() => _MarkdownSpikeState();
}

class _MarkdownSpikeState extends State<_MarkdownSpike> {
  String? _text;
  bool _selectable = false;
  String _info = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final (text, _) = await _readText(widget.file);
    if (mounted) setState(() => _text = text);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = _text;
    if (text == null) return const SizedBox.shrink();
    final watch = Stopwatch()..start();
    final md = Markdown(
      data: text,
      selectable: _selectable,
      imageDirectory: widget.file.parent.path,
      syntaxHighlighter: _ValSyntax(
        t.text.callout.copyWith(fontFamily: 'monospace'),
        dark: _isDark(context),
      ),
    );
    _info = '构建用了 ${watch.elapsedMilliseconds} ms';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            AppButton(
              label: _selectable ? '可选中文字：开' : '可选中文字：关',
              onPressed: () => setState(() => _selectable = !_selectable),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              _info,
              style: t.text.caption.copyWith(color: t.colors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(child: md),
      ],
    );
  }
}

/// Markdown 里的代码块用 val_highlight（不知道语言，按通用规则）
class _ValSyntax extends SyntaxHighlighter {
  _ValSyntax(this.base, {required this.dark});

  final TextStyle base;
  final bool dark;

  @override
  TextSpan format(String source) =>
      highlightVal(source, 'code.txt', base, dark: dark).$1;
}

/// 代码高亮速度测试：生成一大段 Dart 和 JSON，两个库各高亮一次（不显示，只计时）
class HighlightBenchmarkPage extends StatefulWidget {
  const HighlightBenchmarkPage({super.key});

  @override
  State<HighlightBenchmarkPage> createState() => _HighlightBenchmarkPageState();
}

class _HighlightBenchmarkPageState extends State<HighlightBenchmarkPage> {
  final List<String> _lines = [];

  Future<void> _run() async {
    setState(_lines.clear);
    const snippet = '''
/// 一段示例代码
class Track {
  Track(this.title, {this.artist, required this.durationMs});
  final String title;
  final String? artist;
  final int durationMs;
  String get label => '\$title - \${artist ?? "未知"} (\${durationMs ~/ 1000}s)';
  static int compare(Track a, Track b) => a.title.compareTo(b.title);
}
''';
    final dart = List.filled(1000, snippet).join(); // 约 1 万行
    final json = const JsonEncoder.withIndent('  ').convert([
      for (var i = 0; i < 5000; i++)
        {
          'id': i,
          'title': '歌 $i',
          'tags': ['a', 'b'],
          'ok': i.isEven,
        },
    ]);
    const base = TextStyle();
    for (final (name, code, path) in [
      ('Dart ${dart.length ~/ 1024} KB', dart, 'big.dart'),
      ('JSON ${json.length ~/ 1024} KB', json, 'big.json'),
    ]) {
      for (final engine in _Engine.values) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        // re_highlight 太慢（Linux 上 300 KB 的 Dart 要 20 秒），只测十分之一，免得卡死
        final input = engine == _Engine.re
            ? code.substring(0, code.indexOf('\n', code.length ~/ 10))
            : code;
        final watch = Stopwatch()..start();
        if (engine == _Engine.re) {
          re.highlightRe(input, path, base, dark: false);
        } else {
          highlightVal(input, path, base, dark: false);
        }
        if (!mounted) return;
        setState(
          () => _lines.add(
            '$name${engine == _Engine.re ? '（只测十分之一）' : ''} · '
            '${engine.name}_highlight：${watch.elapsedMilliseconds} ms',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.colors.bgBase,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppPageHeader(title: '代码高亮速度测试'),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: '开始（会卡几秒）',
                variant: AppButtonVariant.primary,
                onPressed: () => unawaited(_run()),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final l in _lines) Text(l, style: t.text.body),
            ],
          ),
        ),
      ),
    );
  }
}
