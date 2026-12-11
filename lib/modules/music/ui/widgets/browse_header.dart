import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';
import 'package:mosaic/modules/music/ui/widgets/scan_status_banner.dart';

/// 视图的名字（侧栏子项、切换控件、页面标题共用）
String musicViewLabel(BuildContext context, MusicView v) {
  final l10n = context.l10n;
  return switch (v) {
    MusicView.songs => l10n.music_viewSongs,
    MusicView.albums => l10n.music_viewAlbums,
    MusicView.artists => l10n.music_viewArtists,
    MusicView.folders => l10n.music_viewFolders,
    MusicView.playlists => l10n.music_viewPlaylists,
  };
}

/// 曲库页的头部：标题 + 数量、视图切换（没有完整侧栏时）、搜索框和排序、扫描状态。
class BrowseHeader extends ConsumerStatefulWidget {
  const BrowseHeader({
    super.key,
    required this.view,
    required this.meta,
    this.actions,
  });

  final MusicView view;

  /// 标题旁边的数量（「1,234 首 · 80 小时」）
  final String meta;

  /// 「播放全部」「随机播放」（歌曲视图）
  final Widget? actions;

  @override
  ConsumerState<BrowseHeader> createState() => _BrowseHeaderState();
}

class _BrowseHeaderState extends ConsumerState<BrowseHeader> {
  // 搜索词放在 provider 里，切换视图（换了一个页面）时还在；输入框从它开始
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(musicQueryProvider));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final nav = AppLayout.navStyleFor(MediaQuery.sizeOf(context).width);
    final library = ref.watch(musicLibraryProvider);
    final view = widget.view;

    // 完整侧栏：视图切换在侧栏里，标题就是视图名。
    // 图标侧栏、手机：大标题「音乐」+ 切换控件
    final title = nav == NavStyle.sidebar
        ? musicViewLabel(context, view)
        : l10n.music_title;
    final switcher = nav == NavStyle.sidebar
        ? null
        : SegmentedControl<MusicView>(
            expand: mobile,
            segments: [
              for (final v in MusicView.values)
                AppSegment(value: v, label: musicViewLabel(context, v)),
            ],
            selected: view,
            onChanged: (v) => context.go(v.location),
          );
    final searchable = view != MusicView.folders;
    final sortable = view == MusicView.songs || view == MusicView.albums;

    final tools = Row(
      children: [
        if (searchable)
          Expanded(
            child: AppTextField(
              controller: _search,
              // 各视图搜的东西不一样，提示也照实写（UI-5）
              placeholder: switch (view) {
                MusicView.albums => l10n.music_searchAlbumsPlaceholder,
                MusicView.artists => l10n.music_searchArtistsPlaceholder,
                MusicView.playlists => l10n.music_searchPlaylistsPlaceholder,
                MusicView.songs ||
                MusicView.folders => l10n.music_searchPlaceholder,
              },
              icon: AppIcons.magnifyingGlass,
              clearable: true,
              onChanged: ref.read(musicQueryProvider.notifier).set,
            ),
          )
        else
          const Spacer(),
        if (sortable) ...[
          const SizedBox(width: AppSpacing.sm),
          Builder(
            builder: (context) => AppIconButton(
              icon: AppIcons.sortAscending,
              tooltip: l10n.music_sort,
              onPressed: () => unawaited(_openSortMenu(context)),
            ),
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppPageHeader.large(title: title, subtitle: widget.meta),
        if (widget.actions != null) ...[
          const SizedBox(height: AppSpacing.md),
          Align(alignment: Alignment.centerLeft, child: widget.actions),
        ],
        if (switcher != null) ...[
          const SizedBox(height: AppSpacing.md),
          Align(alignment: Alignment.centerLeft, child: switcher),
        ],
        const SizedBox(height: AppSpacing.md),
        if (mobile)
          tools
        else
          // 电脑上搜索框不用铺满
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppLayout.toolbarSearchWidth,
              ),
              child: tools,
            ),
          ),
        ValueListenableBuilder<LibraryStatus>(
          valueListenable: library.status,
          builder: (context, status, _) => ScanStatusBanner(status: status),
        ),
      ],
    );
  }

  Future<void> _openSortMenu(BuildContext buttonContext) {
    final l10n = context.l10n;
    final box = buttonContext.findRenderObject()! as RenderBox;
    final at = box.localToGlobal(Offset(0, box.size.height));
    final sort = ref.read(browseSortProvider);
    final ctl = ref.read(browseSortProvider.notifier);
    IconData? mark(bool on) => on ? AppIcons.check : null;
    final entries = widget.view == MusicView.songs
        ? <AppMenuEntry>[
            for (final (by, label) in [
              (SongSort.title, l10n.music_sortTitle),
              (SongSort.artist, l10n.music_sortArtist),
              (SongSort.album, l10n.music_sortAlbum),
              (SongSort.added, l10n.music_sortAdded),
              (SongSort.duration, l10n.music_sortDuration),
            ])
              AppMenuItem(
                label: label,
                icon: mark(sort.songs == by),
                onSelected: () => unawaited(ctl.sortSongs(by)),
              ),
          ]
        : <AppMenuEntry>[
            for (final (by, label) in [
              (AlbumSort.title, l10n.music_sortName),
              (AlbumSort.artist, l10n.music_sortArtist),
              (AlbumSort.year, l10n.music_sortYear),
            ])
              AppMenuItem(
                label: label,
                icon: mark(sort.albums == by),
                onSelected: () => unawaited(ctl.sortAlbums(by)),
              ),
          ];
    return showAppMenu(context, position: at, entries: entries);
  }
}
