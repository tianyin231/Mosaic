import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/sheet.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/domain/play_queue.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/level_meter.dart';
import 'package:mosaic/modules/music/ui/widgets/player_controls.dart';
import 'package:mosaic/modules/music/ui/widgets/track_cover.dart';

/// 弹出播放队列（电脑上是居中的弹窗，手机上是 Sheet）。
/// 电脑上从右边滑出的面板等 P2-9 迷你播放条挪进外壳时再做
Future<void> showQueue(BuildContext context) =>
    showAppSheet<void>(context, builder: (_) => const QueueView());

/// 播放队列：正在播放 + 接下来（可以拖动排序、移出、清空，点一首就放它）。
class QueueView extends ConsumerWidget {
  const QueueView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final player = ref.watch(musicPlayerProvider);
    final library = ref.watch(musicLibraryProvider);
    return PlayerStateBuilder(
      player: player,
      builder: (context, state) {
        final queue = player.queue;
        final current = queue.current;
        final upcoming = queue.upcoming;
        final base = queue.index + 1;
        Widget heading(String text, {Widget? trailing}) => Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: t.text.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.colors.textSecondary,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.music_queue, style: t.text.title),
            if (current != null) ...[
              heading(l10n.music_nowPlaying),
              _QueueRow(
                entry: current,
                library: library,
                trailing: LevelMeter(playing: state.playing),
                selected: true,
              ),
            ],
            heading(
              l10n.music_upNext,
              trailing: upcoming.isEmpty
                  ? null
                  : AppButton(
                      label: l10n.music_clearUpNext,
                      variant: AppButtonVariant.plain,
                      onPressed: () => unawaited(player.clearUpcoming()),
                    ),
            ),
            if (upcoming.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  l10n.music_upNextEmpty,
                  textAlign: TextAlign.center,
                  style: t.text.callout.copyWith(color: t.colors.textSecondary),
                ),
              )
            else
              Flexible(
                child: ReorderableList(
                  shrinkWrap: true,
                  itemCount: upcoming.length,
                  onReorderItem: (from, to) =>
                      unawaited(player.move(base + from, base + to)),
                  proxyDecorator: (child, index, animation) => AppSurface(
                    radius: t.radii.md,
                    color: t.colors.bgElevated,
                    shadows: t.shadows.floating,
                    child: child,
                  ),
                  itemBuilder: (context, i) => _QueueRow(
                    key: ValueKey(upcoming[i].id),
                    entry: upcoming[i],
                    library: library,
                    dragIndex: i,
                    onTap: () => unawaited(player.jumpTo(base + i)),
                    trailing: AppIconButton(
                      icon: AppIcons.x,
                      tooltip: l10n.music_removeFromQueue,
                      onPressed: () => unawaited(player.remove(upcoming[i])),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    super.key,
    required this.entry,
    required this.library,
    this.trailing,
    this.onTap,
    this.dragIndex,
    this.selected = false,
  });

  final QueueEntry<TrackRow> entry;
  final MusicLibrary library;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// 能拖动时是它在「接下来」里的位置
  final int? dragIndex;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final r = entry.item;
    final tile = AppListTile(
      title: r.title,
      subtitle: r.artist ?? l10n.music_unknownArtist,
      selected: selected,
      leading: TrackCover(
        file: r.coverFile == null ? null : library.coverFile(r.coverFile!),
        size: mobile ? CoverSizes.listMobile : CoverSizes.listDesktop,
      ),
      trailing: trailing,
      onTap: onTap,
    );
    final index = dragIndex;
    if (index == null) return tile;
    // 电脑上按住手柄拖；手机上长按整行拖（手柄也能直接拖）
    final handle = ReorderableDragStartListener(
      index: index,
      child: Semantics(
        label: l10n.music_dragToReorder,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Icon(
            AppIcons.dotsSixVertical,
            size: AppIconSizes.list,
            color: t.colors.textTertiary,
          ),
        ),
      ),
    );
    final row = Row(
      children: [
        handle,
        Expanded(child: tile),
      ],
    );
    return mobile
        ? ReorderableDelayedDragStartListener(index: index, child: row)
        : row;
  }
}
