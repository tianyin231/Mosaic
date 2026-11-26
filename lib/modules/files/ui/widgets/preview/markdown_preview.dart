import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/data/text_document.dart';
import 'package:mosaic/modules/files/ui/widgets/files_notice.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/text_preview.dart';

/// Markdown 预览（P3-4，flutter_markdown_plus，ADR-0013）。
///
/// 它用的是旧的 Material，取不到我们的主题，所以样式全部在 [markdownStyles] 里用设计 token 生成；
/// 代码块用 val_highlight 上色。文章里的相对路径图片按文件所在的文件夹找；
/// 网页链接在电脑上用浏览器打开。[source] 为 true 时显示源码（按行，和代码预览一样）。
class MarkdownPreview extends ConsumerWidget {
  const MarkdownPreview({super.key, required this.path, this.source = false});

  final String path;
  final bool source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (source) return TextPreview(path: path, highlight: true);
    final l10n = context.l10n;
    // 不高亮（Markdown 自己排版），只用它读文件、判断编码
    final req = (path: path, highlight: false, dark: false);
    return switch (ref.watch(textDocumentProvider(req))) {
      AsyncData(value: final TextDocument doc) => _MarkdownView(
        path: path,
        text: doc.text,
      ),
      AsyncData() || AsyncError() => EmptyState(
        icon: AppIcons.warningCircle,
        title: l10n.files_previewFailed,
      ),
      _ => const DelayedReading(),
    };
  }
}

class _MarkdownView extends ConsumerWidget {
  const _MarkdownView({required this.path, required this.text});

  final String path;
  final String text;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final launcher = ref.watch(fileLauncherProvider);
    final codeBase = AppTypography.mono(context.tokens.text.callout)
        .copyWith(color: context.tokens.colors.textPrimary);
    return Markdown(
      data: text,
      selectable: true,
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      imageDirectory: File(path).parent.path,
      styleSheet: markdownStyles(context),
      syntaxHighlighter: _CodeHighlighter(codeBase, dark: isDarkUi(context)),
      onTapLink: (text, href, title) {
        final uri = href == null ? null : Uri.tryParse(href);
        if (uri == null || !launcher.supported) return;
        if (uri.scheme == 'http' || uri.scheme == 'https') {
          unawaited(launcher.openDefault(uri.toString()));
        }
      },
    );
  }
}

/// 代码块不知道语言（flutter_markdown_plus 不把语言传进来），按通用规则上色
class _CodeHighlighter extends SyntaxHighlighter {
  _CodeHighlighter(this.base, {required this.dark});

  final TextStyle base;
  final bool dark;

  @override
  TextSpan format(String source) {
    final doc = TextDocuments.fromText(
      source,
      path: 'code.txt',
      highlight: true,
      dark: dark,
    );
    return TextSpan(
      style: base,
      children: [
        for (var i = 0; i < doc.lineCount; i++) ...[
          if (i > 0) const TextSpan(text: '\n'),
          lineSpan(doc, i, base),
        ],
      ],
    );
  }
}

/// 用设计 token 生成的 Markdown 样式（DESIGN.md 的字号、颜色、圆角）
MarkdownStyleSheet markdownStyles(BuildContext context) {
  final t = context.tokens;
  final c = t.colors;
  final body = t.text.body.copyWith(color: c.textPrimary);
  final mono = AppTypography.mono(t.text.callout)
      .copyWith(color: c.textPrimary, backgroundColor: c.fill);
  TextStyle h(TextStyle s) => s.copyWith(color: c.textPrimary);
  const gap = EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs);
  return MarkdownStyleSheet(
    p: body,
    a: body.copyWith(color: c.accentInk),
    code: mono,
    h1: h(t.text.largeTitle),
    h1Padding: gap,
    h2: h(t.text.title),
    h2Padding: gap,
    h3: h(t.text.headline),
    h3Padding: gap,
    h4: h(t.text.headline),
    h5: h(t.text.body.copyWith(fontWeight: FontWeight.w600)),
    h6: h(t.text.callout.copyWith(fontWeight: FontWeight.w600)),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.w600),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    blockquote: body.copyWith(color: c.textSecondary),
    blockquotePadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xs,
    ),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: c.separator, width: AppSpacing.xxs),
      ),
    ),
    img: body,
    checkbox: body.copyWith(color: c.accent),
    blockSpacing: AppSpacing.md,
    listIndent: AppSpacing.xl,
    listBullet: body,
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableBorder: TableBorder.all(color: c.separator),
    tableCellsPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    codeblockPadding: const EdgeInsets.all(AppSpacing.md),
    codeblockDecoration: BoxDecoration(
      color: c.fill,
      borderRadius: BorderRadius.circular(t.radii.md),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: c.separator)),
    ),
  );
}
