import 'package:flutter/widgets.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// PDF 预览（P3-4，pdfrx，ADR-0013）：连续滚动所有页，缩放，选中和复制文字；下面显示「第几页 / 共几页」。
/// 键盘（电脑）：PageUp / PageDown、Home / End、Ctrl + 加减号缩放，pdfrx 自带。
class PdfPreview extends StatefulWidget {
  const PdfPreview({super.key, required this.path});

  final String path;

  @override
  State<PdfPreview> createState() => _PdfPreviewState();
}

class _PdfPreviewState extends State<PdfPreview> {
  final _controller = PdfViewerController();
  int? _page;
  int? _count;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    return ClipRRect(
      borderRadius: BorderRadius.circular(t.radii.lg),
      child: Stack(
        children: [
          Positioned.fill(
            child: PdfViewer.file(
              widget.path,
              controller: _controller,
              params: PdfViewerParams(
                backgroundColor: t.colors.fill,
                onViewerReady: (doc, c) =>
                    setState(() => _count = doc.pages.length),
                onPageChanged: (n) => setState(() => _page = n),
                errorBannerBuilder: (context, error, stack, ref) => EmptyState(
                  icon: AppIcons.filePdf,
                  title: l10n.files_pdfFailed,
                ),
              ),
            ),
          ),
          if (_count != null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.colors.bgElevated,
                    borderRadius: BorderRadius.circular(t.radii.sm),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    child: Text(
                      l10n.files_pdfPage(_page ?? 1, _count!),
                      style: t.text.caption.copyWith(
                        color: t.colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
