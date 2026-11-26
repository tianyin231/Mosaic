import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show SelectionArea;

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/color_math.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/data/text_document.dart';
import 'package:mosaic/modules/files/ui/widgets/files_notice.dart';

/// 读文本的参数：路径、要不要高亮、深色还是浅色（主题颜色不同）
typedef TextRequest = ({String path, bool highlight, bool dark});

/// 读好的文本（[TextDocument]）或读不出来的原因（[TextLoadError]）
final textDocumentProvider = FutureProvider.autoDispose
    .family<Object, TextRequest>(
      (ref, r) =>
          TextDocuments.load(r.path, highlight: r.highlight, dark: r.dark),
      retry: (_, _) => null,
    );

/// 现在是不是深色界面（正文是浅色字）
bool isDarkUi(BuildContext context) =>
    ColorMath.luminance(context.tokens.colors.textPrimary) > 0.5;

/// 文本和代码预览（P3-4）：行号 + 等宽字体，代码用 val_highlight 上色（ADR-0013）。
///
/// 每行高度固定，只画看得见的行（一万行也不卡）；长行横向滚动，不折行。可以选中复制。
class TextPreview extends ConsumerWidget {
  const TextPreview({
    super.key,
    required this.path,
    required this.highlight,
    this.whenBinary,
  });

  final String path;
  final bool highlight;

  /// 原来是二进制文件时显示什么（不给就是「不是文本文件」的说明）
  final Widget? whenBinary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final req = (path: path, highlight: highlight, dark: isDarkUi(context));
    return switch (ref.watch(textDocumentProvider(req))) {
      AsyncData(value: final TextDocument doc) => TextLines(doc: doc),
      AsyncData(value: TextLoadError.binary) =>
        whenBinary ??
            EmptyState(icon: AppIcons.file, title: l10n.files_previewBinary),
      AsyncData() || AsyncError() => EmptyState(
        icon: AppIcons.warningCircle,
        title: l10n.files_previewFailed,
      ),
      _ => const DelayedReading(),
    };
  }
}

/// 按行画出 [doc]
class TextLines extends StatelessWidget {
  const TextLines({super.key, required this.doc});

  final TextDocument doc;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final scaler = MediaQuery.textScalerOf(context);
    final base = AppTypography.mono(t.text.callout);
    final fontSize = scaler.scale(base.fontSize ?? 13);
    final lineHeight = (fontSize * AppTypography.codeLineHeight).ceilToDouble();
    final style = base.copyWith(
      fontSize: fontSize,
      height: lineHeight / fontSize,
      color: t.colors.textPrimary,
    );
    final charWidth = _charWidth(style);
    final digits = doc.lineCount.toString().length;
    final gutter = digits * charWidth + AppSpacing.lg;
    final numberStyle = style.copyWith(color: t.colors.textTertiary);
    final info = [
      ?doc.language,
      l10n.files_lineCount(doc.lineCount),
      if (doc.truncated) l10n.files_previewTruncated,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          info,
          style: t.text.caption.copyWith(color: t.colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = math.max(
                box.maxWidth,
                gutter + doc.maxColumns * charWidth + AppSpacing.xl,
              );
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  height: box.maxHeight,
                  child: SelectionArea(
                    child: ListView.builder(
                      itemExtent: lineHeight,
                      itemCount: doc.lineCount,
                      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                      itemBuilder: (context, i) => Row(
                        children: [
                          SelectionContainer.disabled(
                            child: SizedBox(
                              width: gutter,
                              child: Text(
                                '${i + 1}',
                                style: numberStyle,
                                textAlign: TextAlign.end,
                                maxLines: 1,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Text.rich(
                              lineSpan(doc, i, style),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  static double _charWidth(TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: 'MMMMMMMMMM', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final w = p.width / 10;
    p.dispose();
    return w;
  }
}

/// 第 [i] 行：按高亮的片段分段上色；没高亮时整行一个颜色。Tab 换成 4 个空格
TextSpan lineSpan(TextDocument doc, int i, TextStyle base) {
  final (s, e) = doc.lineRange(i);
  String part(int a, int b) =>
      doc.text.substring(a, b).replaceAll('\t', '    ');
  if (doc.runs.isEmpty || i >= doc.runs.length) {
    return TextSpan(text: part(s, e), style: base);
  }
  final runs = doc.runs[i];
  final children = <TextSpan>[];
  for (var k = 0; k + 2 < runs.length; k += 3) {
    final a = runs[k];
    final b = math.min(runs[k + 1], e);
    if (a >= b) continue;
    final st = doc.styles[runs[k + 2]];
    children.add(
      TextSpan(
        text: part(a, b),
        style: st.color == null && !st.bold && !st.italic
            ? null
            : TextStyle(
                color: st.color == null ? null : Color(st.color!),
                fontWeight: st.bold ? FontWeight.w600 : null,
                fontStyle: st.italic ? FontStyle.italic : null,
              ),
      ),
    );
  }
  return TextSpan(style: base, children: children);
}
