import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme, ThemeData;

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/theme/app_defaults.dart';
import 'package:mosaic/design/theme/app_theme.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/appearance.dart';

/// 这一块不管 App 是浅色还是深色，都用深色主题（强调色、圆角、密度照用户的设置）。
///
/// 给「像唱片封套一样沉浸」的页面用，比如音乐的正在播放页（docs/modules/music.md 第 3 节）。
/// 里面的组件照常用 `context.tokens`，拿到的就是深色的 tokens。
class ForcedDarkTheme extends ConsumerWidget {
  const ForcedDarkTheme({super.key, required this.child});

  final Widget child;

  static (AppearanceSettings, FormFactor)? _cachedFor;
  static ThemeData? _cached;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final formFactor = context.tokens.formFactor;
    final key = (appearance, formFactor);
    if (key != _cachedFor) {
      _cachedFor = key;
      _cached = AppTheme.build(
        brightness: Brightness.dark,
        settings: appearance,
        formFactor: formFactor,
      );
    }
    return Theme(
      data: _cached!,
      child: AppDefaults(child: child),
    );
  }
}
