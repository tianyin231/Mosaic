import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/music_library.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/ui/pages/music_page.dart';
import 'package:mosaic/modules/music/ui/widgets/music_settings_section.dart';

/// 音乐模块（docs/modules/music.md）。P2-4：曲库（选文件夹、后台扫描、读标签和封面、存数据库）。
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

  @override
  List<RouteBase> get routes => [
    GoRoute(path: '/music', builder: (context, state) => const MusicPage()),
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
