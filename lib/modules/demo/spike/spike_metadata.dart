// P2-1 技术验证（spike）专用，只在 spike/p2-1 分支上，不合并进 main。
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

/// 从一个文件里读出来的标签（只留简单类型，能在 isolate 之间传）
class SpikeTags {
  const SpikeTags({
    required this.path,
    required this.readMs,
    this.title,
    this.artist,
    this.album,
    this.duration,
    this.bitrate,
    this.sampleRate,
    this.cover,
    this.hasLyrics = false,
    this.error,
  });

  final String path;

  /// 读标签用了多少毫秒（含封面）
  final int readMs;
  final String? title;
  final String? artist;
  final String? album;
  final Duration? duration;
  final int? bitrate;
  final int? sampleRate;
  final Uint8List? cover;
  final bool hasLyrics;
  final String? error;
}

/// 在后台 isolate 里读标签和封面（以后扫曲库也要这样，不卡界面）
Future<SpikeTags> readSpikeTags(String path) => Isolate.run(() {
  final watch = Stopwatch()..start();
  try {
    final m = readMetadata(File(path), getImage: true);
    return SpikeTags(
      path: path,
      readMs: watch.elapsedMilliseconds,
      title: m.title,
      artist: m.artist,
      album: m.album,
      duration: m.duration,
      bitrate: m.bitrate,
      sampleRate: m.sampleRate,
      cover: m.pictures.isEmpty ? null : m.pictures.first.bytes,
      hasLyrics: (m.lyrics ?? '').trim().isNotEmpty,
    );
  } on Object catch (e) {
    return SpikeTags(
      path: path,
      readMs: watch.elapsedMilliseconds,
      error: '$e',
    );
  }
});
