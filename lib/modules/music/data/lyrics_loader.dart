import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:charset/charset.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/modules/music/domain/lyrics.dart';

/// 找一首歌的歌词（P2-8，docs/modules/music.md 第 2 节）：
/// 1. 歌曲旁边的同名 `.lrc`（扩展名不分大小写）
/// 2. 标签里内嵌的歌词（扫描时记下了有没有：[hasEmbedded]）
///
/// 都没有、或者读不出来时返回 null。
Future<Lyrics?> loadLyrics(
  String audioPath, {
  required bool hasEmbedded,
  required Logger log,
}) async {
  try {
    final sidecar = await findLrcFile(audioPath);
    if (sidecar != null) {
      final parsed = parseLyrics(
        decodeLyricsBytes(await sidecar.readAsBytes()),
      );
      if (parsed != null) return parsed;
    }
  } on Object catch (e, s) {
    log.info('读 .lrc 失败：$audioPath', e, s);
  }
  if (!hasEmbedded) return null;
  try {
    // 读标签可能要读不少字节（FLAC 前面有封面），放到后台 isolate
    final text = await Isolate.run(() => readEmbeddedLyrics(audioPath));
    return text == null ? null : parseLyrics(text);
  } on Object catch (e, s) {
    log.info('读内嵌歌词失败：$audioPath', e, s);
    return null;
  }
}

/// 歌曲旁边的同名 `.lrc`：先试 `.lrc`、`.LRC`，再在文件夹里不分大小写找
Future<File?> findLrcFile(String audioPath) async {
  final dot = audioPath.lastIndexOf('.');
  final sep = audioPath.lastIndexOf(RegExp(r'[\\/]'));
  final base = dot > sep ? audioPath.substring(0, dot) : audioPath;
  for (final ext in const ['.lrc', '.LRC']) {
    final f = File('$base$ext');
    if (await f.exists()) return f;
  }
  if (sep < 0) return null;
  final dir = Directory(audioPath.substring(0, sep));
  final want = '${base.substring(sep + 1)}.lrc'.toLowerCase();
  await for (final e in dir.list(followLinks: false)) {
    if (e is File) {
      final name = e.path.substring(e.path.lastIndexOf(RegExp(r'[\\/]')) + 1);
      if (name.toLowerCase() == want) return e;
    }
  }
  return null;
}

/// 把歌词文件的字节变成文字：有 BOM 按 BOM（UTF-8 / UTF-16）；
/// 否则先按 UTF-8，出现无效字节再按 GBK（老的中文 .lrc 很多是 GBK，docs/modules/music.md 第 10 节）
String decodeLyricsBytes(Uint8List bytes) {
  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    return utf8.decode(bytes.sublist(3), allowMalformed: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
    return _utf16(bytes.sublist(2), littleEndian: true);
  }
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
    return _utf16(bytes.sublist(2), littleEndian: false);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return gbk.decode(bytes);
  }
}

String _utf16(Uint8List b, {required bool littleEndian}) {
  final units = <int>[
    for (var i = 0; i + 1 < b.length; i += 2)
      littleEndian ? b[i] | b[i + 1] << 8 : b[i] << 8 | b[i + 1],
  ];
  return String.fromCharCodes(units);
}

/// 标签里内嵌的歌词（MP3 的 USLT、FLAC / OGG 的 LYRICS、M4A 的 ©lyr），没有时是 null
String? readEmbeddedLyrics(String path) {
  final text = readMetadata(File(path)).lyrics?.replaceAll('\u0000', '');
  return text == null || text.trim().isEmpty ? null : text;
}
