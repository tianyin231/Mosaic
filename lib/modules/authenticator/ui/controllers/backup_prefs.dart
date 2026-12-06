import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/services/secure/password_seal.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/modules/authenticator/data/vault_store_owner.dart';
import 'package:mosaic/modules/authenticator/domain/backup_reminder.dart';
import 'package:mosaic/modules/authenticator/domain/quietkey.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/generator_prefs.dart';
import 'package:mosaic/modules/authenticator/ui/controllers/vault_controller.dart';

/// 导出加密备份时 PBKDF2 算多少次。平时 60 万次（和栖钥一样）；测试里换小的，免得每次算好几秒
final backupIterationsProvider = Provider<int>(
  (ref) => defaultPbkdf2Iterations,
);

/// 导出栖钥加密备份时 PBKDF2 算多少次：栖钥只认 60 万次。测试里换小的
final quietKeyIterationsProvider = Provider<int>((ref) => QuietKey.iterations);

/// 上次备份的时间、「以后再说」的时间。只是时间，不敏感，放普通设置
@immutable
class BackupStatus {
  const BackupStatus({this.lastBackupAt, this.snoozedAt});

  final DateTime? lastBackupAt;
  final DateTime? snoozedAt;
}

final backupStatusProvider =
    NotifierProvider<BackupStatusController, BackupStatus>(
      BackupStatusController.new,
    );

class BackupStatusController extends Notifier<BackupStatus> {
  ScopedSettings get _settings =>
      ref.read(moduleContextProvider(authenticatorModuleId)).settings;

  DateTime _now() => ref.read(authenticatorClockProvider)().toUtc();

  static DateTime? _time(int? ms) =>
      ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

  @override
  BackupStatus build() {
    final s = ref.watch(moduleContextProvider(authenticatorModuleId)).settings;
    return BackupStatus(
      lastBackupAt: _time(s.getInt(AuthenticatorSettingKeys.lastBackupAt)),
      snoozedAt: _time(s.getInt(AuthenticatorSettingKeys.backupSnoozedAt)),
    );
  }

  /// 导出了一份 Mosaic 加密备份
  Future<void> recordBackup() async {
    final now = _now();
    state = BackupStatus(lastBackupAt: now, snoozedAt: state.snoozedAt);
    await _settings.setInt(
      AuthenticatorSettingKeys.lastBackupAt,
      now.millisecondsSinceEpoch,
    );
  }

  /// 列表顶上的提醒点了「以后再说」
  Future<void> snooze() async {
    final now = _now();
    state = BackupStatus(lastBackupAt: state.lastBackupAt, snoozedAt: now);
    await _settings.setInt(
      AuthenticatorSettingKeys.backupSnoozedAt,
      now.millisecondsSinceEpoch,
    );
  }
}

/// 列表顶上要不要提醒备份（[backupReminder]）
final backupReminderProvider = Provider<BackupReminder?>((ref) {
  final data = ref.watch(vaultControllerProvider).value?.data;
  if (data == null) return null;
  final status = ref.watch(backupStatusProvider);
  return backupReminder(
    activeCount: data.active.length,
    lastBackupAt: status.lastBackupAt,
    snoozedAt: status.snoozedAt,
    now: ref.read(authenticatorClockProvider)().toUtc(),
  );
});
