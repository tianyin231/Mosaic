import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/image_cropper.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 选背景图的显示区域。返回相对图片的比例（0–1），取消返回 null。
///
/// 框的比例 = [aspectRatio]（当前窗口，手机上是屏幕）。
/// 窗口拿的是 [image] 的副本（关闭动画播完、窗口真正消失后才释放），调用方可以随时释放自己的那份。
/// 宽屏是居中的大弹窗；手机布局下铺满整个屏幕。
Future<Rect?> showCropBackgroundDialog(
  BuildContext context, {
  required ui.Image image,
  required double aspectRatio,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final fullScreen =
      AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) == NavStyle.dock;
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  // 只复制一次：pageBuilder 在关闭动画里还会被调用
  final owned = image.clone();
  return navigator.push(
    PageRouteBuilder<Rect>(
      opaque: false,
      barrierColor: context.tokens.colors.scrim,
      barrierDismissible: false,
      transitionDuration: AppMotion.standard,
      reverseTransitionDuration: AppMotion.standard,
      pageBuilder: (context, animation, secondary) => themes.wrap(
        _CropDialog(
          image: owned,
          aspectRatio: aspectRatio,
          fullScreen: fullScreen,
        ),
      ),
      transitionsBuilder: (context, animation, secondary, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _CropDialog extends StatefulWidget {
  const _CropDialog({
    required this.image,
    required this.aspectRatio,
    required this.fullScreen,
  });

  final ui.Image image;
  final double aspectRatio;
  final bool fullScreen;

  @override
  State<_CropDialog> createState() => _CropDialogState();
}

class _CropDialogState extends State<_CropDialog> {
  late Rect _crop = AppImageCropper.largestCentered(
    Size(widget.image.width.toDouble(), widget.image.height.toDouble()),
    widget.aspectRatio,
  );

  @override
  void dispose() {
    widget.image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(context.l10n.settings_cropTitle, style: t.text.title),
        const SizedBox(height: AppSpacing.xs),
        Text(
          context.l10n.settings_cropHint,
          style: t.text.callout.copyWith(color: t.colors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.lg),
        Expanded(
          child: AppImageCropper(
            image: widget.image,
            aspectRatio: widget.aspectRatio,
            onChanged: (r) => _crop = r,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AppButton(
              label: context.l10n.common_cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: context.l10n.settings_useThisArea,
              variant: AppButtonVariant.primary,
              onPressed: () => Navigator.of(context).pop(_crop),
            ),
          ],
        ),
      ],
    );

    if (widget.fullScreen) {
      return ColoredBox(
        color: t.colors.bgBase,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(AppLayout.pageInset(t.formFactor)),
            child: content,
          ),
        ),
      );
    }
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.largeDialogMaxWidth,
              maxHeight: AppLayout.largeDialogMaxHeight,
            ),
            child: GlassPanel(
              kind: GlassKind.popover,
              radius: t.radii.xl,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
