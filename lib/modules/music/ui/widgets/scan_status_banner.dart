import 'package:flutter/widgets.dart';

import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_library.dart';

/// 曲库页顶部的状态：正在扫描（带进度条）、扫描出错、有文件夹找不到。没事时什么都不显示。
class ScanStatusBanner extends StatelessWidget {
  const ScanStatusBanner({super.key, required this.status});

  final LibraryStatus status;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final l10n = context.l10n;
    final lines = <Widget>[];

    if (status.scanning) {
      final finding = status.total == 0;
      final fraction = finding ? null : status.done / status.total;
      lines.add(
        Row(
          children: [
            Icon(
              AppIcons.arrowClockwise,
              size: AppIconSizes.list,
              color: c.accentInk,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              l10n.music_scanning,
              style: t.text.callout.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                finding
                    ? l10n.music_scanFinding
                    : l10n.music_scanProgress(status.done, status.total),
                style: t.text.callout.copyWith(
                  color: c.textSecondary,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ),
            Text(
              l10n.music_scanHint,
              style: t.text.caption.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      );
      lines.add(const SizedBox(height: AppSpacing.sm));
      lines.add(_Progress(fraction: fraction));
    }
    if (status.failed) {
      lines.add(_Notice(text: l10n.music_scanFailed));
    }
    if (status.missingRoots.isNotEmpty) {
      lines.add(
        _Notice(text: l10n.music_missingFolders(status.missingRoots.length)),
      );
    }
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Container(
        padding: EdgeInsets.all(t.density.cardPadding),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(t.radii.md),
          border: Border.all(color: c.cardStroke),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: lines,
        ),
      ),
    );
  }
}

/// 细进度条；[fraction] 为 null 时（还在找文件）显示一小段
class _Progress extends StatelessWidget {
  const _Progress({required this.fraction});

  final double? fraction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ClipRRect(
      borderRadius: BorderRadius.circular(t.radii.xs),
      child: SizedBox(
        height: AppSpacing.xs,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: t.colors.fillStrong),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: (fraction ?? 0.08).clamp(0.0, 1.0),
              child: ColoredBox(color: t.colors.accentFill),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            AppIcons.warningCircle,
            size: AppIconSizes.list,
            color: t.colors.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: t.text.callout.copyWith(color: t.colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
