import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/modules/music/data/library_index.dart';
import 'package:mosaic/modules/music/data/playlist_store.dart';
import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';

/// 「我喜欢」在地址里的 id（`/music/playlists/favorites`）。歌单的 id 是 UUID，不会和它重名
const favoritesPlaylistId = 'favorites';

/// 收藏和歌单的读写（P2-12）。和曲库用同一个数据库
final playlistStoreProvider = Provider<PlaylistStore>(
  (ref) => PlaylistStore(ref.watch(musicLibraryProvider).db),
);

/// 收藏的歌（track_key），最近收藏的在前
final favoritesProvider = StreamProvider<List<String>>(
  (ref) => ref.watch(playlistStoreProvider).watchFavorites(),
  retry: (_, _) => null,
);

/// 收藏的歌（查「这首收藏了没有」用）。还没读出来时是空的
final favoriteKeysProvider = Provider<Set<String>>(
  (ref) => {...?ref.watch(favoritesProvider).value},
);

/// 全部歌单（按创建的先后）
final playlistsProvider = StreamProvider<List<PlaylistInfo>>(
  (ref) => ref.watch(playlistStoreProvider).watchPlaylists(),
  retry: (_, _) => null,
);

/// 歌单里的一首：[track] 为 null 表示曲库里找不到（显示成「找不到文件」）
@immutable
class PlaylistTrack {
  const PlaylistTrack({required this.trackKey, this.entryId, this.track});

  final String trackKey;

  /// 在歌单里这一条的 id（移出、挪位置用）；「我喜欢」里没有
  final String? entryId;
  final LibraryTrack? track;
}

/// 对上了曲库的歌单（歌单页、歌单网格用）。
@immutable
class ResolvedPlaylist {
  const ResolvedPlaylist({
    required this.id,
    required this.name,
    required this.items,
  });

  final String id;

  /// 「我喜欢」是 null（显示时用文案）
  final String? name;
  final List<PlaylistTrack> items;

  bool get isFavorites => id == favoritesPlaylistId;

  /// 曲库里找得到的歌（点了播放的队列就是它们）
  List<LibraryTrack> get playable => [
    for (final i in items)
      if (i.track != null) i.track!,
  ];

  int get durationMs =>
      items.fold(0, (s, i) => s + (i.track?.row.durationMs ?? 0));

  /// 用第一首有封面的歌的封面
  String? get coverFile {
    for (final i in items) {
      final c = i.track?.row.coverFile;
      if (c != null) return c;
    }
    return null;
  }
}

LibraryIndex _index(Ref ref) =>
    ref.watch(libraryIndexProvider).value ?? LibraryIndex.empty;

PlaylistTrack _resolve(LibraryIndex index, String key, [String? entryId]) =>
    PlaylistTrack(trackKey: key, entryId: entryId, track: index.byKey(key));

/// 「我喜欢」
final favoritesPlaylistProvider = Provider<ResolvedPlaylist>((ref) {
  final index = _index(ref);
  return ResolvedPlaylist(
    id: favoritesPlaylistId,
    name: null,
    items: [
      for (final key in ref.watch(favoritesProvider).value ?? const <String>[])
        _resolve(index, key),
    ],
  );
});

/// 自己建的歌单
final userPlaylistsProvider = Provider<List<ResolvedPlaylist>>((ref) {
  final index = _index(ref);
  return [
    for (final p
        in ref.watch(playlistsProvider).value ?? const <PlaylistInfo>[])
      ResolvedPlaylist(
        id: p.id,
        name: p.name,
        items: [for (final e in p.items) _resolve(index, e.trackKey, e.id)],
      ),
  ];
});

/// 一个歌单（[id] 是 [favoritesPlaylistId] 时是「我喜欢」）。找不到时是 null
final playlistDetailProvider = Provider.family<ResolvedPlaylist?, String>((
  ref,
  id,
) {
  if (id == favoritesPlaylistId) return ref.watch(favoritesPlaylistProvider);
  return ref.watch(userPlaylistsProvider).where((p) => p.id == id).firstOrNull;
});

/// 歌单还在读（第一次打开时），这时不要说「找不到」
final playlistsLoadingProvider = Provider<bool>(
  (ref) =>
      !ref.watch(playlistsProvider).hasValue ||
      !ref.watch(favoritesProvider).hasValue ||
      !ref.watch(libraryIndexProvider).hasValue,
);

/// 歌单视图里显示的自己建的歌单（按顶部搜索框过滤，名字可以用拼音搜）
final visiblePlaylistsProvider = Provider<List<ResolvedPlaylist>>((ref) {
  final q = ref.watch(musicQueryProvider).trim().toLowerCase();
  final all = ref.watch(userPlaylistsProvider);
  if (q.isEmpty) return all;
  return [
    for (final p in all)
      if (PinyinText.of(p.name ?? '').matches(q)) p,
  ];
});
