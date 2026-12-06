/// 多久没备份就提醒（模块说明 5.2 节）
const int backupStaleDays = 30;

/// 点了「以后再说」多久不再提醒
const int backupSnoozeDays = 7;

/// 列表顶上的备份提醒
enum BackupReminder {
  /// 有条目，但还没备份过
  never,

  /// 上次备份超过 [backupStaleDays] 天了
  stale,
}

/// 要不要提醒备份：没有条目时不提醒；「以后再说」之后 [backupSnoozeDays] 天里不提醒
BackupReminder? backupReminder({
  required int activeCount,
  required DateTime? lastBackupAt,
  required DateTime? snoozedAt,
  required DateTime now,
}) {
  if (activeCount == 0) return null;
  if (snoozedAt != null &&
      now.difference(snoozedAt) < const Duration(days: backupSnoozeDays)) {
    return null;
  }
  if (lastBackupAt == null) return BackupReminder.never;
  if (now.difference(lastBackupAt) > const Duration(days: backupStaleDays)) {
    return BackupReminder.stale;
  }
  return null;
}
