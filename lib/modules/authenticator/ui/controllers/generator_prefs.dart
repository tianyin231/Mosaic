import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/services/secure/secure_random.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';

/// 设置里的键（自动带 `authenticator.` 前缀，模块说明第 5 节）
abstract final class AuthenticatorSettingKeys {
  static const genLength = 'genLength';
  static const genUpper = 'genUpper';
  static const genLower = 'genLower';
  static const genDigits = 'genDigits';
  static const genSymbols = 'genSymbols';
  static const genNoLookalikes = 'genNoLookalikes';

  /// 复制后多久清空剪贴板：秒数，0 是不清空（`entry_clipboard.dart`）
  static const copyClearSeconds = 'copyClearSeconds';

  /// 离开多久重新上锁：分钟（`vault_lock.dart`，P6-9）。访问密码本身不在普通设置里
  static const relockMinutes = 'relockMinutes';

  /// 上次导出 Mosaic 加密备份的时间、备份提醒点了「以后再说」的时间（UTC 毫秒，`backup_prefs.dart`）
  static const lastBackupAt = 'lastBackupAt';
  static const backupSnoozedAt = 'backupSnoozedAt';
}

/// 生成密码用的随机数：平时是系统的安全随机数，测试里换成固定种子的
final passwordRandomProvider = Provider<Random>((ref) => secureRandom);

/// 密码生成器上次用的选项（长度、几种字符）。改了马上存，下次打开生成器照着来。
///
/// 只是生成器的偏好，不是密码本身，放在普通设置里。不用初始化模块就能读。
final generatorOptionsProvider =
    NotifierProvider<GeneratorOptionsController, GeneratorOptions>(
      GeneratorOptionsController.new,
    );

class GeneratorOptionsController extends Notifier<GeneratorOptions> {
  ScopedSettings get _settings =>
      ref.read(moduleContextProvider(authenticatorModuleId)).settings;

  @override
  GeneratorOptions build() {
    final s = ref.watch(moduleContextProvider(authenticatorModuleId)).settings;
    const d = GeneratorOptions();
    final read = GeneratorOptions(
      length: (s.getInt(AuthenticatorSettingKeys.genLength) ?? d.length).clamp(
        GeneratorOptions.minLength,
        GeneratorOptions.maxLength,
      ),
      upper: s.getBool(AuthenticatorSettingKeys.genUpper) ?? d.upper,
      lower: s.getBool(AuthenticatorSettingKeys.genLower) ?? d.lower,
      digits: s.getBool(AuthenticatorSettingKeys.genDigits) ?? d.digits,
      symbols: s.getBool(AuthenticatorSettingKeys.genSymbols) ?? d.symbols,
      noLookalikes:
          s.getBool(AuthenticatorSettingKeys.genNoLookalikes) ?? d.noLookalikes,
    );
    // 存的值不对（一种字符都没选）时用默认的几种
    return read.kinds == 0
        ? read.copyWith(upper: true, lower: true, digits: true, symbols: true)
        : read;
  }

  /// 换成新的选项并存起来。一种字符都没选的不收（界面上最后一个开关关不掉）
  Future<void> set(GeneratorOptions options) async {
    if (options.kinds == 0 || options == state) return;
    state = options;
    final s = _settings;
    await Future.wait([
      s.setInt(AuthenticatorSettingKeys.genLength, options.length),
      s.setBool(AuthenticatorSettingKeys.genUpper, options.upper),
      s.setBool(AuthenticatorSettingKeys.genLower, options.lower),
      s.setBool(AuthenticatorSettingKeys.genDigits, options.digits),
      s.setBool(AuthenticatorSettingKeys.genSymbols, options.symbols),
      s.setBool(AuthenticatorSettingKeys.genNoLookalikes, options.noLookalikes),
    ]);
  }
}
