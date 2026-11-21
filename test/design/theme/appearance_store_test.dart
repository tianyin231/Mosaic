import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/platform/window/desktop_window.dart';
import 'package:mosaic/core/services/settings/key_value_store.dart';
import 'package:mosaic/core/services/settings/settings.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/accent_presets.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';
import 'package:mosaic/design/tokens/spacing.dart';

import '../../helpers/app_harness.dart';

void main() {
  test('改了外观设置会保存，重新创建后能恢复', () async {
    final store = MemoryKeyValueStore();
    final c1 = testContainer(store: store);
    const changed = AppearanceSettings(
      themeMode: ThemeMode.dark,
      accent: Color(0xFF30C25A),
      glassStrength: 20,
      cornerScale: 1.4,
      density: UiDensity.compact,
      transparency: 0.6,
      windowMaterial: WindowMaterial.mica,
      windowControls: WindowControlsStyle.windows,
      background: AppBackground.dusk,
      backgroundBlur: 24,
    );
    await c1.read(appearanceProvider.notifier).update((_) => changed);

    final c2 = testContainer(store: store);
    expect(c2.read(appearanceProvider), changed);
  });

  test('preview 只改界面不保存', () async {
    final store = MemoryKeyValueStore();
    final c1 = testContainer(store: store);
    c1
        .read(appearanceProvider.notifier)
        .preview((s) => s.copyWith(accent: AccentPreset.pink.color));
    expect(c1.read(appearanceProvider).accent, AccentPreset.pink.color);

    final c2 = testContainer(store: store);
    expect(c2.read(appearanceProvider), const AppearanceSettings());
  });

  test('保存的值坏了时，那一项用默认值，其他项照常恢复', () async {
    final store = MemoryKeyValueStore();
    final s = SettingsService(store).scope('shell');
    await s.setString(AppearanceStore.themeModeKey, 'purple'); // 不认识的枚举名
    await s.setString(AppearanceStore.glassStrengthKey, '60'); // 类型不对
    await s.setDouble(AppearanceStore.transparencyKey, 5); // 超出范围
    await s.setDouble(AppearanceStore.cornerScaleKey, double.nan);
    await s.setString(AppearanceStore.densityKey, 'compact'); // 正常
    const d = AppearanceSettings();
    final restored = AppearanceStore.restore(s);
    expect(restored.themeMode, d.themeMode);
    expect(restored.glassStrength, d.glassStrength);
    expect(restored.transparency, d.transparency);
    expect(restored.cornerScale, d.cornerScale);
    expect(restored.density, UiDensity.compact);
  });

  test('强调色保存时去掉了透明度也能恢复成不透明的颜色', () async {
    final store = MemoryKeyValueStore();
    final s = SettingsService(store).scope('shell');
    await s.setInt(AppearanceStore.accentKey, 0x0030C25A);
    expect(AppearanceStore.restore(s).accent, const Color(0xFF30C25A));
  });
}
