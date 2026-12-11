import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPage;
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/shell_accessory.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/data/music_player.dart';
import 'package:mosaic/modules/music/data/music_search.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_actions.dart';
import 'package:mosaic/modules/music/ui/pages/album_page.dart';
import 'package:mosaic/modules/music/ui/pages/artist_page.dart';
import 'package:mosaic/modules/music/ui/pages/browse_page.dart';
import 'package:mosaic/modules/music/ui/pages/folder_page.dart';
import 'package:mosaic/modules/music/ui/pages/playlist_page.dart';
import 'package:mosaic/modules/music/ui/widgets/browse_header.dart';
import 'package:mosaic/modules/music/ui/widgets/music_settings_section.dart';
import 'package:mosaic/modules/music/ui/widgets/now_playing_home_widget.dart';
import 'package:mosaic/modules/music/ui/widgets/player_bar.dart';
import 'package:mosaic/modules/music/ui/controllers/player_providers.dart';

/// 音乐模块（docs/modules/music.md）。P2-4 曲库；P2-5 浏览；P2-6 播放；P2-7 正在播放页；P2-8 歌词；P2-9 迷你播放条；P2-11 命令、首页小组件、搜索；P2-12 收藏和歌单。
///
/// id `music` 是正式的，以后不改。
class MusicModule extends AppModule implements MusicLibraryOwner {
  /// [openDatabase] 和 [scanRunner] 给测试用：换成内存数据库、在当前 isolate 里扫描
  MusicModule({
    LibraryDatabase Function(File file)? openDatabase,
    this.scanRunner,
  }) : _openDatabase = openDatabase ?? LibraryDatabase.open;

  final LibraryDatabase Function(File file) _openDatabase;

  /// 为 null 时在后台 isolate 里扫描
  final ScanRunner? scanRunner;

  // 模块对象本身不变（const 构造的习惯），运行时的东西放在这个盒子里
  final _Runtime _runtime = _Runtime();

  @override
  MusicLibrary? get library => _runtime.library;

  @override
  String get id => musicModuleId;

  @override
  String title(BuildContext context) => context.l10n.music_title;

  @override
  String? description(BuildContext context) => context.l10n.music_description;

  @override
  IconData get icon => AppIcons.musicNotes;

  @override
  IconData get selectedIcon => AppIcons.musicNotesFill;

  /// 地址（docs/modules/music.md 第 3 节）：`/music/<视图>`，`/music` 跳到「歌曲」。
  ///
  /// 五种视图是**同一个页面**（固定的 key），切换视图只换内容、不推入；
  /// 这样详情页推进来时它也和别的页面一样往左让开、淡出（页面没有底色，不让开会叠在一起）。
  /// 详情页：`/music/albums/<id>`、`/music/artists/<id>`、`/music/folders/open?path=...`、
  /// `/music/playlists/<id>`（「我喜欢」是 `/music/playlists/favorites`）
  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/music',
      redirect: (context, state) =>
          state.uri.path == '/music' ? MusicView.songs.location : null,
      routes: [
        GoRoute(
          path: ':view',
          redirect: (context, state) =>
              _viewOf(state) == null ? MusicView.songs.location : null,
          pageBuilder: (context, state) => MaterialPage(
            key: const ValueKey('music-browse'),
            child: MusicBrowsePage(view: _viewOf(state)!),
          ),
          routes: [
            GoRoute(
              path: ':item',
              builder: (context, state) {
                final item = state.pathParameters['item']!;
                return switch (_viewOf(state)!) {
                  MusicView.albums => AlbumPage(albumId: item),
                  MusicView.artists => ArtistPage(artistId: item),
                  MusicView.folders => FolderPage(
                    path: state.uri.queryParameters['path'] ?? '',
                  ),
                  MusicView.playlists => PlaylistPage(playlistId: item),
                  MusicView.songs => const MusicBrowsePage(
                    view: MusicView.songs,
                  ),
                };
              },
            ),
          ],
        ),
      ],
    ),
  ];

  static MusicView? _viewOf(GoRouterState state) => MusicView.values
      .where((v) => v.path == state.pathParameters['view'])
      .firstOrNull;

  @override
  List<NavChild> navChildren(BuildContext context) => [
    for (final (v, icon) in [
      (MusicView.songs, AppIcons.musicNote),
      (MusicView.albums, AppIcons.vinylRecord),
      (MusicView.artists, AppIcons.microphoneStage),
      (MusicView.folders, AppIcons.folderSimple),
      (MusicView.playlists, AppIcons.playlist),
    ])
      NavChild(
        label: musicViewLabel(context, v),
        icon: icon,
        location: v.location,
      ),
  ];

  /// 迷你播放条（P2-9）：电脑浮在内容区底部，手机和 Dock 合在一起。
  /// 上次关 App 时队列里有歌，就在启动后提前初始化，让播放条早点出来
  @override
  late final ShellAccessory shellAccessory = ShellAccessory(
    visible: musicBarVisibleProvider,
    build: (context, slot) => MusicPlayerBar(slot: slot),
    initEarly: (context) =>
        context.settings.getBool(PlayerSettingKeys.hasQueue) ?? false,
  );

  /// 首页小组件「正在播放」（P2-11）。不让首页为它初始化模块（见 [NowPlayingHomeWidget]）
  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) => [
    HomeWidgetSpec(
      id: 'nowPlaying',
      title: context.l10n.music_nowPlaying,
      size: HomeWidgetSize.small,
      needsInit: false,
      builder: (context) => const NowPlayingHomeWidget(),
    ),
  ];

  /// 命令面板里的命令和快捷键（P2-11，docs/modules/music.md 第 4 节）。
  ///
  /// 快捷键在输入框里都让开；空格只在音乐页面（或正在播放页）上生效，别处留给按钮；
  /// 切歌的快捷键只在音乐模块已经初始化（用过音乐）后生效
  @override
  List<AppCommand> commands(BuildContext context) {
    final l10n = context.l10n;
    List<String> words(String s) => s.split(' ');
    return [
      AppCommand(
        id: 'playPause',
        title: l10n.music_cmdPlayPause,
        icon: AppIcons.play,
        keywords: words(l10n.music_cmdPlayPauseKeywords),
        shortcut: const SingleActivator(LogicalKeyboardKey.space),
        shortcutInTextField: false,
        shortcutEnabled: (c) =>
            MusicActions.isReady(c) && MusicActions.onMusicPage(c),
        run: (c) => unawaited(MusicActions.togglePlay(c)),
      ),
      AppCommand(
        id: 'next',
        title: l10n.music_next,
        icon: AppIcons.skipForward,
        keywords: words(l10n.music_cmdNextKeywords),
        shortcut: AppShortcuts.primary(LogicalKeyboardKey.arrowRight),
        shortcutInTextField: false,
        shortcutEnabled: MusicActions.isReady,
        run: (c) => unawaited(MusicActions.next(c)),
      ),
      AppCommand(
        id: 'previous',
        title: l10n.music_previous,
        icon: AppIcons.skipBack,
        keywords: words(l10n.music_cmdPreviousKeywords),
        shortcut: AppShortcuts.primary(LogicalKeyboardKey.arrowLeft),
        shortcutInTextField: false,
        shortcutEnabled: MusicActions.isReady,
        run: (c) => unawaited(MusicActions.previous(c)),
      ),
      AppCommand(
        id: 'shuffleAll',
        title: l10n.music_cmdShuffleAll,
        icon: AppIcons.shuffle,
        keywords: words(l10n.music_cmdShuffleAllKeywords),
        run: (c) => unawaited(MusicActions.shuffleAll(c)),
      ),
      AppCommand(
        id: 'openPlayer',
        title: l10n.music_openPlayer,
        icon: AppIcons.waveform,
        keywords: words(l10n.music_cmdOpenPlayerKeywords),
        run: (c) => unawaited(MusicActions.openPlayer(c)),
      ),
      AppCommand(
        id: 'toggleFavorite',
        title: l10n.music_cmdToggleFavorite,
        icon: AppIcons.heart,
        keywords: words(l10n.music_cmdToggleFavoriteKeywords),
        run: (c) => unawaited(MusicActions.toggleFavorite(c)),
      ),
      AppCommand(
        id: 'rescan',
        title: l10n.music_cmdRescan,
        icon: AppIcons.arrowClockwise,
        keywords: words(l10n.music_cmdRescanKeywords),
        run: MusicActions.rescan,
      ),
    ];
  }

  /// 文件模块里点音频文件时交给音乐播放（P3-5）：插到正在放的后面马上放，不要求在曲库里
  @override
  List<FileHandler> get fileHandlers => [
    FileHandler(
      id: 'music.play',
      label: (context) => context.l10n.music_openWithMusic,
      icon: AppIcons.musicNotes,
      extensions: audioExtensions,
      priority: 10,
      open: MusicActions.playFile,
    ),
  ];

  @override
  bool get searchable => true;

  /// 命令面板里搜歌名、专辑、艺人（P2-11）：点歌马上放（插到正在放的后面），点专辑、艺人打开它的页面
  @override
  Future<List<SearchResult>> search(BuildContext context, String query) async {
    final l10n = context.l10n;
    final engine = _runtime.search;
    if (engine == null) return const [];
    final hits = await engine.search(query);
    return [
      for (final h in hits)
        switch (h) {
          SongHit(:final track) => SearchResult(
            title: track.row.title,
            subtitle: track.row.artist ?? l10n.music_unknownArtist,
            icon: AppIcons.musicNote,
            open: (c) => unawaited(MusicActions.playNow(c, track.row)),
          ),
          AlbumHit(:final album) => SearchResult(
            title: album.title ?? l10n.music_unknownAlbum,
            subtitle: l10n.music_searchAlbum(
              album.artist ?? l10n.music_unknownArtist,
            ),
            icon: AppIcons.vinylRecord,
            open: (c) => c.go('${MusicView.albums.location}/${album.id}'),
          ),
          ArtistHit(:final artist) => SearchResult(
            title: artist.name ?? l10n.music_unknownArtist,
            subtitle: l10n.music_searchArtist(artist.tracks.length),
            icon: AppIcons.microphoneStage,
            open: (c) => c.go('${MusicView.artists.location}/${artist.id}'),
          ),
        },
    ];
  }

  @override
  Widget? buildSettingsSection(BuildContext context) =>
      const MusicSettingsSection();

  @override
  Future<void> init(ModuleContext context) async {
    final sep = Platform.pathSeparator;
    final covers = Directory('${context.dataDir.path}${sep}covers');
    await covers.create(recursive: true);
    final db = _openDatabase(
      File('${context.dataDir.path}${sep}library.sqlite'),
    );
    final lib = MusicLibrary(
      db: db,
      settings: context.settings,
      coversDir: covers,
      log: context.log,
      runScan: scanRunner,
    );
    _runtime.library = lib;
    _runtime.search = MusicSearch(db);
    if (lib.autoScan && lib.folders.isNotEmpty) unawaited(lib.rescan());
  }

  @override
  Future<void> dispose() async {
    final lib = _runtime.library;
    final search = _runtime.search;
    _runtime.library = null;
    _runtime.search = null;
    await search?.dispose();
    await lib?.dispose();
  }
}

class _Runtime {
  MusicLibrary? library;
  MusicSearch? search;
}
