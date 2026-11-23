import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

/// 上次的播放状态：队列里每首歌的路径、播放顺序、放到第几首、第几毫秒（docs/modules/music.md 第 5 节）。
@immutable
class SavedPlayback {
  const SavedPlayback({
    required this.paths,
    required this.order,
    required this.index,
    required this.positionMs,
  });

  /// 放进队列的顺序（关掉随机时的顺序）
  final List<String> paths;

  /// 真正的播放顺序：[paths] 里的下标
  final List<int> order;

  /// 正在放 [order] 里的第几项
  final int index;
  final int positionMs;

  Map<String, Object> toJson() => {
    'version': 1,
    'paths': paths,
    'order': order,
    'index': index,
    'positionMs': positionMs,
  };

  /// 格式不对时返回 null
  static SavedPlayback? fromJson(Object? json) {
    if (json is! Map) return null;
    final paths = json['paths'];
    final order = json['order'];
    final index = json['index'];
    final pos = json['positionMs'];
    if (paths is! List || order is! List || index is! int || pos is! int) {
      return null;
    }
    return SavedPlayback(
      paths: paths.whereType<String>().toList(),
      order: order.whereType<int>().toList(),
      index: index,
      positionMs: pos,
    );
  }
}

/// 把播放状态存进 `<模块数据目录>/playback.json`（只属于这台设备，不同步）。
///
/// 写的时候先写临时文件再改名，中途断电也不会留下写了一半的文件。
/// 几次保存挨得很近时按顺序一个一个写。
class PlaybackStore {
  PlaybackStore(this.file, this.log);

  final File file;
  final Logger log;
  Future<void> _writing = Future.value();

  /// 读出上次的状态；没有、或者读不出来时返回 null
  Future<SavedPlayback?> load() async {
    try {
      if (!await file.exists()) return null;
      return SavedPlayback.fromJson(jsonDecode(await file.readAsString()));
    } on Object catch (e, s) {
      log.warning('读取播放状态失败，从空队列开始', e, s);
      return null;
    }
  }

  /// 保存；[state] 为 null 时删掉文件（队列清空了）
  Future<void> save(SavedPlayback? state) {
    return _writing = _writing.then((_) async {
      try {
        if (state == null) {
          if (await file.exists()) await file.delete();
          return;
        }
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
        await tmp.rename(file.path);
      } on Object catch (e, s) {
        log.warning('保存播放状态失败', e, s);
      }
    });
  }
}
