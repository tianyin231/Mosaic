import 'package:flutter/widgets.dart';

/// 侧栏里模块下面的子入口（P2-5），比如音乐的「歌曲 / 专辑 / 艺人 / 文件夹」。
///
/// 只在**完整侧栏**里、**这个模块是当前模块**时展开显示；图标侧栏和手机 Dock 放不下，
/// 模块要在页面里自己放切换控件。
@immutable
class NavChild {
  const NavChild({
    required this.label,
    required this.icon,
    required this.location,
  });

  final String label;
  final IconData icon;

  /// 点了去哪（必须在模块自己的路由下面，比如 `/music/albums`）。
  /// 当前地址等于它、或者在它下面（`/music/albums/xxx`）时，这一项显示为选中
  final String location;

  /// [path] 是不是属于这个子入口
  bool matches(String path) =>
      path == location || path.startsWith('$location/');
}
