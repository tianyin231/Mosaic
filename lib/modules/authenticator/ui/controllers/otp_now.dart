import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

/// 验证码用的「现在」：每到整秒更新一次。只有显示验证码的小部件 watch 它，
/// 每秒只重画这些小部件（模块说明第 8 节：只刷新看得见的行）。没人看时自动停。
final otpNowProvider = NotifierProvider.autoDispose<OtpNowController, DateTime>(
  OtpNowController.new,
);

class OtpNowController extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    final clock = ref.watch(authenticatorClockProvider);
    ref.onDispose(() => _timer?.cancel());
    _schedule(clock);
    return clock();
  }

  void _schedule(DateTime Function() clock) {
    _timer?.cancel();
    final now = clock();
    // 对齐到下一个整秒，验证码换的时候不会晚半秒
    final wait = Duration(milliseconds: 1000 - now.millisecond);
    _timer = Timer(wait, () {
      state = clock();
      _schedule(clock);
    });
  }
}
