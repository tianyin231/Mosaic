import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/secure_clipboard.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';

/// 复制后多久清空剪贴板（设置里选，模块说明第 3、4 节）
enum CopyClearAfter {
  seconds30(30),
  minute1(60),
  never(0);

  const CopyClearAfter(this.seconds);

  /// 存进设置的值：秒数，0 是不清空
  final int seconds;

  Duration? get duration => seconds == 0 ? null : Duration(seconds: seconds);

  static const defaultValue = CopyClearAfter.seconds30;

  /// 读设置：没存过、存的值不认识时用默认的 30 秒
  static CopyClearAfter fromSeconds(int? seconds) => values.firstWhere(
    (v) => v.seconds == seconds,
    orElse: () => defaultValue,
  );
}

/// 复制后多久清空。只是偏好，放普通设置（`authenticator.copyClearSeconds`）
final copyClearAfterProvider =
    NotifierProvider<CopyClearAfterController, CopyClearAfter>(
      CopyClearAfterController.new,
    );

class CopyClearAfterController extends Notifier<CopyClearAfter> {
  @override
  CopyClearAfter build() => CopyClearAfter.fromSeconds(
    ref
        .watch(moduleContextProvider(authenticatorModuleId))
        .settings
        .getInt(AuthenticatorSettingKeys.copyClearSeconds),
  );

  Future<void> set(CopyClearAfter value) async {
    if (value == state) return;
    state = value;
    await ref
        .read(moduleContextProvider(authenticatorModuleId))
        .settings
        .setInt(AuthenticatorSettingKeys.copyClearSeconds, value.seconds);
  }
}

/// 把条目里的内容（密码、验证码……）放进剪贴板：不进剪贴板历史和云剪贴板，
/// 到了设置的时间、剪贴板里还是它就清空（[SecureClipboard]，ADR-0023）。
/// 复制不上返回 false。界面只认这一个入口
final entryClipboardProvider = Provider<Future<bool> Function(String text)>(
  (ref) =>
      (text) => ref
          .read(secureClipboardProvider)
          .copy(text, clearAfter: ref.read(copyClearAfterProvider).duration),
);
