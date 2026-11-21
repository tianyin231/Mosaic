import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/app_info.dart';

void main() {
  test('版本号常量和 pubspec.yaml 一致（改版本号时两处一起改）', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([0-9.]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    expect(AppInfo.version, match!.group(1));
  });
}
