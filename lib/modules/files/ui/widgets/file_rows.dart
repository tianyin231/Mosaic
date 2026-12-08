import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_format.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/file_icon.dart';

/// 一行（或网格的一格）被点了：电脑上单击选中、双击打开，手机上点一下就打开。
/// 由列表统一处理（键盘也要用同一个「选中」）
typedef EntryTap = void Function(int index);

/// 「修改时间 · 大小」（手机的第二行、网格的说明）
String entryMeta(BuildContext context, FileEntry e) {
  final time = formatModified(context, e.modifiedMs);
  if (e.isDir) return time;
  final size = formatBytes(e.size);
  return time.isEmpty ? size : '$time · $size';
}

/// 电脑列表放得下哪几列：名字至少留 [FileBrowserSizes.nameMinWidth]，剩下的地方
/// 先给大小、再给修改时间、最后给类型（窗口拖得很窄时右边几列依次省掉）。
/// [rowWidth] 是整行宽（表头和每一行一样宽，算出来的列也一样）
({bool date, bool type, bool size}) desktopFileColumns(double rowWidth) {
  var room =
      rowWidth -
      AppSpacing.md * 3 -
      AppIconSizes.list -
      AppSpacing.sm -
      FileBrowserSizes.nameMinWidth;
  bool take(double width) {
    if (room < width) return false;
    room -= width;
    return true;
  }

  final size = take(FileBrowserSizes.sizeColumn);
  final date = take(FileBrowserSizes.dateColumn);
  final type = take(FileBrowserSizes.typeColumn);
  return (date: date, type: type, size: size);
}

/// 电脑上的表头：点一列按它排序，再点一次反过来
class DesktopFileHeader extends ConsumerWidget {
  const DesktopFileHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final sort = ref.watch(filesPrefsProvider.select((p) => p.sort));
    Widget col(FileSortBy by, {double? width, TextAlign? align}) {
      final active = sort.by == by;
      final label = Row(
        mainAxisAlignment: align == TextAlign.end
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              sortLabel(context, by),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(
                color: active ? t.colors.textPrimary : t.colors.textSecondary,
              ),
            ),
          ),
          if (active) ...[
            const SizedBox(width: AppSpacing.xxs),
            Icon(
              sort.descending ? AppIcons.caretDown : AppIcons.caretUp,
              size: AppIconSizes.list * 0.75,
              color: t.colors.textSecondary,
            ),
          ],
        ],
      );
      final cell = Pressable(
        onPressed: () =>
            unawaited(ref.read(filesPrefsProvider.notifier).sortBy(by)),
        pressScale: null,
        semanticLabel: sortLabel(context, by),
        builder: (context, _) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: label,
        ),
      );
      return width == null
          ? Expanded(child: cell)
          : SizedBox(width: width, child: cell);
    }

    return LayoutBuilder(
      builder: (context, box) {
        final show = desktopFileColumns(box.maxWidth);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              const SizedBox(width: AppIconSizes.list + AppSpacing.sm),
              col(FileSortBy.name),
              const SizedBox(width: AppSpacing.md),
              if (show.date)
                col(FileSortBy.modified, width: FileBrowserSizes.dateColumn),
              if (show.type)
                col(FileSortBy.type, width: FileBrowserSizes.typeColumn),
              if (show.size)
                col(
                  FileSortBy.size,
                  width: FileBrowserSizes.sizeColumn,
                  align: TextAlign.end,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 电脑上的一行：图标 / 名字 / 修改时间 / 类型 / 大小。右键弹菜单
class DesktopFileRow extends ConsumerWidget {
  const DesktopFileRow({
    super.key,
    required this.entry,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final FileEntry entry;
  final int index;
  final bool selected;
  final EntryTap onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = t.colors;
    final e = entry;
    final secondary = t.text.callout.copyWith(color: c.textSecondary);
    return GestureDetector(
      onSecondaryTapUp: (d) {
        onTap(index);
        unawaited(showFileMenu(context, ref, e, at: d.globalPosition));
      },
      child: Pressable(
        onPressed: () => onTap(index),
        pressScale: null,
        selected: selected,
        semanticLabel: e.name,
        builder: (context, states) {
          final bg = selected
              ? c.accentSoft
              : states.contains(WidgetState.hovered)
              ? c.fill
              : const Color(0x00000000);
          return AnimatedSurface(
            stateKey: (states.key, selected),
            radius: t.radii.md,
            color: bg,
            child: LayoutBuilder(
              builder: (context, box) {
                final show = desktopFileColumns(box.maxWidth);
                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      FileIcon(entry: e, size: AppIconSizes.list),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.text.body.copyWith(
                            color: selected ? c.accentInk : c.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      if (show.date)
                        SizedBox(
                          width: FileBrowserSizes.dateColumn,
                          child: Text(
                            formatModified(context, e.modifiedMs),
                            maxLines: 1,
                            style: secondary,
                          ),
                        ),
                      if (show.type)
                        SizedBox(
                          width: FileBrowserSizes.typeColumn,
                          child: Text(
                            fileKindLabel(context, e),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: secondary,
                          ),
                        ),
                      if (show.size)
                        SizedBox(
                          width: FileBrowserSizes.sizeColumn,
                          child: Text(
                            e.isDir ? '' : formatBytes(e.size),
                            maxLines: 1,
                            textAlign: TextAlign.end,
                            style: secondary,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 手机上的一行：图标（图片是缩略图）+ 名字 /「修改时间 · 大小」+「⋯」。点一下打开，长按弹菜单
class MobileFileRow extends ConsumerWidget {
  const MobileFileRow({
    super.key,
    required this.entry,
    required this.index,
    required this.onTap,
    this.subtitle,
    this.onRemoveRecent,
  });

  final FileEntry entry;
  final int index;
  final EntryTap onTap;

  /// 默认是「修改时间 · 大小」
  final String? subtitle;

  final VoidCallback? onRemoveRecent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = t.colors;
    final e = entry;
    final meta = subtitle ?? entryMeta(context, e);
    return Pressable(
      onPressed: () => onTap(index),
      onLongPress: () => unawaited(
        showFileMenu(context, ref, e, onRemoveRecent: onRemoveRecent),
      ),
      pressScale: null,
      semanticLabel: e.name,
      builder: (context, states) => AnimatedSurface(
        stateKey: states.key,
        radius: t.radii.md,
        color: states.contains(WidgetState.pressed)
            ? c.fillStrong
            : const Color(0x00000000),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Row(
            children: [
              FileIcon(entry: e, size: CoverSizes.listMobile, thumbnail: true),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.text.body.copyWith(
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.caption.copyWith(color: c.textSecondary),
                      ),
                  ],
                ),
              ),
              Builder(
                builder: (context) => AppIconButton(
                  icon: AppIcons.dotsThree,
                  tooltip: context.l10n.files_more,
                  onPressed: () => unawaited(
                    showFileMenu(
                      context,
                      ref,
                      e,
                      onRemoveRecent: onRemoveRecent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 网格的一格：大图标或缩略图 + 两行名字
class FileGridTile extends ConsumerWidget {
  const FileGridTile({
    super.key,
    required this.entry,
    required this.index,
    required this.selected,
    required this.onTap,
    required this.iconSize,
  });

  final FileEntry entry;
  final int index;
  final bool selected;
  final EntryTap onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final c = t.colors;
    final e = entry;
    return GestureDetector(
      onSecondaryTapUp: (d) {
        onTap(index);
        unawaited(showFileMenu(context, ref, e, at: d.globalPosition));
      },
      child: Pressable(
        onPressed: () => onTap(index),
        onLongPress: () => unawaited(showFileMenu(context, ref, e)),
        pressScale: null,
        selected: selected,
        semanticLabel: e.name,
        builder: (context, states) => AnimatedSurface(
          stateKey: (states.key, selected),
          radius: t.radii.md,
          color: selected
              ? c.accentSoft
              : states.contains(WidgetState.pressed)
              ? c.fillStrong
              : states.contains(WidgetState.hovered)
              ? c.fill
              : const Color(0x00000000),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              children: [
                FileIcon(entry: e, size: iconSize, thumbnail: true),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  e.name,
                  maxLines: FileBrowserSizes.gridNameLines,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: t.text.caption.copyWith(
                    color: selected ? c.accentInk : c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
