import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/platform/shortcuts.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Windows 用 Ctrl，写成「Ctrl K」', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final a = AppShortcuts.commandPalette;
    expect(a.control, isTrue);
    expect(a.meta, isFalse);
    expect(AppShortcuts.label(a), 'Ctrl K');
    expect(
      AppShortcuts.label(AppShortcuts.primary(LogicalKeyboardKey.comma)),
      'Ctrl ,',
    );
  });

  test('macOS 用 ⌘，写成「⌘K」', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final a = AppShortcuts.commandPalette;
    expect(a.meta, isTrue);
    expect(a.control, isFalse);
    expect(AppShortcuts.label(a), '⌘K');
  });

  test('方向键显示成箭头', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(
      AppShortcuts.label(AppShortcuts.primary(LogicalKeyboardKey.arrowRight)),
      'Ctrl →',
    );
  });
}
