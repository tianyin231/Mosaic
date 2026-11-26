import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_scanner.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

/// 音乐模块存在设置里的键（自动带 `music.` 前缀，docs/modules/music.md 第 5 节）。
abstract final class MusicSettingKeys {
  /// 曲库文件夹（字符串列表）
  static const folders = 'folders';

  /// 打开 App（初始化模块）时自动检查新歌，默认开
  static const autoScan = 'autoScan';

  /// 上次扫描完成的时间（UTC 毫秒）和当时的歌曲数，设置页显示用
  static const lastScanMs = 'lastScanMs';
  static const lastScanCount = 'lastScanCount';

  /// 正在播放页用封面颜色做背景（关掉是深灰底），默认开
  static const coverBackground = 'coverBackground';
}

/// 扫描状态（界面显示用）。
@immutable
class LibraryStatus {
  const LibraryStatus({
    this.scanning = false,
    this.done = 0,
    this.total = 0,
    this.missingRoots = const [],
    this.failed = false,
  });

  final bool scanning;

  /// 正在读标签的进度：读了几个 / 一共几个（找文件阶段 total 是 0）
  final int done;
  final int total;

  /// 找不到的曲库文件夹（比如移动硬盘没插）
  final List<String> missingRoots;

  /// 上一次扫描出错了（细节在日志里）
  final bool failed;
}

/// 运行一次扫描的函数：正式用后台 isolate（[scanInBackground]），测试里直接在当前 isolate 跑。
typedef ScanRunner = Stream<ScanEvent> Function(ScanRequest request);

/// 曲库：管曲库文件夹、扫描、把结果写进数据库（P2-4）。
///
/// 模块初始化时创建（`MusicModule.init`），关掉模块时 [dispose]。
class MusicLibrary {
  MusicLibrary({
    required this.db,
    required this.settings,
    required this.coversDir,
    required this.log,
    ScanRunner? runScan,
    DateTime Function()? now,
  }) : _runScan = runScan ?? scanInBackground,
       _now = now ?? DateTime.now;

  final LibraryDatabase db;
  final ScopedSettings settings;
  final Directory coversDir;
  final Logger log;
  final ScanRunner _runScan;
  final DateTime Function() _now;

  final ValueNotifier<LibraryStatus> status = ValueNotifier(
    const LibraryStatus(),
  );

  StreamIterator<ScanEvent>? _scan;
  Completer<void>? _scanDone;
  bool _again = false;
  bool _disposed = false;

  List<String> get folders =>
      settings.getStringList(MusicSettingKeys.folders) ?? const [];

  bool get autoScan => settings.getBool(MusicSettingKeys.autoScan) ?? true;

  /// 封面文件的完整路径
  File coverFile(String name) =>
      File('${coversDir.path}${Platform.pathSeparator}$name');

  /// 加一个曲库文件夹并扫描。已经包含在曲库里时返回 false
  Future<bool> addFolder(String folder) async {
    final next = addRoot(folders, folder);
    if (next == null) return false;
    // 被新文件夹包含的旧文件夹，它们的歌换成新的 root（扫描时会重新归类）
    await settings.setStringList(MusicSettingKeys.folders, next);
    unawaited(rescan());
    return true;
  }

  /// 移除一个曲库文件夹：它下面的歌从曲库里去掉（不删文件）
  Future<void> removeFolder(String folder) async {
    final next = [
      for (final f in folders)
        if (f != folder) f,
    ];
    await settings.setStringList(MusicSettingKeys.folders, next);
    await db.removeRoot(folder);
    await _saveSummary();
  }

  /// 扫描（只读新的和变过的文件）。正在扫描时再调用，会在这次扫完后再扫一遍
  Future<void> rescan() {
    if (_disposed) return Future.value();
    final running = _scanDone;
    if (running != null) {
      _again = true;
      return running.future;
    }
    final done = _scanDone = Completer<void>();
    unawaited(_scanLoop().whenComplete(done.complete));
    return done.future;
  }

  Future<void> _scanLoop() async {
    do {
      _again = false;
      await _scanOnce();
    } while (_again && !_disposed);
    _scanDone = null;
  }

  Future<void> _scanOnce() async {
    final roots = folders;
    status.value = const LibraryStatus(scanning: true);
    final watch = Stopwatch()..start();
    var missing = const <String>[];
    var failed = 0;
    var total = 0;
    try {
      // 不在任何曲库文件夹里的旧记录（文件夹被移除、被合并）先清掉
      final known = await db.stamps();
      final orphans = [
        for (final path in known.keys)
          if (!roots.any((r) => isInsideRoot(path, r))) path,
      ];
      await db.removePaths(orphans);
      for (final p in orphans) {
        known.remove(p);
      }

      final events = StreamIterator(
        _runScan(
          ScanRequest(roots: roots, known: known, coversDir: coversDir.path),
        ),
      );
      _scan = events;
      // 一条一条按顺序处理：上一批写完数据库，才处理下一批
      while (await events.moveNext()) {
        final e = events.current;
        switch (e) {
          case ScanPlanned():
            missing = e.missingRoots;
            total = e.toRead;
            status.value = LibraryStatus(
              scanning: true,
              total: e.toRead,
              missingRoots: missing,
            );
            await db.removePaths(e.toRemove);
          case ScanBatch():
            await db.upsertTracks([for (final t in e.tracks) _row(t)]);
            status.value = LibraryStatus(
              scanning: true,
              done: e.done,
              total: total,
              missingRoots: missing,
            );
          case ScanDone():
            failed = e.failed;
        }
      }
      if (_disposed) return;
      await _saveSummary();
      log.info(
        '扫描完成：读了 $total 个文件，$failed 个标签读不出来，'
        '找不到的文件夹 ${missing.length} 个，用时 ${watch.elapsedMilliseconds} ms',
      );
      status.value = LibraryStatus(missingRoots: missing);
    } on Object catch (e, s) {
      log.warning('扫描失败', e, s);
      if (!_disposed) {
        status.value = LibraryStatus(missingRoots: missing, failed: true);
      }
    } finally {
      _scan = null;
    }
  }

  Future<void> _saveSummary() async {
    await settings.setInt(
      MusicSettingKeys.lastScanMs,
      _now().toUtc().millisecondsSinceEpoch,
    );
    await settings.setInt(
      MusicSettingKeys.lastScanCount,
      await db.trackCount(),
    );
  }

  /// 一个音频文件对应的歌（文件模块里点的，P3-5）：在曲库里就用曲库的那一行；
  /// 不在就现读标签，`id` 是 -1（不写进曲库，下次打开 App 时不会恢复到队列里）
  Future<TrackRow> trackForFile(String path) async {
    final known = (await db.tracksByPaths([path]))[path];
    if (known != null) return known;
    final covers = coversDir.path;
    final read = await Isolate.run(() => readLooseTrack(path, covers));
    final stat = await File(path).stat();
    final tags = read.tags;
    final title = tags.title ?? titleFromFileName(path);
    final duration = tags.durationMs ?? 0;
    final sep = path.lastIndexOf(RegExp(r'[\\/]'));
    return TrackRow(
      id: -1,
      path: path,
      root: '',
      folder: sep > 0 ? path.substring(0, sep) : path,
      fileSize: stat.size,
      modifiedMs: stat.modified.toUtc().millisecondsSinceEpoch,
      title: title,
      artist: tags.artist,
      albumArtist: tags.albumArtist,
      album: tags.album,
      discNo: tags.discNo,
      trackNo: tags.trackNo,
      year: tags.year,
      genre: tags.genre,
      durationMs: duration,
      bitrate: tags.bitrate,
      sampleRate: tags.sampleRate,
      format: extensionOf(path),
      coverFile: read.coverFile,
      hasLyrics: tags.hasLyrics,
      trackKey: trackKeyOf(
        title: title,
        artist: tags.artist,
        album: tags.album,
        durationMs: duration,
      ),
      addedMs: _now().toUtc().millisecondsSinceEpoch,
    );
  }

  TracksCompanion _row(ScannedTrack t) {
    final tags = t.tags;
    final title = tags.title ?? titleFromFileName(t.path);
    final duration = tags.durationMs ?? 0;
    final sep = t.path.lastIndexOf(RegExp(r'[\\/]'));
    return TracksCompanion.insert(
      path: t.path,
      root: t.root,
      folder: sep > 0 ? t.path.substring(0, sep) : t.path,
      fileSize: t.stamp.size,
      modifiedMs: t.stamp.modifiedMs,
      title: title,
      artist: Value(tags.artist),
      albumArtist: Value(tags.albumArtist),
      album: Value(tags.album),
      discNo: Value(tags.discNo),
      trackNo: Value(tags.trackNo),
      year: Value(tags.year),
      genre: Value(tags.genre),
      durationMs: duration,
      bitrate: Value(tags.bitrate),
      sampleRate: Value(tags.sampleRate),
      format: extensionOf(t.path),
      coverFile: Value(t.coverFile),
      hasLyrics: Value(tags.hasLyrics),
      trackKey: trackKeyOf(
        title: title,
        artist: tags.artist,
        album: tags.album,
        durationMs: duration,
      ),
      addedMs: _now().toUtc().millisecondsSinceEpoch,
    );
  }

  Future<void> dispose() async {
    _disposed = true;
    // 取消正在进行的扫描（会结束后台 isolate），等它收尾，再关数据库
    await _scan?.cancel();
    await _scanDone?.future;
    status.dispose();
    await db.close();
  }
}
