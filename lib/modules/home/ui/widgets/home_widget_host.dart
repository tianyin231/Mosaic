import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/home_widget_card.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 放一个小组件：需要时先初始化它的模块（加载中 / 失败可重试），画的时候出错只影响它自己。
class HomeWidgetHost extends ConsumerWidget {
  const HomeWidgetHost({super.key, required this.module, required this.spec});

  final AppModule module;
  final HomeWidgetSpec spec;

  static final _log = appLogger('home');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!spec.needsInit) return _build(context);
    final ready = ref.watch(moduleReadyProvider(module.id));
    return switch (ready) {
      AsyncData() => _build(context),
      AsyncError() => _Message(
        title: spec.title,
        message: context.l10n.home_widgetLoadFailed,
        onRetry: () => ref.invalidate(moduleReadyProvider(module.id)),
      ),
      _ => _Message(
        title: spec.title,
        message: context.l10n.home_widgetLoading,
      ),
    };
  }

  Widget _build(BuildContext context) {
    try {
      return spec.builder(context);
    } on Object catch (e, s) {
      _log.warning('小组件 ${module.id}.${spec.id} 出错了', e, s);
      return _Message(
        title: spec.title,
        message: context.l10n.home_widgetCrashed,
      );
    }
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.message, this.onRetry});

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return HomeWidgetCard(
      title: title,
      trailing: onRetry == null
          ? null
          : AppButton(label: context.l10n.common_retry, onPressed: onRetry),
      child: Text(
        message,
        style: t.text.callout.copyWith(color: t.colors.textSecondary),
      ),
    );
  }
}
