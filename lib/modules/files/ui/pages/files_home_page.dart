import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/settings_rows.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/places_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/file_icon.dart';
import 'package:mosaic/modules/files/ui/widgets/file_rows.dart';
import 'package:mosaic/modules/files/ui/widgets/files_notice.dart';
import 'package:mosaic/modules/files/ui/widgets/storage_gate.dart';

String filesViewLabel(BuildContext context, FilesView v) => switch (v) {
  FilesView.places => context.l10n.files_viewPlaces,
  FilesView.recent => context.l10n.files_viewRecent,
};

/// 文件模块的首页（P3-3）：「位置」「最近」两个视图，地址 `/files/<视图>`。
///
/// 两个视图是同一个页面（固定 key），切换时只换内容、新内容淡入（和音乐的视图一样）。
/// 电脑上（完整侧栏）在侧栏「文件」下面切换；窄窗口和手机上用页面里的分段控件。
class FilesHomePage extends ConsumerWidget {
  const FilesHomePage({super.key, required this.view});

  final FilesView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    final slivers = switch (view) {
      FilesView.places => const [_PlacesSliver()],
      FilesView.recent => const [_RecentSliver()],
    };
    return TweenAnimationBuilder<double>(
      key: ValueKey(view),
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.standard,
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      // SafeArea：手机布局下避开底部的 Dock
      child: SafeArea(
        child: StorageGate(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                // 下面是一组组卡片（带小标题）时和设置页一样隔 xl
                padding: EdgeInsets.fromLTRB(
                  inset,
                  inset,
                  inset,
                  view == FilesView.places ? AppSpacing.xl : AppSpacing.lg,
                ),
                sliver: SliverToBoxAdapter(child: _Header(view: view)),
              ),
              for (final s in slivers)
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  sliver: s,
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxl)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.view});

  final FilesView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final nav = AppLayout.navStyleFor(MediaQuery.sizeOf(context).width);
    // 完整侧栏：视图切换在侧栏里，标题就是视图名；图标侧栏、手机：「文件」+ 切换控件
    final title = nav == NavStyle.sidebar
        ? filesViewLabel(context, view)
        : l10n.files_title;
    final hasRecent = ref.watch(
      filesPrefsProvider.select((p) => p.recent.isNotEmpty),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPageHeader.large(title: title),
        if (nav != NavStyle.sidebar) ...[
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedControl<FilesView>(
              expand: mobile,
              segments: [
                for (final v in FilesView.values)
                  AppSegment(value: v, label: filesViewLabel(context, v)),
              ],
              selected: view,
              onChanged: (v) => context.go(v.location),
            ),
          ),
        ],
        if (view == FilesView.recent && hasRecent) ...[
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: l10n.files_clearRecent,
              icon: AppIcons.trash,
              onPressed: () => unawaited(
                ref.read(filesPrefsProvider.notifier).clearRecent(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 「位置」：收藏 → 常用文件夹 → 磁盘（电脑）/ 存储（手机）。
///
/// 和设置页一样是一组一张卡片（UI-2：「去哪」这种入口列表用卡片分组，内容列表才铺开，DESIGN.md 第 9 节）
class _PlacesSliver extends ConsumerWidget {
  const _PlacesSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final favorites = ref.watch(filesPrefsProvider.select((p) => p.favorites));
    final places = ref.watch(placesProvider).value;
    final android = ref.watch(filePlacesProvider).browseBase != null;
    final caret = Icon(
      AppIcons.caretRight,
      size: AppIconSizes.list,
      color: t.colors.textTertiary,
    );

    Widget folderRow({
      required IconData icon,
      required String title,
      required String path,
      String? subtitle,
    }) {
      final entry = FileEntry(name: title, path: path, isDir: true);
      return Builder(
        builder: (context) => GestureDetector(
          onSecondaryTapUp: (d) => unawaited(
            showFileMenu(context, ref, entry, at: d.globalPosition),
          ),
          onLongPress: () => unawaited(showFileMenu(context, ref, entry)),
          child: SettingsRow(
            icon: icon,
            label: title,
            description: subtitle,
            trailing: caret,
            onTap: () => openEntry(context, ref, entry),
          ),
        ),
      );
    }

    final groups = [
      if (favorites.isNotEmpty)
        SettingsGroup(
          title: l10n.files_sectionFavorites,
          children: [
            for (final f in favorites)
              folderRow(
                icon: AppIcons.folderStar,
                title: f.name,
                path: f.path,
                subtitle: f.path,
              ),
          ],
        ),
      if (places != null && places.folders.isNotEmpty)
        SettingsGroup(
          title: l10n.files_sectionFolders,
          children: [
            for (final p in places.folders)
              folderRow(
                icon: placeIcon(p.kind),
                title: placeLabel(context, p),
                path: p.path,
              ),
          ],
        ),
      if (places != null && places.roots.isNotEmpty)
        SettingsGroup(
          title: android ? l10n.files_sectionStorage : l10n.files_sectionDrives,
          children: [
            for (final p in places.roots)
              folderRow(
                icon: placeIcon(p.kind),
                title: placeLabel(context, p),
                path: p.path,
                subtitle: p.kind == PlaceKind.drive ? null : p.path,
              ),
          ],
        ),
    ];
    return SliverList.list(
      children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xl),
          groups[i],
        ],
      ],
    );
  }
}

/// 「最近」：最近预览过的文件，最新的在前。找不到的显示成灰色，点了提示并移除
class _RecentSliver extends ConsumerWidget {
  const _RecentSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final recent = ref.watch(filesPrefsProvider.select((p) => p.recent));
    final exists = ref.watch(recentExistsProvider).value;
    if (recent.isEmpty) {
      return SliverToBoxAdapter(child: FilesNotice(l10n.files_recentEmpty));
    }
    final prefs = ref.read(filesPrefsProvider.notifier);
    return SliverList.builder(
      itemCount: recent.length,
      itemBuilder: (context, i) {
        final r = recent[i];
        final entry = FileEntry(
          name: FilePaths.nameOf(r.path),
          path: r.path,
          isDir: false,
        );
        final missing = exists != null && !exists.contains(r.path);
        final parent = FilePaths.parentOf(r.path) ?? '';
        final when = formatModified(context, r.openedAtMs);
        void remove() => unawaited(prefs.removeRecent(r.path));
        void open() {
          if (missing) {
            AppToast.show(context, l10n.files_fileMissing);
            remove();
            return;
          }
          openEntry(context, ref, entry);
        }

        final subtitle = missing ? l10n.files_missingShort : '$when · $parent';
        // 手机上和文件夹里的行一样（大图标、右边「⋯」，UI-6）：长按之外也看得到菜单（「从最近中移除」在里面）
        if (context.tokens.formFactor == FormFactor.mobile) {
          return SizedBox(
            height: context.tokens.density.mobileListRow,
            child: MobileFileRow(
              entry: entry,
              index: i,
              subtitle: subtitle,
              onTap: (_) => open(),
              onRemoveRecent: remove,
            ),
          );
        }
        return GestureDetector(
          onSecondaryTapUp: (d) => unawaited(
            showAppMenu(
              context,
              position: d.globalPosition,
              entries: fileMenuEntries(
                context,
                ref,
                entry,
                onRemoveRecent: remove,
              ),
            ),
          ),
          child: AppListTile(
            leading: FileIcon(entry: entry, size: AppIconSizes.list),
            title: entry.name,
            subtitle: subtitle,
            onTap: open,
            onLongPress: () => unawaited(
              showFileMenu(context, ref, entry, onRemoveRecent: remove),
            ),
          ),
        );
      },
    );
  }
}
