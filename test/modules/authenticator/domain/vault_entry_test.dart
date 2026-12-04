import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/totp.dart';
import 'package:mosaic/modules/authenticator/domain/vault_entry.dart';

final _t0 = DateTime.utc(2026, 12, 4, 8);
final _t1 = DateTime.utc(2026, 12, 5, 9, 30);

/// 存进文件再读出来（和真的一样经过 JSON 文字）
VaultEntry _roundTrip(VaultEntry e) =>
    VaultEntry.fromJson(jsonDecode(jsonEncode(e.toJson())));

void main() {
  test('什么都填了的条目：存了读回来一样', () {
    final entry = VaultEntry(
      id: 'e1',
      createdAt: _t0,
      updatedAt: _t1,
      title: 'GitHub',
      username: 'me@example.com',
      password: 'p@ss 密码',
      urls: const ['https://github.com', 'github.com'],
      otp: OtpParams(
        secret: 'jbsw y3dp ehpk 3pxp',
        algorithm: OtpAlgorithm.sha256,
        digits: 8,
        period: 60,
      ),
      notes: '第一行\n第二行',
      fields: const [
        VaultField(id: 'f1', label: '恢复码', value: 'abcd-efgh', hidden: true),
        VaultField(id: 'f2', label: '客服电话', value: '400-000'),
      ],
      group: '工作',
      favorite: true,
      deletedAt: _t1,
    );
    final back = _roundTrip(entry);
    expect(back.title, 'GitHub');
    expect(back.username, 'me@example.com');
    expect(back.password, 'p@ss 密码');
    expect(back.urls, ['https://github.com', 'github.com']);
    expect(back.otp, entry.otp);
    expect(back.otp!.secret, 'JBSWY3DPEHPK3PXP');
    expect(back.notes, '第一行\n第二行');
    expect(
      [for (final f in back.fields) (f.id, f.label, f.value, f.hidden)],
      [('f1', '恢复码', 'abcd-efgh', true), ('f2', '客服电话', '400-000', false)],
    );
    expect(back.group, '工作');
    expect(back.favorite, isTrue);
    expect(back.createdAt, _t0);
    expect(back.updatedAt, _t1);
    expect(back.deletedAt, _t1);
    expect(back.isDeleted, isTrue);
  });

  test('「随意补全」：只有 id 和时间也行，其他都是空的', () {
    final back = VaultEntry.fromJson({
      'id': 'e1',
      'createdAt': _t0.toIso8601String(),
      'updatedAt': _t0.toIso8601String(),
    });
    expect(back.title, '');
    expect(back.password, '');
    expect(back.urls, isEmpty);
    expect(back.otp, isNull);
    expect(back.fields, isEmpty);
    expect(back.favorite, isFalse);
    expect(back.isDeleted, isFalse);
    // 补上密码和验证码，别的不变
    final filled = back.copyWith(
      password: 'new',
      otp: OtpParams(secret: 'JBSWY3DPEHPK3PXP'),
    );
    expect(filled.password, 'new');
    expect(filled.otp, isNotNull);
    expect(filled.title, '');
    expect(filled.copyWith(clearOtp: true).otp, isNull);
  });

  test('不认识的字段（以后的版本加的）原样留着', () {
    final json = {
      'id': 'e1',
      'createdAt': _t0.toIso8601String(),
      'updatedAt': _t0.toIso8601String(),
      'passkeys': [
        {'rp': 'example.com'},
      ],
      'fields': [
        {'id': 'f1', 'label': 'PIN', 'value': '1234', 'color': 'red'},
      ],
    };
    final back = VaultEntry.fromJson(jsonDecode(jsonEncode(json)));
    final again = _roundTrip(back.copyWith(title: '改了名字'));
    final out = again.toJson();
    expect(out['passkeys'], [
      {'rp': 'example.com'},
    ]);
    expect((out['fields']! as List).single, containsPair('color', 'red'));
    expect(out['title'], '改了名字');
  });

  test('验证码解不出来：不报错、不丢，原样存回去；换了新的验证码才丢掉旧的', () {
    final raw = {'secret': 'NOT-BASE32-!!', 'digits': 7};
    final back = VaultEntry.fromJson({
      'id': 'e1',
      'createdAt': _t0.toIso8601String(),
      'updatedAt': _t0.toIso8601String(),
      'otp': raw,
    });
    expect(back.otp, isNull);
    expect(back.toJson()['otp'], raw);
    expect(_roundTrip(back).toJson()['otp'], raw);

    final fixed = back.copyWith(otp: OtpParams(secret: 'JBSWY3DPEHPK3PXP'));
    expect(fixed.toJson()['otp'], containsPair('secret', 'JBSWY3DPEHPK3PXP'));
    expect(fixed.extra, isNot(contains('otp')));
    expect(back.copyWith(clearOtp: true).toJson(), isNot(contains('otp')));
  });

  test('类型不对：报错，错误里只有字段名，没有内容', () {
    Map<String, Object?> base() => {
      'id': 'e1',
      'createdAt': _t0.toIso8601String(),
      'updatedAt': _t0.toIso8601String(),
    };
    final bad = <Object?>[
      'not a map',
      {...base()}..remove('id'),
      {...base(), 'id': ''},
      {...base()}..remove('createdAt'),
      {...base(), 'updatedAt': '不是时间'},
      {...base(), 'password': 12345678},
      {...base(), 'favorite': 'yes'},
      {
        ...base(),
        'urls': ['ok', 3],
      },
      {...base(), 'fields': 'x'},
      {
        ...base(),
        'fields': [
          {'label': '没有 id'},
        ],
      },
    ];
    for (final json in bad) {
      expect(
        () => VaultEntry.fromJson(json),
        throwsA(
          isA<VaultFormatException>().having(
            (e) => e.toString(),
            'toString',
            isNot(contains('12345678')),
          ),
        ),
        reason: '$json',
      );
    }
  });

  test('toString 不带内容（可能进日志）', () {
    final entry = VaultEntry(
      id: 'e1',
      createdAt: _t0,
      updatedAt: _t0,
      password: 'hunter2',
      fields: const [VaultField(id: 'f1', value: 'secret-pin')],
    );
    expect(entry.toString(), isNot(contains('hunter2')));
    expect(entry.fields.single.toString(), isNot(contains('secret-pin')));
  });
}
