import 'dart:async';

import 'package:drift/drift.dart' show TableUpdateQuery;

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_index.dart';

/// 命令面板里搜到的一条音乐内容（P2-11）。[score] 越小越靠前
sealed class MusicHit {
  const MusicHit(this.score);

  final int score;
}

class SongHit extends MusicHit {
  const SongHit(this.track, super.score);

  final LibraryTrack track;
}

class AlbumHit extends MusicHit {
  const AlbumHit(this.album, super.score);

  final AlbumGroup album;
}

class ArtistHit extends MusicHit {
  const ArtistHit(this.artist, super.score);

  final ArtistGroup artist;
}

/// 在曲库里搜歌名、专辑、艺人（命令面板用）。规则和音乐页的搜索框一样（可以用拼音），
/// 排序：名字以搜索词开头的最前，其次名字里包含的，最后是只在别的字段或拼音里对上的；
/// 分数一样时歌在前、专辑其次、艺人最后。专辑和艺人最多各 [maxGroups] 个，免得把歌挤掉。
List<MusicHit> searchLibrary(
  LibraryIndex index,
  String query, {
  int limit = 5,
  int maxGroups = 2,
}) {
  final q = query.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  if (q.isEmpty) return const [];

  int scoreOf(String? name) {
    final n = (name ?? '').toLowerCase();
    if (n.startsWith(q)) return 0;
    if (n.contains(q)) return 1;
    return 2;
  }

  List<T> best<T extends MusicHit>(Iterable<T> hits, int take) =>
      (hits.toList()..sort((a, b) => a.score - b.score)).take(take).toList();

  final songs = best([
    for (final t in index.tracks)
      if (t.search.matches(q)) SongHit(t, scoreOf(t.row.title)),
  ], limit);
  final albums = best([
    for (final a in index.albums)
      if (a.title != null && a.search.matches(q)) AlbumHit(a, scoreOf(a.title)),
  ], maxGroups);
  final artists = best([
    for (final a in index.artists)
      if (a.name != null && a.search.matches(q)) ArtistHit(a, scoreOf(a.name)),
  ], maxGroups);

  int kind(MusicHit h) => switch (h) {
    SongHit() => 0,
    AlbumHit() => 1,
    ArtistHit() => 2,
  };
  final all = [...songs, ...albums, ...artists];
  // List.sort 不保证稳定：分数、种类都一样时按原来的位置
  final order = {for (var i = 0; i < all.length; i++) all[i]: i};
  all.sort((a, b) {
    final c = a.score - b.score;
    if (c != 0) return c;
    final k = kind(a) - kind(b);
    return k != 0 ? k : order[a]! - order[b]!;
  });
  return all.take(limit).toList();
}

/// 搜索用的曲库索引：第一次搜时从数据库算出来（在后台 isolate 里），曲库变了就作废、下次再算。
class MusicSearch {
  MusicSearch(this._db) {
    _sub = _db
        .tableUpdates(TableUpdateQuery.onTable(_db.tracks))
        .listen((_) => _index = null);
  }

  final LibraryDatabase _db;
  late final StreamSubscription<Object?> _sub;
  Future<LibraryIndex>? _index;

  Future<LibraryIndex> _currentIndex() async {
    final pending = _index ??= _db.allTracks().then(
      LibraryIndex.buildInBackground,
    );
    try {
      return await pending;
    } on Object {
      // 算失败了：下次重新算
      if (identical(_index, pending)) _index = null;
      rethrow;
    }
  }

  Future<List<MusicHit>> search(String query, {int limit = 5}) async =>
      searchLibrary(await _currentIndex(), query, limit: limit);

  Future<void> dispose() => _sub.cancel();
}
