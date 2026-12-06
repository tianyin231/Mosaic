import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/modules/authenticator/domain/password_generator.dart';

bool _hasAny(String text, String set) => text.split('').any(set.contains);

void main() {
  const all = GeneratorOptions(noLookalikes: false);

  test('长度对，只用选了的字符', () {
    final random = Random(1);
    for (final length in [8, 20, 64]) {
      final p = generatePassword(all.copyWith(length: length), random);
      expect(p.length, length);
    }
    const onlyDigits = GeneratorOptions(
      upper: false,
      lower: false,
      symbols: false,
      noLookalikes: false,
    );
    final digits = generatePassword(onlyDigits, random);
    expect(RegExp(r'^[0-9]{20}$').hasMatch(digits), isTrue, reason: digits);
  });

  test('选了的每种字符至少有一个（最短 8 位时也是）', () {
    final random = Random(2);
    for (var i = 0; i < 500; i++) {
      final p = generatePassword(all.copyWith(length: 8), random);
      expect(_hasAny(p, GeneratorChars.upper), isTrue, reason: p);
      expect(_hasAny(p, GeneratorChars.lower), isTrue, reason: p);
      expect(_hasAny(p, GeneratorChars.digits), isTrue, reason: p);
      expect(_hasAny(p, GeneratorChars.symbols), isTrue, reason: p);
    }
  });

  test('没选的字符不会出现', () {
    final random = Random(3);
    const noSymbols = GeneratorOptions(symbols: false);
    for (var i = 0; i < 200; i++) {
      final p = generatePassword(noSymbols, random);
      expect(_hasAny(p, GeneratorChars.symbols), isFalse, reason: p);
    }
  });

  test('去掉容易看错的字符：0 O 1 l I 都不出现，其余字符都还会出现', () {
    final random = Random(4);
    const options = GeneratorOptions(length: 64);
    final seen = <String>{};
    for (var i = 0; i < 300; i++) {
      final p = generatePassword(options, random);
      expect(_hasAny(p, GeneratorChars.lookalikes), isFalse, reason: p);
      seen.addAll(p.split(''));
    }
    final expected = generatorCharSets(options).join().split('').toSet();
    expect(seen, expected);
    expect(expected.length, 26 + 26 + 10 + 13 - 5);
  });

  test('「至少一个」的那几个不总在前面（整个打乱了）', () {
    // 不打乱的话，第一位永远是「至少一个」的大写字母
    final random = Random(5);
    const options = GeneratorOptions(
      length: 8,
      lower: false,
      symbols: false,
      noLookalikes: false,
    );
    final positions = <int>{};
    for (var i = 0; i < 400; i++) {
      final p = generatePassword(options, random);
      positions.add(p.split('').indexWhere(GeneratorChars.upper.contains));
    }
    expect(positions, containsAll([0, 1, 2]));
  });

  test('一种都没选、长度不对时报错', () {
    const none = GeneratorOptions(
      upper: false,
      lower: false,
      digits: false,
      symbols: false,
    );
    expect(() => generatePassword(none, Random(6)), throwsArgumentError);
    expect(
      () => generatePassword(all.copyWith(length: 7), Random(6)),
      throwsArgumentError,
    );
    expect(
      () => generatePassword(all.copyWith(length: 65), Random(6)),
      throwsArgumentError,
    );
  });

  test('用的是传进来的随机数：同一个种子生成同一个密码', () {
    expect(generatePassword(all, Random(7)), generatePassword(all, Random(7)));
    expect(
      generatePassword(all, Random(7)),
      isNot(generatePassword(all, Random(8))),
    );
  });

  test('kinds、相等', () {
    expect(const GeneratorOptions().kinds, 4);
    expect(const GeneratorOptions(upper: false, digits: false).kinds, 2);
    expect(
      const GeneratorOptions().copyWith(length: 30),
      const GeneratorOptions(length: 30),
    );
  });
}
