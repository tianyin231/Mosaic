import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_scanner.dart';
import 'package:mosaic/modules/music/data/tag_reader.dart';

/// 内存里的曲库数据库（测试结束自己关）。
LibraryDatabase memoryDb() {
  // 每个测试都新建一个，drift 会以为是重复打开同一个数据库而警告
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return LibraryDatabase(NativeDatabase.memory());
}

/// 假的读标签：文件内容就是「标题|艺人|专辑|时长毫秒|有没有封面(1/0)」，
/// 内容是 `bad` 时抛异常（模拟坏文件）。
TrackTags fakeTags(String path) {
  final text = File(path).readAsStringSync();
  if (text == 'bad') throw const FormatException('坏文件');
  final p = text.split('|');
  String? at(int i) => i < p.length && p[i].isNotEmpty ? p[i] : null;
  final hasCover = at(4) == '1';
  return TrackTags(
    title: at(0),
    artist: at(1),
    album: at(2),
    durationMs: int.tryParse(at(3) ?? ''),
    cover: hasCover ? Uint8List.fromList(utf8Cover(at(2) ?? '')) : null,
    coverMime: hasCover ? 'image/png' : null,
  );
}

/// 同一张专辑的封面内容一样（用来测去重）
List<int> utf8Cover(String album) => 'cover:$album'.codeUnits;

/// 在当前 isolate 里扫描（测试用，代替后台 isolate）
Stream<ScanEvent> scanHere(ScanRequest request) {
  final out = StreamController<ScanEvent>();
  Timer.run(() {
    try {
      runScan(request, fakeTags, out.add, batchSize: 2);
    } on Object catch (e, s) {
      out.addError(e, s);
    }
    unawaited(out.close());
  });
  return out.stream;
}

/// 写一个假的音乐文件
File writeTrack(Directory dir, String name, String content) {
  final f = File('${dir.path}${Platform.pathSeparator}$name');
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(content);
  return f;
}
