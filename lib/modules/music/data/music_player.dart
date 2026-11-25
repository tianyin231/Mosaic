import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/playback_store.dart';
import 'package:mosaic/modules/music/domain/play_queue.dart';

/// 播放器存在设置里的键（自动带 `music.` 前缀）
abstract final class PlayerSettingKeys {
  static const shuffle = 'shuffle';
  static const repeat = 'repeat';
  static const volume = 'volume';

  /// 播放队列里有没有歌（外壳据此决定启动时要不要提前准备迷你播放条，不用初始化模块就能读）
  static const hasQueue = 'hasQueue';

  /// 已经申请过通知权限了（安卓 13 以上，第一次放歌时申请一次）
  static const notificationAsked = 'notificationAsked';
}

/// 播放器的状态（界面显示用）。播放进度变得很快，单独放在 [MusicPlayer.position] 里。
@immutable
class PlayerState {
  const PlayerState({
    this.track,
    this.playing = false,
    this.duration = Duration.zero,
    this.shuffle = false,
    this.repeat = LoopMode.off,
    this.volume = 1,
    this.hasNext = false,
    this.queueVersion = 0,
  });

  /// 正在放（或暂停在）哪首；null 表示队列是空的
  final TrackRow? track;
  final bool playing;

  /// 这首的总时长（播放器还没打开文件时用标签里的时长）
  final Duration duration;
  final bool shuffle;
  final LoopMode repeat;
  final double volume;
  final bool hasNext;

  /// 队列内容变一次加一（队列面板据此刷新）
  final int queueVersion;
}

/// 放不了的原因（界面上弹轻提示）
enum PlaybackProblemKind {
  /// 播放器内核加载失败（比如缺少 libmpv）
  engine,

  /// 这个文件打不开（被删了、格式不支持、文件坏了），已经跳过
  file,
}

@immutable
class PlaybackProblem {
  const PlaybackProblem(this.kind, [this.track]);

  final PlaybackProblemKind kind;
  final TrackRow? track;
}

/// 音乐播放器（P2-6）：播放队列 + 播放引擎，记住上次放到哪。
///
/// - 播放引擎（libmpv）等第一次真正要出声时才创建，打开音乐页不会加载它
/// - 打开 App 后恢复上次的队列和位置，但不自动开始放（docs/modules/music.md 第 2 节）
/// - 每 5 秒、切歌、暂停、关闭时把状态存进 `playback.json`
class MusicPlayer {
  MusicPlayer({
    required this._createEngine,
    required this.db,
    required this.settings,
    required this.store,
    required this.log,
    this.beforePlay,
    Random? random,
  }) : queue = PlayQueue<TrackRow>(random: random) {
    queue.repeat =
        LoopMode.values
            .where(
              (m) => m.name == settings.getString(PlayerSettingKeys.repeat),
            )
            .firstOrNull ??
        LoopMode.off;
    queue.setShuffle(settings.getBool(PlayerSettingKeys.shuffle) ?? false);
    state = ValueNotifier(
      PlayerState(
        shuffle: queue.shuffle,
        repeat: queue.repeat,
        volume: settings.getDouble(PlayerSettingKeys.volume) ?? 1,
      ),
    );
  }

  final MediaPlayerFactory _createEngine;
  final LibraryDatabase db;
  final ScopedSettings settings;
  final PlaybackStore store;
  final Logger log;

  /// 每次要开始出声之前调用（申请音频焦点，ADR-0011）。返回 false 时不出声（比如正在打电话）
  final Future<bool> Function()? beforePlay;

  /// 播放队列。**只读**：要改队列请调用本类的方法（它们会通知界面、保存状态）
  final PlayQueue<TrackRow> queue;

  late final ValueNotifier<PlayerState> state;

  /// 播放进度（播放时每秒好几次）
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  final _problems = StreamController<PlaybackProblem>.broadcast();

  /// 放不了的时候发出（界面弹提示）
  Stream<PlaybackProblem> get problems => _problems.stream;

  MediaPlayer? _engine;
  final List<StreamSubscription<Object?>> _subs = [];

  /// 引擎里现在打开的是队列里的哪一项（[QueueEntry.id]）；null 表示还没打开
  int? _loaded;

  /// 还没打开文件时，播放要从哪里开始（恢复上次的进度）
  Duration _resumeAt = Duration.zero;
  bool _playing = false;
  Duration? _engineDuration;
  int _queueVersion = 0;

  /// 连续放不了几首了（整个队列都放不了时停下来，不无限跳）
  int _failures = 0;

  /// 每次开始打开一个新文件加一；打开过程中又切了歌，旧的就作废
  int _loadToken = 0;
  Timer? _saveTimer;
  bool _disposed = false;

  // ───────────────────────── 恢复和保存 ─────────────────────────

  Future<void>? _restoring;

  /// 恢复上次的队列和位置（不开始放）。用户已经开始放别的了就不恢复。
  /// 可以调用多次，只恢复一次（命令、首页小组件要先等它恢复好再操作）
  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    final saved = await store.load();
    if (saved == null || saved.paths.isEmpty) return;
    final Map<String, TrackRow> rows;
    try {
      rows = await db.tracksByPaths(saved.paths);
    } on Object catch (e, s) {
      log.warning('恢复播放队列时读曲库失败', e, s);
      return;
    }
    if (_disposed || !queue.isEmpty) return;

    // 已经不在曲库里的歌去掉，下标重新对上
    final keep = <int, int>{};
    final items = <TrackRow>[];
    for (var i = 0; i < saved.paths.length; i++) {
      final row = rows[saved.paths[i]];
      if (row == null) continue;
      keep[i] = items.length;
      items.add(row);
    }
    if (items.isEmpty) return;
    final valid = saved.order.length == saved.paths.length;
    final order = [
      for (final i
          in valid ? saved.order : List.generate(saved.paths.length, (i) => i))
        if (keep.containsKey(i)) keep[i]!,
    ];
    // 上次放的那首还在：从那首、那个位置继续；不在了：从它后面那首的开头
    final oldIndex = saved.index.clamp(0, saved.order.length);
    final currentKept =
        valid &&
        oldIndex < saved.order.length &&
        keep.containsKey(saved.order[oldIndex]);
    final index = valid
        ? saved.order.take(oldIndex).where(keep.containsKey).length
        : 0;
    queue.restore(items, order: order, index: index, shuffle: queue.shuffle);
    _resumeAt = currentKept
        ? Duration(milliseconds: saved.positionMs)
        : Duration.zero;
    position.value = _resumeAt;
    _emit(queueChanged: true);
  }

  Future<void> _save() {
    final current = queue.current;
    if ((settings.getBool(PlayerSettingKeys.hasQueue) ?? false) !=
        (current != null)) {
      unawaited(settings.setBool(PlayerSettingKeys.hasQueue, current != null));
    }
    if (current == null) return store.save(null);
    return store.save(
      SavedPlayback(
        paths: [for (final e in queue.original) e.item.path],
        order: queue.order,
        index: queue.index,
        positionMs: position.value.inMilliseconds,
      ),
    );
  }

  // ───────────────────────── 播放控制 ─────────────────────────

  /// 用 [tracks] 换掉整个队列，从第 [start] 首开始放。
  /// [shuffle] 为 true 是「随机播放」（同时打开随机），false 是「播放全部」（同时关掉随机），
  /// null 是点了列表里的一首（随机开关不变）
  Future<void> playList(List<TrackRow> tracks, {int? start, bool? shuffle}) {
    if (tracks.isEmpty) return Future.value();
    _failures = 0;
    queue.replace(tracks, start: start, shuffle: shuffle);
    if (shuffle != null) unawaited(_saveShuffle());
    return _switchTo(play: true, queueChanged: true);
  }

  /// 播放 / 暂停
  Future<void> togglePlay() => _playing ? pause() : play();

  Future<void> play() async {
    final current = queue.current;
    if (current == null) return;
    if (_loaded == current.id && _engine != null) {
      if (!await _mayPlay()) return;
      await _engine!.play();
    } else {
      await _load(current, play: true);
    }
  }

  Future<void> pause() async {
    await _engine?.pause();
    unawaited(_save());
  }

  /// 下一首（单曲循环时也换歌）
  Future<void> next() async {
    if (queue.skipNext() == null) return;
    await _switchTo();
  }

  /// 上一首：这首已经放了 3 秒以上时回到开头，否则换到上一首
  Future<void> previous() async {
    if (position.value > const Duration(seconds: 3) ||
        queue.skipPrevious() == null) {
      return seek(Duration.zero);
    }
    await _switchTo();
  }

  Future<void> seek(Duration to) async {
    final current = queue.current;
    if (current == null) return;
    final max = state.value.duration;
    final target = to < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && to > max ? max : to);
    position.value = target;
    if (_loaded == current.id && _engine != null) {
      await _engine!.seek(target);
    } else {
      _resumeAt = target;
    }
  }

  /// 调音量（0–1）。拖动时不停调用；[save] 为 true 时记下来（松手时）
  Future<void> setVolume(double value, {bool save = true}) async {
    final v = value.clamp(0.0, 1.0);
    _emit(volume: v);
    await _engine?.setVolume(_effectiveVolume);
    if (save) await settings.setDouble(PlayerSettingKeys.volume, v);
  }

  Future<void> setShuffle(bool value) async {
    queue.setShuffle(value);
    _emit(queueChanged: true);
    await _saveShuffle();
    await _save();
  }

  /// 循环方式按 关 → 列表 → 单曲 切换
  Future<void> cycleRepeat() async {
    queue.repeat = queue.repeat.next;
    _emit();
    await settings.setString(PlayerSettingKeys.repeat, queue.repeat.name);
  }

  Future<void> _saveShuffle() =>
      settings.setBool(PlayerSettingKeys.shuffle, queue.shuffle);

  // ───────────────────────── 队列操作 ─────────────────────────

  /// 放队列里的第 [sequenceIndex] 项（队列面板里点了一首）
  Future<void> jumpTo(int sequenceIndex) async {
    if (queue.jumpTo(sequenceIndex) == null) return;
    _failures = 0;
    await _switchTo(play: true);
  }

  /// 马上放这首（命令面板里搜到一首歌点了）：插到正在放的后面并切过去，原来的队列不动。
  /// 队列是空的时直接放
  Future<void> playNow(TrackRow track) async {
    if (queue.isEmpty) return playList([track]);
    _failures = 0;
    queue.playNext([track]);
    queue.skipNext();
    await _switchTo(play: true, queueChanged: true);
  }

  /// 下一首播放。队列是空的时直接开始放
  Future<void> playNext(List<TrackRow> tracks) =>
      _addToQueue(() => queue.playNext(tracks));

  /// 加到队列末尾。队列是空的时直接开始放
  Future<void> addToQueue(List<TrackRow> tracks) =>
      _addToQueue(() => queue.append(tracks));

  Future<void> _addToQueue(void Function() add) async {
    final wasEmpty = queue.isEmpty;
    add();
    if (wasEmpty && !queue.isEmpty) {
      await _switchTo(play: true, queueChanged: true);
    } else {
      _emit(queueChanged: true);
      await _save();
    }
  }

  /// 从队列里移除一项；移除的是正在放的那首时接着放下一首
  Future<void> remove(QueueEntry<TrackRow> entry) async {
    if (!queue.remove(entry)) {
      _emit(queueChanged: true);
      return _save();
    }
    if (queue.isEmpty) return _stopAll();
    await _switchTo(queueChanged: true);
  }

  /// 拖动排序（[to] 是已经拿走 [from] 之后的位置）
  Future<void> move(int from, int to) {
    queue.move(from, to);
    _emit(queueChanged: true);
    return _save();
  }

  /// 清空「接下来」
  Future<void> clearUpcoming() {
    queue.clearUpcoming();
    _emit(queueChanged: true);
    return _save();
  }

  Future<void> _stopAll() async {
    _loadToken++;
    queue.clear();
    _loaded = null;
    _resumeAt = Duration.zero;
    position.value = Duration.zero;
    await _engine?.stop();
    _emit(queueChanged: true);
    await _save();
  }

  // ───────────────────────── 引擎 ─────────────────────────

  /// 队列的当前项变了：[play] 为 true（或者原来就在放）就打开并播放；
  /// 否则只记下来，等用户按播放时再打开（不加载引擎）
  Future<void> _switchTo({bool? play, bool queueChanged = false}) async {
    final current = queue.current;
    if (current == null) return;
    if (play ?? _playing) {
      _emit(queueChanged: queueChanged, newTrack: true);
      await _load(current, play: true);
    } else {
      _loadToken++;
      _loaded = null;
      _resumeAt = Duration.zero;
      position.value = Duration.zero;
      await _engine?.stop();
      _emit(queueChanged: queueChanged, newTrack: true);
      await _save();
    }
  }

  Future<void> _load(QueueEntry<TrackRow> entry, {required bool play}) async {
    final token = ++_loadToken;
    final engine = _ensureEngine();
    if (engine == null) return;
    final start = _resumeAt;
    _resumeAt = Duration.zero;
    _loaded = entry.id;
    _engineDuration = null;
    position.value = start;
    _emit(newTrack: true);

    final path = entry.item.path;
    if (!await File(path).exists()) {
      if (token == _loadToken) await _skipBroken(entry, '文件不存在');
      return;
    }
    if (token != _loadToken) return;
    final sound = play && await _mayPlay();
    if (token != _loadToken) return;
    try {
      await engine.open(
        path,
        play: sound,
        start: start > Duration.zero ? start : null,
      );
    } on Object catch (e, s) {
      log.warning('打开文件失败：$path', e, s);
      if (token == _loadToken) await _skipBroken(entry, '$e');
      return;
    }
    if (token == _loadToken) await _save();
  }

  Future<bool> _mayPlay() async => await beforePlay?.call() ?? true;

  /// 这次打开 App 以后有没有真正放过（播放引擎创建了没有）。
  /// 没放过时不去打扰系统的媒体控制（安卓上不弹通知）
  bool get engineStarted => _engine != null;

  bool _ducked = false;

  /// 临时压低音量（导航播报这类短声音时，ADR-0011），不改设置里的音量
  Future<void> setDucked(bool value) async {
    if (_ducked == value) return;
    _ducked = value;
    await _engine?.setVolume(_effectiveVolume);
  }

  /// 压低时是原来的三成
  double get _effectiveVolume => state.value.volume * (_ducked ? 0.3 : 1);

  MediaPlayer? _ensureEngine() {
    final existing = _engine;
    if (existing != null) return existing;
    final MediaPlayer engine;
    try {
      engine = _createEngine();
    } on Object catch (e, s) {
      log.severe('播放器内核加载失败', e, s);
      _problems.add(const PlaybackProblem(PlaybackProblemKind.engine));
      return null;
    }
    _engine = engine;
    unawaited(engine.setVolume(_effectiveVolume));
    _subs.addAll([
      engine.playing.listen(_onPlaying),
      engine.position.listen((p) {
        if (_loaded == null) return;
        position.value = p;
        if (p > const Duration(seconds: 1)) _failures = 0;
      }),
      engine.duration.listen((d) {
        if (_loaded == null || d <= Duration.zero) return;
        _engineDuration = d;
        _emit();
      }),
      engine.completed.listen((_) => unawaited(_onCompleted())),
      engine.errors.listen((e) => unawaited(_onError(e))),
    ]);
    return engine;
  }

  void _onPlaying(bool playing) {
    if (_playing == playing) return;
    _playing = playing;
    _emit();
    _saveTimer?.cancel();
    if (playing) {
      _saveTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => unawaited(_save()),
      );
    } else {
      unawaited(_save());
    }
  }

  /// 一首放完了：接下一首；放完整个队列（不循环）时停在最后一首的开头
  Future<void> _onCompleted() async {
    if (_loaded == null) return;
    final next = queue.advance();
    if (next != null) {
      await _load(next, play: true);
      return;
    }
    await _switchTo(play: false);
  }

  Future<void> _onError(String message) async {
    final current = queue.current;
    // media_kit 的有些错误不影响播放（比如某个字幕轨道），只处理正在打开的文件出的错
    if (current == null || _loaded != current.id || _playing) {
      log.info('播放器报告：$message');
      return;
    }
    log.warning('播放出错：${current.item.path}：$message');
    await _skipBroken(current, message);
  }

  /// 放不了这首：提示一下，跳到下一首（整个队列都放不了就停下）
  Future<void> _skipBroken(QueueEntry<TrackRow> entry, String why) async {
    log.warning('跳过放不了的歌：${entry.item.path}（$why）');
    _problems.add(PlaybackProblem(PlaybackProblemKind.file, entry.item));
    _failures++;
    final next = _failures < queue.sequence.length ? queue.skipNext() : null;
    if (next == null) {
      _failures = 0;
      await _switchTo(play: false);
      return;
    }
    await _load(next, play: true);
  }

  void _emit({
    bool queueChanged = false,
    bool newTrack = false,
    double? volume,
  }) {
    if (_disposed) return;
    if (queueChanged) _queueVersion++;
    if (newTrack) _engineDuration = null;
    final track = queue.current?.item;
    state.value = PlayerState(
      track: track,
      playing: _playing,
      duration:
          _engineDuration ?? Duration(milliseconds: track?.durationMs ?? 0),
      shuffle: queue.shuffle,
      repeat: queue.repeat,
      volume: volume ?? state.value.volume,
      hasNext: queue.hasNext,
      queueVersion: _queueVersion,
    );
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _saveTimer?.cancel();
    await _save();
    _disposed = true;
    _loadToken++;
    for (final s in _subs) {
      await s.cancel();
    }
    await _engine?.dispose();
    await _problems.close();
    state.dispose();
    position.dispose();
  }
}
