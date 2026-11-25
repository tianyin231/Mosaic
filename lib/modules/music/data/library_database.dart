import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:mosaic/modules/music/data/library_database.steps.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

part 'library_database.g.dart';

/// 曲库里的一首歌（P2-4）。**这是缓存**（ADR-0003 第 6 条）：可以删掉重新扫描，不同步。
///
/// 收藏、歌单这些用户数据以后放在别的表里，用 [trackKey] 认歌，不用这里的 [id]。
@DataClassName('TrackRow')
@TableIndex(name: 'tracks_track_key', columns: {#trackKey})
@TableIndex(name: 'tracks_root', columns: {#root})
class Tracks extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// 文件的绝对路径
  TextColumn get path => text().unique()();

  /// 属于哪个曲库文件夹（用户选的那个）
  TextColumn get root => text()();

  /// 文件所在的目录
  TextColumn get folder => text()();

  IntColumn get fileSize => integer()();

  /// 文件的修改时间（UTC 毫秒）。和 [fileSize] 一起判断文件变没变
  IntColumn get modifiedMs => integer()();

  /// 没有标题标签时是文件名（去掉扩展名）
  TextColumn get title => text()();
  TextColumn get artist => text().nullable()();
  TextColumn get albumArtist => text().nullable()();
  TextColumn get album => text().nullable()();
  IntColumn get discNo => integer().nullable()();
  IntColumn get trackNo => integer().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get genre => text().nullable()();

  /// 时长（毫秒）；读不出来时是 0
  IntColumn get durationMs => integer()();
  IntColumn get bitrate => integer().nullable()();
  IntColumn get sampleRate => integer().nullable()();

  /// 扩展名，小写不带点（mp3、flac……）
  TextColumn get format => text()();

  /// 封面文件名（`covers/` 下面），没有封面时为空
  TextColumn get coverFile => text().nullable()();
  BoolColumn get hasLyrics => boolean().withDefault(const Constant(false))();

  /// 跨设备认歌用的键（[trackKeyOf]）
  TextColumn get trackKey => text()();

  /// 第一次收进曲库的时间（UTC 毫秒）。重新扫描不会改
  IntColumn get addedMs => integer()();
}

/// 收藏（「我喜欢」，P2-12）。**用户数据**（ADR-0003）：UUID v7 主键、UTC 毫秒时间、软删除。
///
/// 用 [trackKey] 认歌，重新扫描、换了文件夹都不会丢。同一首歌最多一条没删除的记录
/// （以后同步时别的设备也可能各收藏一次，读的时候按 [trackKey] 去重）。
@DataClassName('FavoriteRow')
@TableIndex(name: 'favorites_track_key', columns: {#trackKey})
class Favorites extends Table {
  TextColumn get id => text()();
  TextColumn get trackKey => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 歌单（P2-12，用户数据，规则同 [Favorites]）。
@DataClassName('PlaylistRow')
class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 歌单里的歌（P2-12，用户数据，规则同 [Favorites]）。
///
/// [position] 是排序用的小数：插到两首之间时取中间值，不用改其他行（domain/playlist_order.dart）。
@DataClassName('PlaylistItemRow')
@TableIndex(name: 'playlist_items_playlist', columns: {#playlistId})
class PlaylistItems extends Table {
  TextColumn get id => text()();
  TextColumn get playlistId => text()();
  TextColumn get trackKey => text()();
  RealColumn get position => real()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  IntColumn get deletedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 音乐模块的数据库：`<数据目录>/library.sqlite`（ARCHITECTURE 第 7 节）。
///
/// [Tracks] 是缓存，收藏和歌单是用户数据（v2，P2-12）。
///
/// **改了表结构必须升 [schemaVersion]、写迁移、加迁移测试**（铁律 6），
/// 然后运行 `bash tools/dev/gen.sh`（ADR-0010）。
@DriftDatabase(tables: [Tracks, Favorites, Playlists, PlaylistItems])
class LibraryDatabase extends _$LibraryDatabase {
  LibraryDatabase(super.executor);

  /// 打开（没有就新建）数据库文件。真正的读写在后台 isolate 里做，不卡界面
  factory LibraryDatabase.open(File file) => LibraryDatabase(
    driftDatabase(
      name: 'music_library',
      native: DriftNativeOptions(databasePath: () async => file.path),
    ),
  );

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // 每一步用当时那一版的表结构（library_database.steps.dart，gen.sh 生成），以后改表也不影响旧的步骤
    onUpgrade: stepByStep(
      // v2（P2-12）：加收藏和歌单，曲库不动
      from1To2: (m, schema) async {
        await m.createTable(schema.favorites);
        await m.createTable(schema.playlists);
        await m.createTable(schema.playlistItems);
        await m.createIndex(schema.favoritesTrackKey);
        await m.createIndex(schema.playlistItemsPlaylist);
      },
    ),
  );

  /// 曲库里每个文件记着的大小和修改时间（增量扫描用）
  Future<Map<String, FileStamp>> stamps() async {
    final q = selectOnly(tracks)
      ..addColumns([tracks.path, tracks.fileSize, tracks.modifiedMs]);
    final rows = await q.get();
    return {
      for (final r in rows)
        r.read(tracks.path)!: FileStamp(
          size: r.read(tracks.fileSize)!,
          modifiedMs: r.read(tracks.modifiedMs)!,
        ),
    };
  }

  /// 新增或更新（按 path）。更新时保留原来的 [Tracks.addedMs]
  Future<void> upsertTracks(List<TracksCompanion> rows) async {
    if (rows.isEmpty) return;
    await batch((b) {
      for (final row in rows) {
        b.insert(
          tracks,
          row,
          onConflict: DoUpdate(
            (_) => row.copyWith(addedMs: const Value.absent()),
            target: [tracks.path],
          ),
        );
      }
    });
  }

  Future<void> removePaths(List<String> paths) async {
    if (paths.isEmpty) return;
    // SQLite 一条语句里的参数有上限，分批删
    for (var i = 0; i < paths.length; i += 500) {
      final part = paths.sublist(i, (i + 500).clamp(0, paths.length));
      await (delete(tracks)..where((t) => t.path.isIn(part))).go();
    }
  }

  /// 移除一个曲库文件夹下的所有歌（用户在设置里移除文件夹时）
  Future<int> removeRoot(String root) =>
      (delete(tracks)..where((t) => t.root.equals(root))).go();

  Future<int> trackCount() async {
    final count = tracks.id.count();
    final q = selectOnly(tracks)..addColumns([count]);
    return (await q.getSingle()).read(count)!;
  }

  /// 按路径查歌（恢复上次的播放队列用）。找不到的路径不在结果里
  Future<Map<String, TrackRow>> tracksByPaths(List<String> paths) async {
    final out = <String, TrackRow>{};
    for (var i = 0; i < paths.length; i += 500) {
      final part = paths.sublist(i, (i + 500).clamp(0, paths.length));
      final rows = await (select(
        tracks,
      )..where((t) => t.path.isIn(part))).get();
      for (final r in rows) {
        out[r.path] = r;
      }
    }
    return out;
  }

  /// 全部歌曲（一次性读出来，「随机播放全部」用）
  Future<List<TrackRow>> allTracks() => select(tracks).get();

  /// 全部歌曲，变了就重新发出（浏览页的曲库索引用）
  Stream<List<TrackRow>> watchAll() => (select(
    tracks,
  )..orderBy([(t) => OrderingTerm(expression: t.title)])).watch();
}
