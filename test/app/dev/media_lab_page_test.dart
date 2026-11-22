import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/dev/media_lab_page.dart';
import 'package:mosaic/core/services/media/media_player.dart';
import 'package:mosaic/core/services/media/media_session.dart';

import '../../helpers/fake_media.dart';
import '../../helpers/theme_harness.dart';

void main() {
  testWidgets('打开时创建播放器，关掉时释放播放器、清掉系统媒体控制', (tester) async {
    final player = FakeMediaPlayer();
    final session = FakeMediaSession();
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [
          mediaPlayerFactoryProvider.overrideWithValue(() => player),
          mediaSessionProvider.overrideWithValue(session),
        ],
        child: const MediaLabPage(),
      ),
    );
    expect(find.text('还没有选文件'), findsOneWidget);

    // 没有选文件时按媒体键：记下来，不出错
    session.send(const MediaPlay());
    await tester.pump();
    expect(find.text('MediaPlay'), findsOneWidget);
    expect(player.calls, ['play']);

    await tester.pumpWidget(const SizedBox());
    expect(player.disposed, isTrue);
    expect(session.clearCount, 1);
  });

  testWidgets('创建播放器失败时页面照样打开，显示原因', (tester) async {
    await pumpThemed(
      tester,
      ProviderScope(
        overrides: [
          mediaPlayerFactoryProvider.overrideWithValue(
            () => throw StateError('找不到 libmpv'),
          ),
          mediaSessionProvider.overrideWithValue(FakeMediaSession()),
        ],
        child: const MediaLabPage(),
      ),
    );
    expect(find.textContaining('找不到 libmpv'), findsOneWidget);
  });
}
