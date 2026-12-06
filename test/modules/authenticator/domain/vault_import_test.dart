import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_data.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';
import 'package:mosaic/modules/authenticator/domain/vault_import.dart';

/// 导入时怎么合并（模块说明 5.5 节）
void main() {
  final t0 = DateTime.utc(2026, 11, 1);
  final now = DateTime.utc(2026, 12, 5);

  OtpParams otp(String secret, {int digits = 6}) =>
      OtpParams(secret: secret, digits: digits);

  VaultEntry e(
    String id, {
    String title = '',
    String username = '',
    OtpParams? code,
    String group = '',
    DateTime? deletedAt,
  }) => VaultEntry(
    id: id,
    createdAt: t0,
    updatedAt: t0,
    title: title,
    username: username,
    otp: code,
    group: group,
    deletedAt: deletedAt,
  );

  test('本地是空的：全部新加，原样（时间不改）', () {
    final incoming = [e('a', title: 'A'), e('b', title: 'B')];
    final plan = planImport(const VaultData(), incoming);
    expect(plan.added.map((x) => x.id), ['a', 'b']);
    expect(plan.otpFills, isEmpty);
    expect(plan.skipped, isEmpty);

    final next = applyImport(const VaultData(), plan, now);
    expect(next.entries.map((x) => x.toJson()), [
      for (final x in incoming) x.toJson(),
    ]);
  });

  test('同一个 id 已经有了（在「最近删除」里的也算）：跳过', () {
    final local = VaultData(
      entries: [
        e('a', title: '本地的 A'),
        e('d', title: '删了的', deletedAt: t0),
      ],
    );
    final plan = planImport(local, [
      e('a', title: '备份里的 A'),
      e('d', title: '备份里的 D'),
    ]);
    expect(plan.added, isEmpty);
    expect(plan.skipped.map((s) => (s.$1.id, s.$2)), [
      ('a', ImportSkip.alreadyHave),
      ('d', ImportSkip.alreadyHave),
    ]);
    expect(plan.changesNothing, isTrue);
  });

  test('验证码一样（id 不同）：跳过；参数不同的不算一样', () {
    final local = VaultData(entries: [e('a', code: otp('JBSWY3DPEHPK3PXP'))]);
    final plan = planImport(local, [
      e('x', code: otp('jbsw y3dp ehpk 3pxp')), // 写法不同，同一个密钥
      e('y', code: otp('JBSWY3DPEHPK3PXP', digits: 8)),
    ]);
    expect(plan.skipped.single.$1.id, 'x');
    expect(plan.skipped.single.$2, ImportSkip.sameOtp);
    expect(plan.added.single.id, 'y');
  });

  test('名称和用户名一样（不分大小写）、本地还没有验证码：补进那一条，不新建', () {
    final local = VaultData(
      entries: [
        e('a', title: 'GitHub', username: 'Me@Example.com'),
        e('b', title: 'GitHub', username: 'me@example.com'), // 同名的第二条不补
      ],
    );
    final code = otp('JBSWY3DPEHPK3PXP');
    final plan = planImport(local, [
      e('x', title: ' github ', username: 'me@example.com', code: code),
      e(
        'y',
        title: 'GitHub',
        username: 'me@example.com',
        code: otp('GEZDGNBVGY3TQOJQ'),
      ),
    ]);
    expect(plan.otpFills, [('a', code)]);
    expect(plan.added.single.id, 'y');

    final next = applyImport(local, plan, now);
    expect(next.byId('a')!.otp, code);
    expect(next.byId('a')!.updatedAt, now);
    expect(next.byId('b')!.otp, isNull);
    expect(next.byId('x'), isNull);
    expect(next.byId('y'), isNotNull);
  });

  test('导进来的几条互相之间：同一个验证码只留第一条；删了的不要', () {
    final code = otp('JBSWY3DPEHPK3PXP');
    final plan = planImport(const VaultData(), [
      e('x', code: code),
      e('y', code: code),
      e('z', title: '删了的', deletedAt: t0),
    ]);
    expect(plan.added.map((x) => x.id), ['x']);
    expect(plan.skipped.single.$1.id, 'y');
  });

  test('defaultGroup：只给没有分组的新条目写上', () {
    final plan = planImport(const VaultData(), [
      e('x'),
      e('y', group: '工作'),
    ], defaultGroup: '栖钥');
    expect(plan.added.map((x) => x.group), ['栖钥', '工作']);
  });

  test('applyImport：算好之后本地又变了，也不会重复加、不会盖掉', () {
    final code = otp('JBSWY3DPEHPK3PXP');
    final local = VaultData(entries: [e('a', title: 'A')]);
    final plan = planImport(local, [
      e('n', title: 'N'),
      e('x', title: 'A', code: code),
    ]);
    // 预览的时候，用户在别处给 a 加了验证码、又建了 id 为 n 的条目（不太可能，但要稳）
    final changed = VaultData(
      entries: [
        e('a', title: 'A', code: otp('GEZDGNBVGY3TQOJQ')),
        e('n', title: '本地 N'),
      ],
    );
    final next = applyImport(changed, plan, now);
    expect(next.byId('a')!.otp, otp('GEZDGNBVGY3TQOJQ'));
    expect(next.byId('n')!.title, '本地 N');
    expect(next.entries, hasLength(2));
  });
}
