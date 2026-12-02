import 'package:flutter/widgets.dart';

import 'package:mosaic/core/app_info.dart';
import 'package:mosaic/core/module/app_module.dart';

/// 插件的两种（ADR-0014）。在 App 里是同一个体系：同样的挂载点、同一个插件管理页。
enum PluginKind {
  /// 原生插件：Flutter 写、跟着 App 编译（`lib/modules/<id>/`），做软件的基底和重活
  native,

  /// 脚本插件：一个文件夹（plugin.json + ui.rfwtxt + main.js），导入即用（P4-2）
  script,
}

/// 脚本插件要在 plugin.json 里声明的权限（docs/plugins/permissions.md）。
///
/// 名字就是 plugin.json 里写的字符串，**定下来就不改**。
/// 原生插件不用声明：它们跟着 App 一起编译、一起更新，和 App 本身一样可信
enum PluginPermission {
  /// 本插件自己的存储（存在设置里，键是 `<插件 id>.data.*`）
  storage(1),

  /// 联网（`mosaic.fetch`）
  network(1),

  /// 定时运行（`setTimeout`、`setInterval`）
  timer(2),

  /// 写剪贴板（`mosaic.copy`）。**只能写，读不到**：用户可能复制过密码、验证码
  clipboardWrite(2),

  /// 读用户亲手选的文件、图片（`mosaic.pickFile`、`mosaic.images`）。拿不到路径，不能自己翻
  pickFile(3),

  /// 发系统通知（`mosaic.notify`），可以排到以后由系统按时弹出来，App 关着也会弹（ADR-0019）
  notification(4),

  /// 放声音（`mosaic.audio`）：网址（还要 [network]）或用户选的音频。和音乐一次只放一个（ADR-0020）
  audio(5);

  const PluginPermission(this.since);

  /// 从第几版接口开始有（docs/plugins/README.md「接口版本」）
  final int since;
}

/// 插件说明：插件管理页里「这是个什么插件」。
///
/// 名字、图标、一句话说明还是用 [AppModule.title]、[AppModule.icon]、[AppModule.description]；
/// 它提供了什么（页面、首页小组件、命令……）由 [PluginFeatures.of] 从模块协议里自动列出来，不用手写。
@immutable
class PluginInfo {
  const PluginInfo({
    required this.kind,
    required this.version,
    this.author,
    this.permissions = const {},
  });

  /// 内置的原生插件：版本就是 App 的版本，作者是 App 自己
  static const PluginInfo builtIn = PluginInfo(
    kind: PluginKind.native,
    version: AppInfo.version,
  );

  final PluginKind kind;

  /// 版本号，比如 `0.2.0`
  final String version;

  /// 作者；为 null 时显示 App 的名字（内置插件）
  final String? author;

  /// 声明的权限（只有脚本插件有）
  final Set<PluginPermission> permissions;
}

/// 一个插件对外提供了什么：从 [AppModule] 的各个挂载点自动列出来，插件管理页的「提供的功能」用。
///
/// 只读取说明（名字、扩展名），不会初始化模块，也不会画小组件。
@immutable
class PluginFeatures {
  const PluginFeatures({
    required this.page,
    required this.homeWidgets,
    required this.commands,
    required this.search,
    required this.fileTypes,
    required this.settings,
    required this.shellAccessory,
  });

  /// 从模块协议里收集。[context] 用来取名字的文案（[AppModule.homeWidgets]、[AppModule.commands] 要它）
  factory PluginFeatures.of(AppModule module, BuildContext context) {
    final types = <String>{
      for (final h in module.fileHandlers) ...h.extensions,
    };
    return PluginFeatures(
      page: module.routes.isNotEmpty,
      homeWidgets: [for (final w in module.homeWidgets(context)) w.title],
      commands: [for (final c in module.commands(context)) c.title],
      search: module.searchable,
      // 「什么都能打开」的 `*` 排在最前面，其余按字母排
      fileTypes: [if (types.remove('*')) '*', ...types.toList()..sort()],
      settings: module.buildSettingsSection(context) != null,
      shellAccessory: module.shellAccessory != null,
    );
  }

  /// 有自己的页面（导航里有入口）
  final bool page;

  /// 首页小组件的名字
  final List<String> homeWidgets;

  /// 命令面板里的命令名字（不含外壳自动加的「打开 xx」）
  final List<String> commands;

  /// 能在命令面板里搜它的内容
  final bool search;

  /// 能打开的文件扩展名（小写不带点）；`*` 表示什么文件都能打开，有的话排在第一个
  final List<String> fileTypes;

  /// 在设置页里有自己的分区
  final bool settings;

  /// 有外壳挂件（比如音乐的迷你播放条）
  final bool shellAccessory;

  /// 什么都没提供
  bool get isEmpty =>
      !page &&
      homeWidgets.isEmpty &&
      commands.isEmpty &&
      !search &&
      fileTypes.isEmpty &&
      !settings &&
      !shellAccessory;
}
