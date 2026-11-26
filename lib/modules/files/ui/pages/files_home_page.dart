import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/segmented_control.dart';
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
                padding: EdgeInsets.fromLTRB(
                  inset,
                  inset,
                  inset,
                  AppSpacing.lg,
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
    final title = switch (nav) {
      NavStyle.sidebar => filesViewLabel(context, view),
      NavStyle.dock => l10n.files_title,
      _ => null,
    };
    final hasRecent = ref.watch(
      filesPrefsProvider.select((p) => p.recent.isNotEmpty),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) Text(title, style: t.text.largeTitle, maxLines: 1),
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

/// 一组的小标题（「收藏」「常用」「磁盘」）
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
      child: Text(
        text,
        style: t.text.caption.copyWith(
          color: t.colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// 「位置」：收藏 → 常用文件夹 → 磁盘（电脑）/ 存储（手机）
class _PlacesSliver extends ConsumerWidget {
  const _PlacesSliver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final favorites = ref.watch(filesPrefsProvider.select((p) => p.favorites));
    final places = ref.watch(placesProvider).value;
    final android = ref.watch(filePlacesProvider).browseBase != null;

    Widget folderTile({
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
          child: AppListTile(
            icon: icon,
            title: title,
            subtitle: subtitle,
            trailing: const Icon(AppIcons.caretRight),
            onTap: () => openEntry(context, ref, entry),
            onLongPress: () => unawaited(showFileMenu(context, ref, entry)),
          ),
        ),
      );
    }

    return SliverList.list(
      children: [
        if (favorites.isNotEmpty) ...[
          _SectionTitle(l10n.files_sectionFavorites),
          for (final f in favorites)
            folderTile(
              icon: AppIcons.folderStar,
              title: f.name,
              path: f.path,
              subtitle: f.path,
            ),
        ],
        if (places != null && places.folders.isNotEmpty) ...[
          _SectionTitle(l10n.files_sectionFolders),
          for (final p in places.folders)
            folderTile(
              icon: placeIcon(p.kind),
              title: placeLabel(context, p),
              path: p.path,
            ),
        ],
        if (places != null && places.roots.isNotEmpty) ...[
          _SectionTitle(
            android ? l10n.files_sectionStorage : l10n.files_sectionDrives,
          ),
          for (final p in places.roots)
            folderTile(
              icon: placeIcon(p.kind),
              title: placeLabel(context, p),
              path: p.path,
              subtitle: p.kind == PlaceKind.drive ? null : p.path,
            ),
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
            leading: FileIcon(
              entry: entry,
              size: context.tokens.formFactor == FormFactor.mobile
                  ? AppIconSizes.mobileNav
                  : AppIconSizes.list,
            ),
            title: entry.name,
            subtitle: missing ? l10n.files_missingShort : '$when · $parent',
            onTap: () {
              if (missing) {
                AppToast.show(context, l10n.files_fileMissing);
                remove();
                return;
              }
              openEntry(context, ref, entry);
            },
            onLongPress: () => unawaited(
              showFileMenu(context, ref, entry, onRemoveRecent: remove),
            ),
          ),
        );
      },
    );
  }
}
