import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';

/// 给整个 App 提供默认的文字样式（正文字号 + 主要文字颜色）。
///
/// 我们不用 Material 的 Scaffold，没有它提供默认文字样式，文字会显示成 Flutter 的
/// 「缺少样式」警示样式（红字加黄色双下划线）。所以在 App 最外层（MaterialApp.builder）包一层。
class AppDefaults extends StatelessWidget {
  const AppDefaults({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DefaultTextStyle(
      style: t.text.body.copyWith(color: t.colors.textPrimary),
      child: child,
    );
  }
}
