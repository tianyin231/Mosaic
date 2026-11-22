import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';

/// 从一个音频文件里读出来的东西。字段都可能缺（文件没有标签）。
class TrackTags {
  const TrackTags({
    this.title,
    this.artist,
    this.albumArtist,
    this.album,
    this.trackNo,
    this.discNo,
    this.year,
    this.genre,
    this.durationMs,
    this.bitrate,
    this.sampleRate,
    this.hasLyrics = false,
    this.cover,
    this.coverMime,
  });

  final String? title;
  final String? artist;
  final String? albumArtist;
  final String? album;
  final int? trackNo;
  final int? discNo;
  final int? year;
  final String? genre;
  final int? durationMs;
  final int? bitrate;
  final int? sampleRate;
  final bool hasLyrics;

  /// 封面原图（优先取「封面」类型的图片，没有就取第一张）
  final Uint8List? cover;
  final String? coverMime;
}

/// 读标签的函数。扫描在后台 isolate 里调用它（同步、可能比较慢）；测试里换成假的。
typedef TagReader = TrackTags Function(String path);

/// 用 audio_metadata_reader 读标签（ADR-0009、ADR-0010）。读不了时抛异常，由扫描器兜底。
TrackTags readTrackTags(String path) {
  final file = File(path);
  // MP3：readMetadata 会把专辑艺人（TPE2）当成艺人，这里自己取 TPE1 / TPE2（ADR-0010）
  final all = readAllMetadata(file, getImage: true);
  if (all is Mp3Metadata) {
    final pic = _pickCover(all.pictures);
    final year = all.year ?? all.originalReleaseYear;
    return TrackTags(
      title: _clean(all.songName),
      artist: _clean(all.leadPerformer) ?? _clean(all.bandOrOrchestra),
      albumArtist: _clean(all.bandOrOrchestra),
      album: _clean(all.album),
      trackNo: all.trackNumber,
      discNo: all.discNumber,
      year: year == null || year <= 0 ? null : year,
      genre: all.genres.isEmpty ? null : _clean(all.genres.first),
      durationMs: all.duration?.inMilliseconds,
      bitrate: all.bitrate,
      sampleRate: all.samplerate,
      hasLyrics: _clean(all.lyric) != null,
      cover: pic?.bytes,
      coverMime: pic?.mimetype,
    );
  }
  final m = readMetadata(file, getImage: true);
  final pic = _pickCover(m.pictures);
  final year = m.year?.year;
  return TrackTags(
    title: _clean(m.title),
    artist: _clean(m.artist),
    albumArtist: _clean(m.albumArtist),
    album: _clean(m.album),
    trackNo: m.trackNumber,
    discNo: m.discNumber,
    year: year == null || year <= 0 ? null : year,
    genre: m.genres.isEmpty ? null : _clean(m.genres.first),
    durationMs: m.duration?.inMilliseconds,
    bitrate: m.bitrate,
    sampleRate: m.sampleRate,
    hasLyrics: _clean(m.lyrics) != null,
    cover: pic?.bytes,
    coverMime: pic?.mimetype,
  );
}

Picture? _pickCover(List<Picture> pictures) {
  if (pictures.isEmpty) return null;
  for (final p in pictures) {
    if (p.pictureType == PictureType.coverFront && p.bytes.isNotEmpty) {
      return p;
    }
  }
  return pictures.firstWhere(
    (p) => p.bytes.isNotEmpty,
    orElse: () => pictures.first,
  );
}

/// 去掉首尾空白和结尾的 \0（有些标签会带），空字符串当成没有
String? _clean(String? s) {
  if (s == null) return null;
  final t = s.replaceAll('\u0000', '').trim();
  return t.isEmpty ? null : t;
}
