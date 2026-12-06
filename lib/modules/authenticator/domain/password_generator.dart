import 'dart:math';

/// 密码生成器的选项（模块说明第 2 节）：长度、用哪几种字符、去不去掉容易看错的字符。
///
/// 生成器会记住上次用的选项，下次（以及命令「生成一个密码」）照着生成。
class GeneratorOptions {
  const GeneratorOptions({
    this.length = defaultLength,
    this.upper = true,
    this.lower = true,
    this.digits = true,
    this.symbols = true,
    this.noLookalikes = true,
  });

  static const minLength = 8;
  static const maxLength = 64;
  static const defaultLength = 20;

  final int length;
  final bool upper;
  final bool lower;
  final bool digits;
  final bool symbols;

  /// 去掉容易看错的字符（`0 O 1 l I`）：要照着抄、念给别人听时方便。少几个字符，强度几乎不变
  final bool noLookalikes;

  /// 选了几种字符（至少要有一种）
  int get kinds => [upper, lower, digits, symbols].where((on) => on).length;

  GeneratorOptions copyWith({
    int? length,
    bool? upper,
    bool? lower,
    bool? digits,
    bool? symbols,
    bool? noLookalikes,
  }) => GeneratorOptions(
    length: length ?? this.length,
    upper: upper ?? this.upper,
    lower: lower ?? this.lower,
    digits: digits ?? this.digits,
    symbols: symbols ?? this.symbols,
    noLookalikes: noLookalikes ?? this.noLookalikes,
  );

  @override
  bool operator ==(Object other) =>
      other is GeneratorOptions &&
      other.length == length &&
      other.upper == upper &&
      other.lower == lower &&
      other.digits == digits &&
      other.symbols == symbols &&
      other.noLookalikes == noLookalikes;

  @override
  int get hashCode =>
      Object.hash(length, upper, lower, digits, symbols, noLookalikes);
}

/// 各种字符。符号只用大多数网站都接受的几个（不用引号、反斜杠、空格这些容易被拒或出错的）
abstract final class GeneratorChars {
  static const upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const lower = 'abcdefghijklmnopqrstuvwxyz';
  static const digits = '0123456789';
  static const symbols = r'!@#$%^&*-_=+?';

  /// 容易看错的字符
  static const lookalikes = '0O1lI';
}

/// 按 [options] 用到的几组字符（已经去掉了容易看错的）
List<String> generatorCharSets(GeneratorOptions options) {
  String clean(String set) => options.noLookalikes
      ? set
            .split('')
            .where((c) => !GeneratorChars.lookalikes.contains(c))
            .join()
      : set;
  return [
    if (options.upper) clean(GeneratorChars.upper),
    if (options.lower) clean(GeneratorChars.lower),
    if (options.digits) clean(GeneratorChars.digits),
    if (options.symbols) clean(GeneratorChars.symbols),
  ];
}

/// 生成一个密码。[random] 平时用系统的安全随机数（`core/services/secure/secure_random.dart`），
/// 测试里可以传固定种子的。
///
/// 选了的每种字符至少有一个（不然网站说「要有数字」时会不合格），其余位置从所有选了的字符里随便挑，
/// 最后整个打乱，所以「至少一个」的那几个不会总在前面。
///
/// 一种字符都没选、长度不在 [GeneratorOptions.minLength]–[GeneratorOptions.maxLength] 时抛 [ArgumentError]。
String generatePassword(GeneratorOptions options, Random random) {
  final sets = generatorCharSets(options);
  if (sets.isEmpty) throw ArgumentError('至少要选一种字符');
  RangeError.checkValueInInterval(
    options.length,
    GeneratorOptions.minLength,
    GeneratorOptions.maxLength,
    'length',
  );
  final chars = [for (final set in sets) _pick(set, random)];
  final all = sets.join();
  while (chars.length < options.length) {
    chars.add(_pick(all, random));
  }
  // Fisher–Yates 洗牌：每种排列的可能性一样
  for (var i = chars.length - 1; i > 0; i--) {
    final j = random.nextInt(i + 1);
    final tmp = chars[i];
    chars[i] = chars[j];
    chars[j] = tmp;
  }
  return chars.join();
}

String _pick(String set, Random random) => set[random.nextInt(set.length)];
