import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/authenticator/domain/backup_reminder.dart';

/// 什么时候提醒备份（模块说明 5.2 节）
void main() {
  final now = DateTime.utc(2026, 12, 5, 12);

  BackupReminder? remind({int count = 3, DateTime? last, DateTime? snoozed}) =>
      backupReminder(
        activeCount: count,
        lastBackupAt: last,
        snoozedAt: snoozed,
        now: now,
      );

  test('没有条目：不提醒', () {
    expect(remind(count: 0), isNull);
  });

  test('有条目、没备份过：提醒', () {
    expect(remind(), BackupReminder.never);
  });

  test('30 天以内备份过：不提醒；超过 30 天：提醒', () {
    expect(remind(last: now.subtract(const Duration(days: 30))), isNull);
    expect(
      remind(last: now.subtract(const Duration(days: 30, hours: 1))),
      BackupReminder.stale,
    );
  });

  test('「以后再说」之后 7 天里不提醒，过了再提醒', () {
    expect(remind(snoozed: now.subtract(const Duration(days: 6))), isNull);
    expect(
      remind(snoozed: now.subtract(const Duration(days: 7))),
      BackupReminder.never,
    );
  });
}
