import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/domain/play_queue.dart';

List<String> items(Iterable<QueueEntry<String>> list) => [
  for (final e in list) e.item,
];

void main() {
  PlayQueue<String> queue([List<String> list = const ['a', 'b', 'c', 'd']]) =>
      PlayQueue<String>(random: Random(1))..replace(list);

  group('顺序播放', () {
    test('从指定的一首开始，下一首、上一首', () {
      final q = PlayQueue<String>()..replace(['a', 'b', 'c'], start: 1);
      expect(q.current!.item, 'b');
      expect(q.skipNext()!.item, 'c');
      expect(q.skipNext(), isNull); // 不循环：到头不动
      expect(q.current!.item, 'c');
      expect(q.skipPrevious()!.item, 'b');
      expect(q.skipPrevious()!.item, 'a');
      expect(q.skipPrevious(), isNull);
      expect(q.current!.item, 'a');
    });

    test('放完最后一首：不循环时停；列表循环回到开头；单曲循环一直是这首', () {
      final q = queue(['a', 'b'])..jumpTo(1);
      expect(q.advance(), isNull);

      q.repeat = RepeatMode.all;
      expect(q.advance()!.item, 'a');
      expect(q.skipPrevious()!.item, 'b'); // 列表循环时「上一首」也能绕回去

      q.repeat = RepeatMode.one;
      expect(q.advance()!.item, 'b');
      expect(q.advance()!.item, 'b');
      // 单曲循环时用户点「下一首」还是会换歌
      expect(q.skipNext()!.item, 'a');
    });

    test('hasNext / hasPrevious', () {
      final q = queue(['a', 'b']);
      expect(q.hasPrevious, isFalse);
      expect(q.hasNext, isTrue);
      q.skipNext();
      expect(q.hasNext, isFalse);
      q.repeat = RepeatMode.all;
      expect(q.hasNext, isTrue);
      expect(PlayQueue<String>().hasNext, isFalse);
    });

    test('循环方式按 关 → 列表 → 单曲 切换', () {
      expect(RepeatMode.off.next, RepeatMode.all);
      expect(RepeatMode.all.next, RepeatMode.one);
      expect(RepeatMode.one.next, RepeatMode.off);
    });
  });

  group('随机', () {
    final many = [for (var i = 0; i < 20; i++) 's$i'];

    test('随机播放：点的那首先放，其余打乱，每首只放一次', () {
      final q = PlayQueue<String>(random: Random(3))
        ..replace(many, start: 5, shuffle: true);
      expect(q.current!.item, 's5');
      final played = [q.current!.item];
      while (q.advance() != null) {
        played.add(q.current!.item);
      }
      expect(played.toSet().length, 20);
      expect(played, isNot(many)); // 真的打乱了
    });

    test('「随机播放」不指定第一首时也能开始', () {
      final q = PlayQueue<String>(random: Random(3))
        ..replace(many, shuffle: true);
      expect(q.current, isNotNull);
      expect(q.sequence.length, 20);
    });

    test('打开随机：正在放的不变；关掉随机：回到原来的顺序和位置', () {
      final q = PlayQueue<String>(random: Random(4))..replace(many, start: 7);
      q.setShuffle(true);
      expect(q.current!.item, 's7');
      expect(q.index, 0);
      expect(q.upcoming.length, 19);
      q.skipNext();
      final now = q.current!.item;
      q.setShuffle(false);
      expect(q.current!.item, now);
      expect(items(q.sequence), many);
      expect(q.index, many.indexOf(now));
    });

    test('随机 + 列表循环：放完一轮重新打乱，刚放完的那首不会马上又放', () {
      final q = PlayQueue<String>(random: Random(5))
        ..replace(many, shuffle: true)
        ..repeat = RepeatMode.all;
      for (var i = 0; i < 19; i++) {
        q.advance();
      }
      final last = q.current!.item;
      expect(q.advance()!.item, isNot(last));
      expect(q.index, 0);
      expect(q.sequence.toSet().length, 20);
    });
  });

  group('插队、移除、排序', () {
    test('下一首播放：插在正在放的后面；关掉随机后也在它后面', () {
      final q = PlayQueue<String>(random: Random(2))
        ..replace(['a', 'b', 'c', 'd'], start: 1, shuffle: true);
      q.playNext(['x', 'y']);
      expect(items(q.upcoming).take(2), ['x', 'y']);
      q.setShuffle(false);
      expect(items(q.sequence), ['a', 'b', 'x', 'y', 'c', 'd']);
    });

    test('队列是空的时「下一首播放」就是开始放它', () {
      final q = PlayQueue<String>()..playNext(['x']);
      expect(q.current!.item, 'x');
    });

    test('加到队列末尾', () {
      final q = queue(['a', 'b'])..append(['z']);
      expect(items(q.sequence), ['a', 'b', 'z']);
      final empty = PlayQueue<String>()..append(['z']);
      expect(empty.current!.item, 'z');
    });

    test('同一首歌可以出现两次，分别移除', () {
      final q = queue(['a', 'b'])..append(['a']);
      expect(q.remove(q.sequence[2]), isFalse);
      expect(items(q.sequence), ['a', 'b']);
      expect(q.current!.item, 'a');
    });

    test('移除前面的、后面的、正在放的', () {
      final q = queue()..jumpTo(2); // c
      expect(q.remove(q.sequence[0]), isFalse);
      expect(q.current!.item, 'c');
      expect(q.remove(q.sequence[2]), isFalse); // d
      expect(q.current!.item, 'c');
      // 移除正在放的、而且它是最后一首：退到前一首
      expect(q.remove(q.current!), isTrue);
      expect(q.current!.item, 'b');

      final q2 = queue()..jumpTo(1);
      expect(q2.remove(q2.current!), isTrue);
      expect(q2.current!.item, 'c'); // 后面那首补上来

      final q3 = queue(['a']);
      expect(q3.remove(q3.current!), isTrue);
      expect(q3.current, isNull);
      expect(q3.isEmpty, isTrue);
    });

    test('拖动排序：正在放的跟着走；不随机时原顺序也变', () {
      final q = queue()..jumpTo(1); // b
      q.move(3, 0); // d 拖到最前
      expect(items(q.sequence), ['d', 'a', 'b', 'c']);
      expect(q.current!.item, 'b');
      expect(q.index, 2);
      expect(items(q.original), ['d', 'a', 'b', 'c']);
      q.move(2, 3); // 正在放的拖到最后
      expect(q.current!.item, 'b');
      expect(q.index, 3);
    });

    test('清空接下来 / 全部清空', () {
      final q = queue()..jumpTo(2);
      q.clearUpcoming();
      expect(items(q.sequence), ['c']);
      expect(q.current!.item, 'c');
      q.clear();
      expect(q.current, isNull);
      expect(q.index, -1);
    });
  });

  group('保存和恢复', () {
    test('order 记下播放顺序，restore 原样恢复', () {
      final q = PlayQueue<String>(random: Random(9))
        ..replace(['a', 'b', 'c', 'd', 'e'], start: 2, shuffle: true)
        ..skipNext();
      final saved = (items(q.original), q.order, q.index);

      final r = PlayQueue<String>()
        ..restore(saved.$1, order: saved.$2, index: saved.$3, shuffle: true);
      expect(items(r.sequence), items(q.sequence));
      expect(r.current!.item, q.current!.item);
      expect(r.shuffle, isTrue);
      r.setShuffle(false);
      expect(items(r.sequence), ['a', 'b', 'c', 'd', 'e']);
    });

    test('数据对不上时按原顺序恢复，下标截到范围内', () {
      final r = PlayQueue<String>()
        ..restore(['a', 'b'], order: [0, 0], index: 9, shuffle: false);
      expect(items(r.sequence), ['a', 'b']);
      expect(r.current!.item, 'b');
      final empty = PlayQueue<String>()
        ..restore([], order: [], index: 0, shuffle: false);
      expect(empty.current, isNull);
    });
  });
}
