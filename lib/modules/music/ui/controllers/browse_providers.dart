import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';

/// 曲库的五种视图（歌单 P2-12 加）。[path] 是地址里的那一段：`/music/<path>`
enum MusicView {
  songs('songs'),
  albums('albums'),
  artists('artists'),
  folders('folders'),
  playlists('playlists');

  const MusicView(this.path);

  final String path;
  String get location => '/music/$path';
}

enum SongSort { title, artist, album, added, duration }

enum AlbumSort { title, artist, year }

/// 排序设置（存在设置里，下次打开还是这样）。
@immutable
class BrowseSort {
  const BrowseSort({
    this.songs = SongSort.title,
    this.songsDesc = false,
    this.albums = AlbumSort.title,
    this.albumsDesc = false,
  });

  final SongSort songs;
  final bool songsDesc;
  final AlbumSort albums;
  final bool albumsDesc;
}

class BrowseSortController extends Notifier<BrowseSort> {
  static const _songs = 'songSort';
  static const _songsDesc = 'songSortDesc';
  static const _albums = 'albumSort';
  static const _albumsDesc = 'albumSortDesc';

  @override
  BrowseSort build() {
    final s = ref.watch(moduleContextProvider(musicModuleId)).settings;
    T pick<T extends Enum>(List<T> values, String? name, T fallback) =>
        values.where((v) => v.name == name).firstOrNull ?? fallback;
    return BrowseSort(
      songs: pick(SongSort.values, s.getString(_songs), SongSort.title),
      songsDesc: s.getBool(_songsDesc) ?? false,
      albums: pick(AlbumSort.values, s.getString(_albums), AlbumSort.title),
      albumsDesc: s.getBool(_albumsDesc) ?? false,
    );
  }

  /// 选了同一种：倒过来；选了另一种：按它正序
  Future<void> sortSongs(SongSort by) async {
    final desc = state.songs == by && !state.songsDesc;
    state = BrowseSort(
      songs: by,
      songsDesc: desc,
      albums: state.albums,
      albumsDesc: state.albumsDesc,
    );
    final s = ref.read(moduleContextProvider(musicModuleId)).settings;
    await s.setString(_songs, by.name);
    await s.setBool(_songsDesc, desc);
  }

  Future<void> sortAlbums(AlbumSort by) async {
    final desc = state.albums == by && !state.albumsDesc;
    state = BrowseSort(
      songs: state.songs,
      songsDesc: state.songsDesc,
      albums: by,
      albumsDesc: desc,
    );
    final s = ref.read(moduleContextProvider(musicModuleId)).settings;
    await s.setString(_albums, by.name);
    await s.setBool(_albumsDesc, desc);
  }
}

final browseSortProvider = NotifierProvider<BrowseSortController, BrowseSort>(
  BrowseSortController.new,
);

/// 曲库页顶部搜索框里的字（不保存）
class MusicQueryController extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final musicQueryProvider = NotifierProvider<MusicQueryController, String>(
  MusicQueryController.new,
);

/// 数据库里的全部歌曲；扫描时数据库变得很频繁，合并成最多每 [_quiet] 一次
final libraryRowsProvider = StreamProvider<List<TrackRow>>(
  (ref) =>
      throttleLatest(ref.watch(musicLibraryProvider).db.watchAll(), _quiet),
);

const _quiet = Duration(milliseconds: 500);

/// 分好组的曲库（在后台算）。重新计算时界面先用上一次的结果
final libraryIndexProvider = FutureProvider<LibraryIndex>((ref) async {
  final rows = await ref.watch(libraryRowsProvider.future);
  return LibraryIndex.buildInBackground(rows);
}, retry: (_, _) => null);

LibraryIndex _index(Ref ref) =>
    ref.watch(libraryIndexProvider).value ?? LibraryIndex.empty;

String _query(Ref ref) => ref.watch(musicQueryProvider).trim().toLowerCase();

/// 歌曲视图：搜索和排序之后
final visibleSongsProvider = Provider<List<LibraryTrack>>((ref) {
  final q = _query(ref);
  final sort = ref.watch(browseSortProvider);
  final list = [
    for (final t in _index(ref).tracks)
      if (q.isEmpty || t.search.matches(q)) t,
  ];
  int cmp(LibraryTrack a, LibraryTrack b) {
    final c = switch (sort.songs) {
      SongSort.title => a.titleKey.compareTo(b.titleKey),
      SongSort.artist => a.artistKey.compareTo(b.artistKey),
      SongSort.album => a.albumKey.compareTo(b.albumKey),
      // 加入时间默认新的在前
      SongSort.added => b.row.addedMs.compareTo(a.row.addedMs),
      SongSort.duration => a.row.durationMs.compareTo(b.row.durationMs),
    };
    return c != 0 ? c : a.titleKey.compareTo(b.titleKey);
  }

  list.sort(sort.songsDesc ? (a, b) => cmp(b, a) : cmp);
  return list;
});

final visibleAlbumsProvider = Provider<List<AlbumGroup>>((ref) {
  final q = _query(ref);
  final sort = ref.watch(browseSortProvider);
  final list = [
    for (final a in _index(ref).albums)
      if (q.isEmpty || a.search.matches(q)) a,
  ];
  int cmp(AlbumGroup a, AlbumGroup b) {
    final c = switch (sort.albums) {
      AlbumSort.title => a.titleKey.compareTo(b.titleKey),
      AlbumSort.artist => a.artistKey.compareTo(b.artistKey),
      // 年份默认新的在前
      AlbumSort.year => (b.year ?? 0).compareTo(a.year ?? 0),
    };
    return c != 0 ? c : a.titleKey.compareTo(b.titleKey);
  }

  // 名字排序时「未知专辑」放最后（索引里已经排好了，这里只在按名字正序时保持）
  if (sort.albums == AlbumSort.title && !sort.albumsDesc) return list;
  list.sort(sort.albumsDesc ? (a, b) => cmp(b, a) : cmp);
  return list;
});

final visibleArtistsProvider = Provider<List<ArtistGroup>>((ref) {
  final q = _query(ref);
  return [
    for (final a in _index(ref).artists)
      if (q.isEmpty || a.search.matches(q)) a,
  ];
});

/// 先马上发出第一个值，之后 [window] 之内的变化合并成一次，只发最新的。
Stream<T> throttleLatest<T>(Stream<T> source, Duration window) {
  late final StreamController<T> out;
  StreamSubscription<T>? sub;
  Timer? timer;
  T? pending;
  var hasPending = false;
  var done = false;

  void flush() {
    timer = null;
    if (hasPending) {
      hasPending = false;
      out.add(pending as T);
      timer = Timer(window, flush);
    } else if (done) {
      unawaited(out.close());
    }
  }

  out = StreamController<T>(
    onListen: () {
      sub = source.listen(
        (v) {
          if (timer == null) {
            out.add(v);
            timer = Timer(window, flush);
          } else {
            pending = v;
            hasPending = true;
          }
        },
        onError: out.addError,
        onDone: () {
          done = true;
          if (timer == null) unawaited(out.close());
        },
      );
    },
    onCancel: () async {
      timer?.cancel();
      await sub?.cancel();
    },
  );
  return out.stream;
}
