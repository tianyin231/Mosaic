import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/command.dart';
import 'package:mosaic/core/module/file_handler.dart';
import 'package:mosaic/core/module/home_widget.dart';
import 'package:mosaic/core/module/module_context.dart';
import 'package:mosaic/core/module/nav_child.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/core/module/shell_accessory.dart';

export 'package:mosaic/core/module/command.dart';
export 'package:mosaic/core/module/command_palette_intent.dart';
export 'package:mosaic/core/module/file_handler.dart';
export 'package:mosaic/core/module/home_widget.dart';
export 'package:mosaic/core/module/nav_child.dart';
export 'package:mosaic/core/module/plugin_info.dart';

/// 模块在导航里的固定位置（见 [AppModule.navPin]）。
enum NavPin {
  /// 不固定，按用户排的顺序
  none,

  /// 固定在最上面（首页）
  top,

  /// 固定在最下面，和其他模块隔开（设置）
  bottom,
}

/// 模块协议：每个功能模块（音乐、文件、视频、2FA……）都实现这个类。
///
/// 在 App 里，模块就是「原生插件」（ADR-0014）；以后导入的脚本插件也被包装成这个类（`PluginModule`，P4-2），
/// 走同样的挂载点，在同一个插件管理页里管理。
///
/// 规则（ARCHITECTURE.md 第 4 节、ADR-0002）：
/// - 模块只能 import `core/` 和 `design/`，不能 import 别的模块
/// - 模块入口文件是 `modules/<id>/<id>_module.dart`，在 `app/module_list.dart` 里登记一行就能用
/// - 被禁用的模块不出现在导航里、不初始化，它的页面会被重定向到首页
///
/// 以后的任务会继续给它加「可选的」能力（都有默认实现，不影响已有模块）：
/// 首页小组件（P1-8）、命令和全局搜索（P1-9）、「用…打开」（P3）。
abstract class AppModule {
  const AppModule();

  /// 全局唯一的 id：一个小写英文单词（可以带数字），**定下来就永远不改**。
  /// 数据目录、设置的命名空间、路由前缀都靠它。`shell` 是外壳自己用的，不能当模块 id。
  String get id;

  /// 显示的名字（导航、设置页里用）。P1-11 之后从文案文件里取
  String title(BuildContext context);

  /// 一句话说明（插件管理页里显示），没有就返回 null
  String? description(BuildContext context) => null;

  /// 插件说明（P4-1，ADR-0014）：原生还是脚本插件、版本、作者、权限。
  /// 编译进 App 的模块都是内置的原生插件，用默认值就行；脚本插件（`PluginModule`）返回自己 plugin.json 里写的
  PluginInfo get pluginInfo => PluginInfo.builtIn;

  /// 导航里的图标，平时用普通版
  IconData get icon;

  /// 选中时的图标，一般是实心版
  IconData get selectedIcon => icon;

  /// 能不能被用户关掉。首页、设置这种核心模块返回 false
  bool get canDisable => true;

  /// 第一次安装、用户还没设置过时，是不是默认打开
  bool get enabledByDefault => true;

  /// 在导航里固定的位置：首页固定在最上面，设置固定在最下面；其他模块按用户排的顺序。
  /// 固定位置的模块不参与排序，在插件管理页里单独一组（「核心插件」）
  NavPin get navPin => NavPin.none;

  /// 模块的页面。每条路由的路径都必须是 `/<id>` 或以 `/<id>/` 开头
  List<RouteBase> get routes;

  /// 设置页里这个模块自己的分区，一般是一个 `SettingsGroup`（标题用模块名，见 design/components/settings_rows.dart）。
  /// 没有就返回 null（默认）。
  ///
  /// 只在模块打开着时显示，排在「插件」分组后面。**打开设置页不会初始化模块**，
  /// 所以这里只能读写模块的设置（`ref.watch(moduleContextProvider('<id>')).settings`），
  /// 不能依赖 [init] 里才准备好的东西（比如数据库）
  Widget? buildSettingsSection(BuildContext context) => null;

  /// 往首页放的小组件（见 [HomeWidgetSpec]），默认没有。
  ///
  /// 只在模块打开着时显示，按模块在导航里的顺序排。小组件 [HomeWidgetSpec.needsInit] 为 true 时，
  /// 首页会先初始化模块（显示「加载中」，失败时显示「重试」）
  List<HomeWidgetSpec> homeWidgets(BuildContext context) => const [];

  /// 完整侧栏里显示在模块下面的子入口（见 [NavChild]），默认没有。
  ///
  /// 只在这个模块是当前模块时展开。图标侧栏和手机布局里不显示，模块要在页面里自己放切换控件
  /// （判断办法：`AppLayout.navStyleFor(MediaQuery.sizeOf(context).width) != NavStyle.sidebar`）
  List<NavChild> navChildren(BuildContext context) => const [];

  /// 外壳挂件（见 [ShellAccessory]）：放在所有页面上面的东西，比如音乐的迷你播放条。默认没有。
  /// **每次要返回同一个对象**：外壳用它判断「还是不是同一个挂件」，换了对象会重建并重新播放出现动画
  ShellAccessory? get shellAccessory => null;

  /// 命令面板里的命令（见 [AppCommand]），默认没有。只在模块打开着时出现；带快捷键的在整个 App 里都能用。
  ///
  /// 外壳已经给每个模块加了「打开 xx」，这里不用再加
  List<AppCommand> commands(BuildContext context) => const [];

  /// 打开这个模块的快捷键（「打开 xx」那条命令用），比如设置是 Ctrl+,
  SingleActivator? get openShortcut => null;

  /// 能不能在命令面板里搜这个模块的内容（比如歌曲、文件）。为 true 时会调用 [search]
  bool get searchable => false;

  /// 搜这个模块的内容，最多返回几条最相关的。调用前模块已经初始化好（会用到数据库）。
  /// 用户每输入一次都可能调用，要快；过时的结果会被丢掉。
  /// [context] 只用来取文案（`context.l10n`），要在第一个 await 之前取好
  Future<List<SearchResult>> search(BuildContext context, String query) async =>
      const [];

  /// 这个模块能打开的文件（见 [FileHandler]，P3-5）。文件模块里点文件、「用…打开」时用。默认没有
  List<FileHandler> get fileHandlers => const [];

  /// 初始化：打开数据库、恢复状态等。**第一次真正用到这个模块时才调用**（懒初始化），
  /// 调用前数据目录已经建好。抛出异常时会显示出错页面，用户可以重试
  Future<void> init(ModuleContext context) async {}

  /// 模块被关掉、或 App 退出时调用：关闭数据库、停止后台任务等
  Future<void> dispose() async {}
}
