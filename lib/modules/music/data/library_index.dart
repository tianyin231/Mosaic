import 'dart:convert';
import 'dart:isolate';

import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/domain/library_files.dart';

/// 曲库里的一首歌，带上排序和搜索要用的东西（算一次，后面直接用）。
class LibraryTrack {
  LibraryTrack(this.row)
    : titleKey = sortKeyOf(row.title),
      artistKey = sortKeyOf(row.artist ?? ''),
      albumKey = sortKeyOf(row.album ?? ''),
      search = PinyinText.of(
        '${row.title} ${row.artist ?? ''} ${row.album ?? ''}',
      );

  final TrackRow row;
  final String titleKey;
  final String artistKey;
  final String albumKey;
  final PinyinText search;
}

/// 一张专辑：按「专辑艺人（没有就用艺人）+ 专辑名」归组，合辑不会被拆散。
class AlbumGroup {
  AlbumGroup._({
    required this.id,
    required this.title,
    required this.artist,
    required this.tracks,
  }) : titleKey = sortKeyOf(title ?? ''),
       artistKey = sortKeyOf(artist ?? ''),
       search = PinyinText.of('${title ?? ''} ${artist ?? ''}');

  /// 稳定的 id（放进地址里）：归组用的文字的指纹
  final String id;

  /// null 表示「未知专辑」
  final String? title;

  /// null 表示「未知艺人」
  final String? artist;

  /// 按碟号、曲号排好
  final List<LibraryTrack> tracks;
  final String titleKey;
  final String artistKey;
  final PinyinText search;

  /// 用第一首有封面的歌的封面
  String? get coverFile {
    for (final t in tracks) {
      if (t.row.coverFile != null) return t.row.coverFile;
    }
    return null;
  }

  /// 年份：取歌里最常见的那个（有的专辑每首歌年份不一样）
  int? get year {
    final count = <int, int>{};
    for (final t in tracks) {
      final y = t.row.year;
      if (y != null) count[y] = (count[y] ?? 0) + 1;
    }
    if (count.isEmpty) return null;
    return count.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  int get durationMs => tracks.fold(0, (s, t) => s + t.row.durationMs);

  /// 有几张碟（大于 1 时专辑页按碟分组）
  int get discCount => tracks.map((t) => t.row.discNo ?? 1).toSet().length;
}

/// 一位艺人：按歌曲的「艺人」归组。
class ArtistGroup {
  ArtistGroup._({required this.id, required this.name, required this.tracks})
    : nameKey = sortKeyOf(name ?? ''),
      search = PinyinText.of(name ?? '');

  final String id;

  /// null 表示「未知艺人」
  final String? name;
  final List<LibraryTrack> tracks;
  final String nameKey;
  final PinyinText search;

  /// 这位艺人的歌所在的专辑（按年份从新到旧）
  late final List<AlbumGroup> albums;

  String? get coverFile {
    for (final a in albums) {
      final c = a.coverFile;
      if (c != null) return c;
    }
    return null;
  }
}

/// 整个曲库在内存里的样子：按专辑、艺人、文件夹分好组（P2-5）。
///
/// 从数据库的全部歌曲算出来，一万首也很快；在后台 isolate 里算（[buildInBackground]），不卡界面。
class LibraryIndex {
  LibraryIndex._(this.tracks, this.albums, this.artists, this.folderTracks)
    : _albums = {for (final a in albums) a.id: a},
      _artists = {for (final a in artists) a.id: a},
      _byKey = {for (final t in tracks.reversed) t.row.trackKey: t};

  static final empty = LibraryIndex._(const [], const [], const [], const {});

  factory LibraryIndex.build(List<TrackRow> rows) {
    final tracks = [for (final r in rows) LibraryTrack(r)];

    final albumMap = <String, List<LibraryTrack>>{};
    final albumInfo = <String, (String?, String?)>{};
    for (final t in tracks) {
      final artist = t.row.albumArtist ?? t.row.artist;
      final id = albumIdOf(t.row);
      (albumMap[id] ??= []).add(t);
      albumInfo[id] ??= (t.row.album, artist);
    }
    final albums = [
      for (final MapEntry(:key, :value) in albumMap.entries)
        AlbumGroup._(
          id: key,
          title: albumInfo[key]!.$1,
          artist: albumInfo[key]!.$2,
          tracks: value..sort(_byDiscAndTrack),
        ),
    ];
    final albumOf = {
      for (final a in albums)
        for (final t in a.tracks) t.row.id: a,
    };

    final artistMap = <String, List<LibraryTrack>>{};
    final artistName = <String, String?>{};
    for (final t in tracks) {
      final id = artistIdOf(t.row);
      (artistMap[id] ??= []).add(t);
      artistName[id] ??= t.row.artist;
    }
    final artists = [
      for (final MapEntry(:key, :value) in artistMap.entries)
        ArtistGroup._(id: key, name: artistName[key], tracks: value),
    ];
    for (final a in artists) {
      final seen = <String>{};
      a.albums = [
        for (final t in a.tracks)
          if (seen.add(albumOf[t.row.id]!.id)) albumOf[t.row.id]!,
      ]..sort((x, y) => (y.year ?? 0).compareTo(x.year ?? 0));
      a.tracks.sort((x, y) => x.titleKey.compareTo(y.titleKey));
    }

    final folders = <String, List<LibraryTrack>>{};
    for (final t in tracks) {
      (folders[t.row.folder] ??= []).add(t);
    }
    for (final list in folders.values) {
      list.sort((x, y) => x.titleKey.compareTo(y.titleKey));
    }

    // 默认顺序：歌按标题、专辑按名字、艺人按名字（未知的排最后）
    tracks.sort((x, y) => x.titleKey.compareTo(y.titleKey));
    albums.sort(_unknownLast((a) => a.title, (a) => a.titleKey));
    artists.sort(_unknownLast((a) => a.name, (a) => a.nameKey));
    return LibraryIndex._(tracks, albums, artists, folders);
  }

  /// 在后台 isolate 里算（歌少的时候直接算，省掉开 isolate 的时间）
  static Future<LibraryIndex> buildInBackground(List<TrackRow> rows) async {
    if (rows.length < 300) return LibraryIndex.build(rows);
    return Isolate.run(() => LibraryIndex.build(rows));
  }

  final List<LibraryTrack> tracks;
  final List<AlbumGroup> albums;
  final List<ArtistGroup> artists;

  /// 每个目录里直接放着的歌（按标题排好）
  final Map<String, List<LibraryTrack>> folderTracks;

  final Map<String, AlbumGroup> _albums;
  final Map<String, ArtistGroup> _artists;

  // 同一首歌（track_key 一样）在曲库里有好几份时，用排在最前的那份
  final Map<String, LibraryTrack> _byKey;

  AlbumGroup? album(String id) => _albums[id];
  ArtistGroup? artist(String id) => _artists[id];

  /// 按 `track_key` 找歌（收藏和歌单只记它，P2-12）。曲库里没有时返回 null
  LibraryTrack? byKey(String trackKey) => _byKey[trackKey];

  /// 某张专辑 / 某位艺人的 id（和 build 里的算法一样）
  static String idOf(String key) => fingerprint(utf8.encode(key));

  /// 这首歌属于哪张专辑（按「专辑艺人（没有就用艺人）+ 专辑名」归组）
  static String albumIdOf(TrackRow row) {
    final artist = row.albumArtist ?? row.artist;
    return idOf(
      '${(artist ?? '').toLowerCase()}\u0001${(row.album ?? '').toLowerCase()}',
    );
  }

  /// 这首歌属于哪位艺人（按歌曲的「艺人」归组）
  static String artistIdOf(TrackRow row) =>
      idOf((row.artist ?? '').toLowerCase());

  /// [folder] 下面的一层子目录（里面或更深处有歌的），按名字排好。
  ///
  /// [folder] 为 null 时返回曲库文件夹本身（[roots]）里有歌的那些。
  List<String> subfolders(String folder) {
    final sep = folder.contains('\\') ? '\\' : '/';
    final prefix = folder.endsWith(sep) ? folder : '$folder$sep';
    final out = <String>{};
    for (final f in folderTracks.keys) {
      if (f.length > prefix.length && f.startsWith(prefix)) {
        final rest = f.substring(prefix.length);
        final i = rest.indexOf(RegExp(r'[\\/]'));
        out.add(prefix + (i < 0 ? rest : rest.substring(0, i)));
      }
    }
    final list = out.toList()
      ..sort(
        (a, b) => sortKeyOf(fileNameOf(a)).compareTo(sortKeyOf(fileNameOf(b))),
      );
    return list;
  }

  /// [folder] 里（包括所有子目录）一共几首歌
  int countUnder(String folder) {
    var n = 0;
    for (final MapEntry(:key, :value) in folderTracks.entries) {
      if (isInsideRoot(key, folder)) n += value.length;
    }
    return n;
  }
}

int _byDiscAndTrack(LibraryTrack a, LibraryTrack b) {
  final d = (a.row.discNo ?? 1).compareTo(b.row.discNo ?? 1);
  if (d != 0) return d;
  final t = (a.row.trackNo ?? 1 << 20).compareTo(b.row.trackNo ?? 1 << 20);
  if (t != 0) return t;
  return a.titleKey.compareTo(b.titleKey);
}

Comparator<T> _unknownLast<T>(
  String? Function(T) name,
  String Function(T) key,
) => (a, b) {
  final na = name(a) == null, nb = name(b) == null;
  if (na != nb) return na ? 1 : -1;
  return key(a).compareTo(key(b));
};
