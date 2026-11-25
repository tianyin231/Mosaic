import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/module/shell_accessory.dart';
import 'package:mosaic/core/module/shell_content.dart';

final _log = appLogger('shell.accessory');

/// 现在要显示的外壳挂件（P2-9）：按导航顺序，第一个「模块已经初始化好、并且 visible」的。没有时是 null。
///
/// 只 watch 已经初始化好的模块的 visible，不会为了挂件去初始化模块。
final activeShellAccessoryProvider = Provider<ShellAccessory?>((ref) {
  for (final m in ref.watch(enabledModulesProvider)) {
    final accessory = m.shellAccessory;
    if (accessory == null || !ref.watch(moduleIsReadyProvider(m.id))) {
      continue;
    }
    try {
      if (ref.watch(accessory.visible)) return accessory;
    } on Object catch (e, s) {
      // 模块正在关掉时可能取不到状态：这一次先不显示
      _log.fine('挂件状态取不到：${m.id}', e, s);
    }
  }
  return null;
});

/// 启动后（第一帧画完）在后台初始化那些说要提前准备挂件的模块（比如上次在放歌的音乐），
/// 让迷你播放条早点出来，又不拖慢第一帧。
class ShellAccessoryWarmup extends ConsumerStatefulWidget {
  const ShellAccessoryWarmup({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ShellAccessoryWarmup> createState() =>
      _ShellAccessoryWarmupState();
}

class _ShellAccessoryWarmupState extends ConsumerState<ShellAccessoryWarmup> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final m in ref.read(enabledModulesProvider)) {
        final early = m.shellAccessory?.initEarly;
        if (early == null || !early(ref.read(moduleContextProvider(m.id)))) {
          continue;
        }
        unawaited(
          ref.read(moduleReadyProvider(m.id).future).catchError((
            Object e,
            StackTrace s,
          ) {
            _log.warning('提前初始化失败：${m.id}', e, s);
          }),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 内容区自己的导航栈（电脑布局）：模块往这里推的页面（音乐的正在播放页、播放队列面板）
/// 只盖住内容区，侧栏还在。模块里用 `Navigator.of(context)` 从挂件里推就是推到这里
/// （页面里的 `Navigator.of(context)` 拿到的还是各模块自己的导航栈）。
/// 不在它下面的地方（命令、首页小组件）用 `ShellContent.navigatorOf` 找到它。
class ContentNavigator extends StatefulWidget {
  const ContentNavigator({super.key, required this.child});

  final Widget child;

  @override
  State<ContentNavigator> createState() => _ContentNavigatorState();
}

class _ContentNavigatorState extends State<ContentNavigator> {
  // 只建一次：内容本身从 _CurrentContent 里取，外壳重建时跟着变
  final Route<void> _base = _ContentBaseRoute();

  @override
  Widget build(BuildContext context) => _ContentScope(
    content: widget.child,
    // 不和最外层的导航栈共用 HeroController（共用会报错）
    child: HeroControllerScope.none(
      child: Navigator(
        key: ShellContent.navigatorKey,
        onGenerateInitialRoutes: (_, _) => [_base],
      ),
    ),
  );
}

/// 最底下放内容的那一页。故意不用 PageRoute：PageRoute 带一层「挡住下面」的遮罩（BlockSemantics），
/// 会把旁边侧栏的按钮也从读屏里挡掉（套一层 Semantics 边界隔开又会触发 Flutter 的断言）
class _ContentBaseRoute extends OverlayRoute<void> {
  @override
  Iterable<OverlayEntry> createOverlayEntries() => [
    OverlayEntry(
      opaque: true,
      maintainState: true,
      builder: (_) => const _CurrentContent(),
    ),
  ];
}

class _ContentScope extends InheritedWidget {
  const _ContentScope({required this.content, required super.child});

  final Widget content;

  @override
  bool updateShouldNotify(_ContentScope old) => old.content != content;
}

class _CurrentContent extends StatelessWidget {
  const _CurrentContent();

  @override
  Widget build(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ContentScope>()!.content;
}
