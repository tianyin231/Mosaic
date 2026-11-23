import 'dart:math';

/// 循环方式：关 → 列表循环 → 单曲循环（播放按钮旁边的循环键按这个顺序切换）。
enum RepeatMode {
  off,
  all,
  one;

  RepeatMode get next => values[(index + 1) % values.length];
}

/// 队列里的一项。同一首歌可以在队列里出现好几次，所以用 [id] 区分「哪一次」。
class QueueEntry<T> {
  QueueEntry._(this.id, this.item);

  final int id;
  final T item;

  @override
  String toString() => 'QueueEntry($id, $item)';
}

/// 播放队列（纯逻辑，不碰播放器，docs/modules/music.md 第 9 节）。
///
/// 记着两份顺序：
/// - [original]：放进来的顺序（关掉随机时回到这个顺序）
/// - [sequence]：真正的播放顺序。不随机时和 [original] 一样；随机时是打乱的
///
/// [current] 是 [sequence] 里正在放的那一项。
class PlayQueue<T> {
  PlayQueue({Random? random}) : _random = random ?? Random();

  final Random _random;
  var _original = <QueueEntry<T>>[];
  var _sequence = <QueueEntry<T>>[];
  int _index = -1;
  int _nextId = 0;
  bool _shuffle = false;

  /// 循环方式
  RepeatMode repeat = RepeatMode.off;

  bool get shuffle => _shuffle;
  List<QueueEntry<T>> get original => List.unmodifiable(_original);
  List<QueueEntry<T>> get sequence => List.unmodifiable(_sequence);

  /// 正在放的是 [sequence] 里的第几项；队列空时是 -1
  int get index => _index;
  bool get isEmpty => _sequence.isEmpty;
  QueueEntry<T>? get current =>
      _index >= 0 && _index < _sequence.length ? _sequence[_index] : null;

  /// 接下来要放的（不含正在放的）
  List<QueueEntry<T>> get upcoming =>
      _index < 0 ? const [] : List.unmodifiable(_sequence.sublist(_index + 1));

  QueueEntry<T> _entry(T item) => QueueEntry._(_nextId++, item);

  /// 换成一份新的队列，从第 [start] 首开始。
  ///
  /// [shuffle] 给了就同时设置随机开关（「随机播放」按钮）；随机时第 [start] 首排第一，
  /// 其余打乱；[start] 为 null 时随便挑一首开始。
  void replace(List<T> items, {int? start, bool? shuffle}) {
    _original = [for (final i in items) _entry(i)];
    _shuffle = shuffle ?? _shuffle;
    if (_original.isEmpty) {
      _sequence = [];
      _index = -1;
      return;
    }
    final first = start ?? (_shuffle ? _random.nextInt(_original.length) : 0);
    final head = _original[first.clamp(0, _original.length - 1)];
    if (_shuffle) {
      _sequence = [head, ..._shuffled(_original.where((e) => e != head))];
      _index = 0;
    } else {
      _sequence = List.of(_original);
      _index = _sequence.indexOf(head);
    }
  }

  /// 恢复上次保存的队列（[order] 是播放顺序，存的是 [items] 里的下标）。
  /// 数据对不上时（文件被改坏了）按原顺序恢复。
  void restore(
    List<T> items, {
    required List<int> order,
    required int index,
    required bool shuffle,
  }) {
    _original = [for (final i in items) _entry(i)];
    _shuffle = shuffle;
    final valid =
        order.length == items.length &&
        order.toSet().length == order.length &&
        order.every((i) => i >= 0 && i < items.length);
    _sequence = valid
        ? [for (final i in order) _original[i]]
        : List.of(_original);
    _index = _sequence.isEmpty ? -1 : index.clamp(0, _sequence.length - 1);
  }

  /// [sequence] 里每一项在 [original] 里的下标（保存用）
  List<int> get order {
    final pos = {for (var i = 0; i < _original.length; i++) _original[i]: i};
    return [for (final e in _sequence) pos[e]!];
  }

  /// 打开或关掉随机。正在放的歌不变：打开时其余的歌打乱排在它后面；关掉时回到原来的顺序
  void setShuffle(bool value) {
    if (value == _shuffle) return;
    _shuffle = value;
    final now = current;
    if (now == null) return;
    if (value) {
      _sequence = [now, ..._shuffled(_original.where((e) => e != now))];
      _index = 0;
    } else {
      _sequence = List.of(_original);
      _index = _sequence.indexOf(now);
    }
  }

  /// 这首放完了，自动接下一首。返回接下来放哪一项；null 表示放完了（不循环时）
  QueueEntry<T>? advance() {
    if (isEmpty) return null;
    if (repeat == RepeatMode.one) return current;
    return _forward();
  }

  /// 用户点了「下一首」：单曲循环时也换到下一首。到头了、不循环时返回 null（不动）
  QueueEntry<T>? skipNext() => isEmpty ? null : _forward();

  QueueEntry<T>? _forward() {
    if (_index + 1 < _sequence.length) {
      _index++;
      return current;
    }
    if (repeat == RepeatMode.off) return null;
    // 列表循环：回到开头；随机时重新打乱一遍（尽量不让刚放完的那首又排第一）
    if (_shuffle && _sequence.length > 1) {
      final last = _sequence.last;
      final rest = _shuffled(_original.where((e) => e != last));
      final at = 1 + _random.nextInt(rest.length);
      _sequence = [...rest]..insert(at, last);
    }
    _index = 0;
    return current;
  }

  /// 用户点了「上一首」。到了开头、不循环时返回 null（调用方从头放这一首）
  QueueEntry<T>? skipPrevious() {
    if (isEmpty) return null;
    if (_index > 0) {
      _index--;
      return current;
    }
    if (repeat == RepeatMode.off) return null;
    _index = _sequence.length - 1;
    return current;
  }

  bool get hasNext =>
      !isEmpty && (_index + 1 < _sequence.length || repeat != RepeatMode.off);

  bool get hasPrevious => !isEmpty && (_index > 0 || repeat != RepeatMode.off);

  /// 跳到 [sequence] 里的某一项（在队列面板里点了一首）
  QueueEntry<T>? jumpTo(int sequenceIndex) {
    if (sequenceIndex < 0 || sequenceIndex >= _sequence.length) return null;
    _index = sequenceIndex;
    return current;
  }

  /// 「下一首播放」：插在正在放的后面。队列是空的时它就成了唯一的一首（[current]）
  void playNext(List<T> items) {
    final added = [for (final i in items) _entry(i)];
    if (added.isEmpty) return;
    final now = current;
    if (now == null) {
      _original = added;
      _sequence = List.of(added);
      _index = 0;
      return;
    }
    _sequence.insertAll(_index + 1, added);
    _original.insertAll(_original.indexOf(now) + 1, added);
  }

  /// 「加到队列末尾」
  void append(List<T> items) {
    final added = [for (final i in items) _entry(i)];
    if (added.isEmpty) return;
    _original.addAll(added);
    _sequence.addAll(added);
    if (_index < 0) _index = 0;
  }

  /// 从队列里移除一项。移除的是正在放的那一首时返回 true（调用方去放新的 [current]，
  /// 也就是原来排在它后面的那首；它是最后一首时 [current] 变成前一首）
  bool remove(QueueEntry<T> entry) {
    final at = _sequence.indexOf(entry);
    if (at < 0) return false;
    _sequence.removeAt(at);
    _original.remove(entry);
    if (_sequence.isEmpty) {
      _index = -1;
      return true;
    }
    if (at < _index) {
      _index--;
      return false;
    }
    if (at > _index) return false;
    if (_index >= _sequence.length) _index = _sequence.length - 1;
    return true;
  }

  /// 拖动排序：把 [sequence] 里第 [from] 项移到第 [to] 项（[to] 是已经拿走 [from] 之后的位置）。
  /// 不随机时原顺序也跟着变，这样关掉随机后还是用户排的顺序
  void move(int from, int to) {
    if (from == to) return;
    final now = current;
    final e = _sequence.removeAt(from);
    _sequence.insert(to, e);
    _index = now == null ? -1 : _sequence.indexOf(now);
    if (!_shuffle) _original = List.of(_sequence);
  }

  /// 清空「接下来」，只留下正在放的
  void clearUpcoming() {
    final now = current;
    if (now == null) return;
    _sequence = [now];
    _original = [now];
    _index = 0;
  }

  /// 全部清空
  void clear() {
    _original = [];
    _sequence = [];
    _index = -1;
  }

  List<QueueEntry<T>> _shuffled(Iterable<QueueEntry<T>> items) =>
      List.of(items)..shuffle(_random);
}
