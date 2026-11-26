import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:mosaic/modules/music/data/tag_reader.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

/// 交给扫描器的任务（要能发给别的 isolate，所以只放简单的数据）。
class ScanRequest {
  const ScanRequest({
    required this.roots,
    required this.known,
    required this.coversDir,
  });

  /// 用户选的曲库文件夹
  final List<String> roots;

  /// 数据库里记着的文件（增量扫描用）
  final Map<String, FileStamp> known;

  /// 封面存到哪个目录
  final String coversDir;
}

/// 扫描出来的一首歌：数据库一行需要的全部信息。
class ScannedTrack {
  const ScannedTrack({
    required this.path,
    required this.root,
    required this.stamp,
    required this.tags,
    required this.coverFile,
  });

  final String path;
  final String root;
  final FileStamp stamp;

  /// 封面原图已经写进封面目录，这里不再带着（[TrackTags.cover] 是 null）
  final TrackTags tags;

  /// 封面文件名（封面目录下面），没有封面时为 null
  final String? coverFile;
}

/// 扫描过程中发出的消息。
sealed class ScanEvent {
  const ScanEvent();
}

/// 找完文件、算好要做什么了
final class ScanPlanned extends ScanEvent {
  const ScanPlanned({
    required this.found,
    required this.toRead,
    required this.toRemove,
    required this.missingRoots,
  });

  /// 磁盘上一共找到多少个音频文件
  final int found;

  /// 要读标签的文件数（新的和变过的）
  final int toRead;

  /// 要从曲库里删掉的文件（磁盘上没了）
  final List<String> toRemove;

  /// 找不到的曲库文件夹（比如拔掉的移动硬盘）。**这些文件夹下的歌不会被删**
  final List<String> missingRoots;
}

/// 读好了一批
final class ScanBatch extends ScanEvent {
  const ScanBatch(this.tracks, {required this.done});

  final List<ScannedTrack> tracks;

  /// 到目前为止一共读了几个
  final int done;
}

/// 扫完了
final class ScanDone extends ScanEvent {
  const ScanDone({required this.failed});

  /// 标签读不出来的文件数（照样收录，标题用文件名）
  final int failed;
}

/// 扫描的主体：同步执行，通过 [emit] 发出进度。在后台 isolate 里调用（[scanInBackground]），
/// 测试里直接调用（传假的 [readTags]）。
void runScan(
  ScanRequest request,
  TagReader readTags,
  void Function(ScanEvent event) emit, {
  int batchSize = 50,
}) {
  final found = <String, FileStamp>{};
  final rootOf = <String, String>{};
  final missing = <String>[];
  for (final root in request.roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) {
      missing.add(root);
      continue;
    }
    _walk(dir, (path, stamp) {
      found[path] = stamp;
      rootOf[path] = root;
    });
  }

  // 找不到的文件夹：里面的歌先留着（可能只是移动硬盘没插）
  final known = {
    for (final MapEntry(:key, :value) in request.known.entries)
      if (!missing.any((root) => isInsideRoot(key, root))) key: value,
  };
  final plan = planScan(known: known, found: found);
  emit(
    ScanPlanned(
      found: found.length,
      toRead: plan.toRead.length,
      toRemove: plan.toRemove,
      missingRoots: missing,
    ),
  );

  final coversDir = Directory(request.coversDir)..createSync(recursive: true);
  var batch = <ScannedTrack>[];
  var done = 0;
  var failed = 0;
  for (final path in plan.toRead) {
    TrackTags tags;
    try {
      tags = readTags(path);
    } on Object {
      // 标签坏了或者格式不认识：照样收录，标题用文件名
      tags = const TrackTags();
      failed++;
    }
    String? coverFile;
    final cover = tags.cover;
    if (cover != null && cover.isNotEmpty) {
      coverFile = _saveCover(coversDir, cover, tags.coverMime);
    }
    batch.add(
      ScannedTrack(
        path: path,
        root: rootOf[path]!,
        stamp: found[path]!,
        tags: _withoutCover(tags),
        coverFile: coverFile,
      ),
    );
    done++;
    if (batch.length >= batchSize) {
      emit(ScanBatch(batch, done: done));
      batch = [];
    }
  }
  if (batch.isNotEmpty) emit(ScanBatch(batch, done: done));
  emit(ScanDone(failed: failed));
}

/// 在后台 isolate 里扫描，不卡界面。取消订阅会结束那个 isolate。
Stream<ScanEvent> scanInBackground(ScanRequest request) {
  late final StreamController<ScanEvent> out;
  final port = ReceivePort();
  Isolate? isolate;
  var closed = false;

  void finish() {
    if (closed) return;
    closed = true;
    port.close();
    unawaited(out.close());
  }

  out = StreamController<ScanEvent>(
    onListen: () async {
      port.listen((msg) {
        if (msg is ScanEvent) {
          out.add(msg);
          if (msg is ScanDone) finish();
        } else if (msg is List && msg.length == 2) {
          // isolate 里没接住的异常：[说明, 调用栈]
          out.addError(
            StateError('扫描失败：${msg[0]}'),
            StackTrace.fromString('${msg[1]}'),
          );
          finish();
        } else if (msg == null) {
          // isolate 结束了（正常情况下 ScanDone 已经先到了）
          finish();
        }
      });
      try {
        isolate = await Isolate.spawn(
          _scanEntry,
          (request, port.sendPort),
          onError: port.sendPort,
          onExit: port.sendPort,
          debugName: 'music-scan',
        );
      } on Object catch (e, s) {
        out.addError(e, s);
        finish();
      }
    },
    onCancel: () {
      isolate?.kill(priority: Isolate.immediate);
      finish();
    },
  );
  return out.stream;
}

void _scanEntry((ScanRequest, SendPort) args) {
  final (request, port) = args;
  runScan(request, readTrackTags, port.send);
}

/// 一层一层往下找音频文件。打不开的目录（没权限）跳过，不影响别的；跳过隐藏目录
void _walk(Directory dir, void Function(String path, FileStamp stamp) onFile) {
  final List<FileSystemEntity> entries;
  try {
    entries = dir.listSync(followLinks: false);
  } on FileSystemException {
    return;
  }
  for (final e in entries) {
    final name = fileNameOf(e.path);
    if (e is Directory) {
      if (!name.startsWith('.')) _walk(e, onFile);
    } else if (e is File && isAudioFile(e.path)) {
      try {
        final st = e.statSync();
        onFile(
          e.path,
          FileStamp(
            size: st.size,
            modifiedMs: st.modified.toUtc().millisecondsSinceEpoch,
          ),
        );
      } on FileSystemException {
        // 读不了属性的文件跳过
      }
    }
  }
}

/// 封面按内容去重：同样的图只存一份，文件名是指纹 + 扩展名
String _saveCover(Directory dir, List<int> bytes, String? mime) {
  final ext = switch (mime?.toLowerCase()) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    'image/gif' => 'gif',
    'image/bmp' => 'bmp',
    _ => 'jpg',
  };
  final name = '${fingerprint(bytes)}-${bytes.length}.$ext';
  final file = File('${dir.path}${Platform.pathSeparator}$name');
  if (!file.existsSync()) {
    // 先写临时文件再改名：扫描中途被打断也不会留下半张图
    final tmp = File('${file.path}.part');
    tmp.writeAsBytesSync(bytes, flush: true);
    tmp.renameSync(file.path);
  }
  return name;
}

TrackTags _withoutCover(TrackTags t) => TrackTags(
  title: t.title,
  artist: t.artist,
  albumArtist: t.albumArtist,
  album: t.album,
  trackNo: t.trackNo,
  discNo: t.discNo,
  year: t.year,
  genre: t.genre,
  durationMs: t.durationMs,
  bitrate: t.bitrate,
  sampleRate: t.sampleRate,
  hasLyrics: t.hasLyrics,
);

/// 读曲库外的一首歌（文件模块里点的音频，P3-5）：标签读不出来时按没有标签处理；
/// 封面和扫描时一样存进封面目录。放在后台 isolate 里调用
({TrackTags tags, String? coverFile}) readLooseTrack(
  String path,
  String coversDir, {
  TrackTags Function(String path) readTags = readTrackTags,
}) {
  TrackTags tags;
  try {
    tags = readTags(path);
  } on Object {
    tags = const TrackTags();
  }
  final cover = tags.cover;
  String? coverFile;
  if (cover != null && cover.isNotEmpty) {
    final dir = Directory(coversDir)..createSync(recursive: true);
    coverFile = _saveCover(dir, cover, tags.coverMime);
  }
  return (tags: _withoutCover(tags), coverFile: coverFile);
}
