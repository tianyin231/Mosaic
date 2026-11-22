import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/module_list.dart';

/// 文案 key 的规则（CONVENTIONS.md 第 10 节）：`<前缀>_<名字>`，前缀是谁在用这条文案：
/// common（大家共用的词）、shell（外壳）、design（设计组件）或某个模块的 id。
void main() {
  test('app_zh.arb 的 key 都带合法的前缀', () {
    final arb = jsonDecode(
      File('lib/l10n/app_zh.arb').readAsStringSync(),
    ) as Map<String, Object?>;
    final prefixes = {
      'common',
      'shell',
      'design',
      for (final m in builtInModules(includeDemo: true)) m.id,
    };
    final keyPattern = RegExp(r'^([a-z][a-z0-9]*)_[a-z][a-zA-Z0-9]*$');
    final bad = <String>[];
    for (final key in arb.keys) {
      if (key.startsWith('@')) continue;
      final m = keyPattern.firstMatch(key);
      if (m == null || !prefixes.contains(m.group(1))) bad.add(key);
    }
    expect(bad, isEmpty, reason: '这些 key 的格式或前缀不对：$bad');
  });
}
