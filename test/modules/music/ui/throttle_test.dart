import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/ui/controllers/browse_providers.dart';

void main() {
  test('第一个马上发；窗口内的合并成最新一个；结束时把最后一个发出去', () async {
    const window = Duration(milliseconds: 400);
    final src = StreamController<int>();
    final got = <int>[];
    final done = Completer<void>();
    throttleLatest(src.stream, window).listen(got.add, onDone: done.complete);
    src.add(1);
    await pumpEventQueue();
    expect(got, [1]);
    src
      ..add(2)
      ..add(3);
    await pumpEventQueue();
    expect(got, [1]);
    await Future<void>.delayed(window * 2);
    expect(got, [1, 3]);
    src.add(4);
    unawaited(src.close());
    await done.future.timeout(const Duration(seconds: 2));
    expect(got, [1, 3, 4]);
  });
}
