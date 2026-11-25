import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/domain/playlist_order.dart';

/// 一个歌单（已经去掉了删除的歌，按顺序排好）。
@immutable
class PlaylistInfo {
  const PlaylistInfo({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.items,
  });

  final String id;
  final String name;

  /// UTC 毫秒
  final int createdAt;
  final List<PlaylistEntry> items;
}

/// 歌单里的一首歌：只记 [trackKey]，曲库里可能找不到（显示成「找不到文件」）。
@immutable
class PlaylistEntry {
  const PlaylistEntry({
    required this.id,
    required this.trackKey,
    required this.position,
  });

  /// 这一条的 id（不是歌的 id）：移出、挪位置用
  final String id;
  final String trackKey;
  final double position;
}

/// 收藏和歌单的读写（P2-12）。**用户数据**，遵守 ADR-0003：
/// UUID v7 主键、UTC 毫秒时间、删除只做标记（`deleted_at`），读的时候过滤掉。
///
/// 只用 `track_key` 认歌，重新扫描、换文件夹都不会丢。
class PlaylistStore {
  PlaylistStore(this.db, {DateTime Function()? now, String Function()? newId})
    : _now = now ?? DateTime.now,
      _newId = newId ?? const Uuid().v7;

  final LibraryDatabase db;
  final DateTime Function() _now;
  final String Function() _newId;

  int _ms() => _now().toUtc().millisecondsSinceEpoch;

  // ---------- 收藏 ----------

  /// 收藏的歌，最近收藏的在前。同一首歌只出现一次
  Stream<List<String>> watchFavorites() {
    final q = db.select(db.favorites)
      ..where((f) => f.deletedAt.isNull())
      ..orderBy([
        (f) => OrderingTerm.desc(f.createdAt),
        (f) => OrderingTerm.desc(f.id),
      ]);
    return q.watch().map((rows) {
      final seen = <String>{};
      return [
        for (final r in rows)
          if (seen.add(r.trackKey)) r.trackKey,
      ];
    });
  }

  /// 收藏 / 取消收藏。已经是这个状态时什么也不做
  Future<void> setFavorite(String trackKey, {required bool favorite}) {
    return db.transaction(() async {
      final live =
          await (db.select(db.favorites)..where(
                (f) => f.trackKey.equals(trackKey) & f.deletedAt.isNull(),
              ))
              .get();
      final now = _ms();
      if (favorite) {
        if (live.isNotEmpty) return;
        // 再次收藏时新加一条（排到最前面），以前删除的那条留着
        await db
            .into(db.favorites)
            .insert(
              FavoritesCompanion.insert(
                id: _newId(),
                trackKey: trackKey,
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        await (db.update(
              db.favorites,
            )..where((f) => f.trackKey.equals(trackKey) & f.deletedAt.isNull()))
            .write(
              FavoritesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
            );
      }
    });
  }

  // ---------- 歌单 ----------

  /// 全部歌单（按创建的先后），每个带着它的歌（按顺序）
  Stream<List<PlaylistInfo>> watchPlaylists() {
    final p = db.playlists;
    final i = db.playlistItems;
    final q =
        db.select(p).join([
            leftOuterJoin(
              i,
              i.playlistId.equalsExp(p.id) & i.deletedAt.isNull(),
            ),
          ])
          ..where(p.deletedAt.isNull())
          ..orderBy([
            OrderingTerm.asc(p.createdAt),
            OrderingTerm.asc(p.id),
            OrderingTerm.asc(i.position),
            OrderingTerm.asc(i.id),
          ]);
    return q.watch().map((rows) {
      final out = <PlaylistInfo>[];
      String? currentId;
      for (final r in rows) {
        final list = r.readTable(p);
        if (list.id != currentId) {
          currentId = list.id;
          out.add(
            PlaylistInfo(
              id: list.id,
              name: list.name,
              createdAt: list.createdAt,
              items: [],
            ),
          );
        }
        final item = r.readTableOrNull(i);
        if (item != null) {
          out.last.items.add(
            PlaylistEntry(
              id: item.id,
              trackKey: item.trackKey,
              position: item.position,
            ),
          );
        }
      }
      return out;
    });
  }

  /// 新建歌单（可以带上一开始就有的歌），返回它的 id
  Future<String> createPlaylist(
    String name, {
    List<String> trackKeys = const [],
  }) async {
    final id = _newId();
    await db.transaction(() async {
      final now = _ms();
      await db
          .into(db.playlists)
          .insert(
            PlaylistsCompanion.insert(
              id: id,
              name: name,
              createdAt: now,
              updatedAt: now,
            ),
          );
      await _append(id, trackKeys, const {}, null, now);
    });
    return id;
  }

  Future<void> renamePlaylist(String id, String name) async {
    final now = _ms();
    await (db.update(db.playlists)..where((p) => p.id.equals(id))).write(
      PlaylistsCompanion(name: Value(name), updatedAt: Value(now)),
    );
  }

  /// 删除歌单（只是歌单，歌和文件都不动）
  Future<void> deletePlaylist(String id) {
    return db.transaction(() async {
      final now = _ms();
      final gone = Value(now);
      await (db.update(db.playlists)
            ..where((p) => p.id.equals(id) & p.deletedAt.isNull()))
          .write(PlaylistsCompanion(deletedAt: gone, updatedAt: Value(now)));
      await (db.update(
        db.playlistItems,
      )..where((i) => i.playlistId.equals(id) & i.deletedAt.isNull())).write(
        PlaylistItemsCompanion(deletedAt: gone, updatedAt: Value(now)),
      );
    });
  }

  /// 把歌加到歌单末尾。已经在歌单里的跳过，返回真正加进去了几首
  Future<int> addToPlaylist(String id, List<String> trackKeys) {
    return db.transaction(() async {
      final items = await _liveItems(id);
      return _append(
        id,
        trackKeys,
        {for (final it in items) it.trackKey},
        items.isEmpty ? null : items.last.position,
        _ms(),
      );
    });
  }

  Future<int> _append(
    String playlistId,
    List<String> trackKeys,
    Set<String> existing,
    double? last,
    int now,
  ) async {
    final seen = {...existing};
    final rows = <PlaylistItemsCompanion>[];
    var pos = last;
    for (final key in trackKeys) {
      if (!seen.add(key)) continue;
      pos = positionBetween(pos, null)!;
      rows.add(
        PlaylistItemsCompanion.insert(
          id: _newId(),
          playlistId: playlistId,
          trackKey: key,
          position: pos,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    if (rows.isNotEmpty) {
      await db.batch((b) => b.insertAll(db.playlistItems, rows));
    }
    return rows.length;
  }

  /// 从歌单里移出（按这一条的 id，见 [PlaylistEntry.id]）
  Future<void> removeFromPlaylist(List<String> entryIds) async {
    if (entryIds.isEmpty) return;
    final now = _ms();
    await (db.update(
      db.playlistItems,
    )..where((i) => i.id.isIn(entryIds) & i.deletedAt.isNull())).write(
      PlaylistItemsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  /// 把歌单里的一首挪到第 [to] 个位置（「先拿走、再插进去」的下标，和 `onReorderItem` 一样）
  Future<void> move(String playlistId, String entryId, int to) {
    return db.transaction(() async {
      final items = await _liveItems(playlistId);
      final from = items.indexWhere((it) => it.id == entryId);
      if (from < 0) return;
      final now = _ms();
      final target = to.clamp(0, items.length - 1);
      final pos = movedPosition(
        [for (final it in items) it.position],
        from,
        target,
      );
      if (pos != null) {
        await (db.update(
          db.playlistItems,
        )..where((i) => i.id.equals(entryId))).write(
          PlaylistItemsCompanion(position: Value(pos), updatedAt: Value(now)),
        );
        return;
      }
      // 小数位不够用了：按新顺序整个歌单重新编号
      final order = [...items];
      order.insert(target, order.removeAt(from));
      final positions = renumbered(order.length);
      await db.batch((b) {
        for (var k = 0; k < order.length; k++) {
          b.update(
            db.playlistItems,
            PlaylistItemsCompanion(
              position: Value(positions[k]),
              updatedAt: Value(now),
            ),
            where: (i) => i.id.equals(order[k].id),
          );
        }
      });
    });
  }

  /// 歌单里没删除的歌，按顺序
  Future<List<PlaylistItemRow>> _liveItems(String playlistId) {
    final q = db.select(db.playlistItems)
      ..where((i) => i.playlistId.equals(playlistId) & i.deletedAt.isNull())
      ..orderBy([
        (i) => OrderingTerm.asc(i.position),
        (i) => OrderingTerm.asc(i.id),
      ]);
    return q.get();
  }
}
