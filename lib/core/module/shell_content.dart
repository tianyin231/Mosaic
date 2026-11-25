import 'package:flutter/widgets.dart';

/// 外壳内容区的导航栈（P2-11）。
///
/// 电脑布局里，内容区有自己的导航栈（外壳的 `ContentNavigator`）：往里面推的页面只盖住内容区，侧栏还在
/// （音乐的正在播放页就是这样）。从挂件里 `Navigator.of(context)` 直接就能拿到它；
/// 但命令面板里的命令、首页小组件拿到的 context 不在它下面，就用这里的 [navigatorOf]。
abstract final class ShellContent {
  /// 外壳把它交给内容区的导航栈。模块不要自己用它，用 [navigatorOf]
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey(
    debugLabel: 'shell-content',
  );

  /// 「只盖住内容区」的导航栈。手机布局（窗口很窄时也是）没有内容区导航栈，返回最外层的
  static NavigatorState navigatorOf(BuildContext context) =>
      navigatorKey.currentState ?? Navigator.of(context, rootNavigator: true);
}
