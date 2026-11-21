import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';

/// 首页（下一步加上问候语和小组件网格）。
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(AppLayout.pageInset(t.formFactor)),
        child: Text('首页', style: t.text.largeTitle),
      ),
    );
  }
}
