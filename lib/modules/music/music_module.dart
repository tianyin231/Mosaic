import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show MaterialPage;
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/pages/album_page.dart';
import 'package:mosaic/modules/music/ui/pages/artist_page.dart';
import 'package:mosaic/modules/music/ui/pages/browse_page.dart';
import 'package:mosaic/modules/music/ui/pages/folder_page.dart';
import 'package:mosaic/modules/music/ui/widgets/browse_header.dart';
import 'package:mosaic/modules/music/ui/widgets/music_settings_section.dart';

/// 音乐模块（docs/modules/music.md）。P2-4 曲库；P2-5 浏览（歌曲 / 专辑 / 艺人 / 文件夹）。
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
  /// 四种视图是**同一个页面**（固定的 key），切换视图只换内容、不推入；
  /// 这样详情页推进来时它也和别的页面一样往左让开、淡出（页面没有底色，不让开会叠在一起）。
  /// 详情页：`/music/albums/<id>`、`/music/artists/<id>`、`/music/folders/open?path=...`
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
    ])
      NavChild(
        label: musicViewLabel(context, v),
        icon: icon,
        location: v.location,
      ),
  ];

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
    if (lib.autoScan && lib.folders.isNotEmpty) unawaited(lib.rescan());
  }

  @override
  Future<void> dispose() async {
    final lib = _runtime.library;
    _runtime.library = null;
    await lib?.dispose();
  }
}

class _Runtime {
  MusicLibrary? library;
}
