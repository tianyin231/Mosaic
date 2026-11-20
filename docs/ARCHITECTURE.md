# 架构

## 1. 总览：外壳 + 模块

```
app/       外壳：负责组装一切，是唯一知道「都有哪些模块」的地方
  │
  ├──→ modules/*   功能模块：首页、设置、音乐、文件、视频、2FA……
  │        │
  └────────┴──→ core/ + design/   基础设施 + 设计系统（不知道任何具体模块）
```

做新功能 = 在 `modules/` 下新建一个文件夹 + 在 `app/module_list.dart` 里登记一行。外壳和其他模块都不用改。

## 2. 目录结构

```
lib/
  main.dart                 启动：初始化日志、存储、模块注册表，然后 runApp
  app/
    app.dart                根组件：主题、路由
    router.dart             把各个模块的路由组装进 go_router
    module_list.dart        内置模块清单（唯一 import 各个模块的地方）
    shell/                  侧栏、Dock、标题栏、命令面板、外壳挂件的位置
    dev/                    开发用页面（组件预览），以后放进调试入口
  core/
    module/                 AppModule 协议、ModuleRegistry、ModuleContext、各种注册表
    services/               公共服务（设置、文件、媒体、安全存储……）
    platform/               平台差异封装（唯一允许出现 Platform.isXxx 的地方），比如设备形态 form_factor.dart
    log/                    日志
    utils/                  通用小工具
  design/
    tokens/                 颜色、字体、间距、圆角、阴影、动效、毛玻璃、布局断点
    theme/                  AppTheme（生成主题）、AppTokens（ThemeExtension）、外观设置
    components/             基础组件（GlassPanel、AppButton……，清单见 DESIGN.md 第 14 节）
    icons/                  AppIcons：Phosphor 图标常量（由 tools/dev/icons/ 生成）
  l10n/                     界面文案（ARB 文件）
  modules/
    home/                   首页（小组件墙），核心模块，不能关闭
    settings/               设置，核心模块，不能关闭
    music/                  音乐
    files/                  文件
    video/                  视频
    authenticator/          2FA
assets/
  fonts/inter/              Inter 字体和它的许可证（OFL.txt）
  fonts/phosphor/           Phosphor 图标字体和许可证（ADR-0005）
test/                       目录结构和 lib/ 一一对应
docs/
```

每个模块内部的结构：

```
modules/<id>/
  <id>_module.dart          模块入口，实现 AppModule。这是模块唯一对外暴露的文件
  domain/                   纯 Dart 的业务逻辑和模型（不 import Flutter），最好测试
  data/                     数据库表、文件读取、Repository 实现
  ui/
    pages/                  页面
    widgets/                模块内部用的组件
    controllers/            Riverpod 的 Notifier
```

调用方向：`ui → controllers → data(repository) → 数据源`。UI 不直接碰数据库或文件。

## 3. 依赖规则（由 `test/architecture_test.dart` 强制检查）

| 谁 | 可以 import | 不能 import |
|---|---|---|
| `app/` | 所有 | — |
| `modules/A/` | `core/`、`design/`、自己内部 | **其他模块**、`app/` |
| `design/` | `core/` | `modules/`、`app/` |
| `core/` | 只用第三方包 | `design/`、`modules/`、`app/` |

## 4. 模块协议（草图，P1-4 实现时以代码为准，并同步更新这里）

```dart
abstract class AppModule {
  /// 全局唯一，定下来就永远不改。数据目录、设置键、路由前缀都依赖它。
  String get id;

  String title(BuildContext context);   // 显示名（从 l10n 里取）
  IconData get icon;
  IconData get selectedIcon;

  /// 核心模块（首页、设置）返回 false，不能被关闭
  bool get canDisable => true;

  /// 模块的页面。路径必须以 '/$id' 开头
  List<RouteBase> get routes;

  /// 可以放到首页的小组件
  List<HomeWidgetSpec> get homeWidgets => const [];

  /// 进入命令面板和快捷键的命令
  List<AppCommand> get commands => const [];

  /// 能打开的文件类型（「用…打开」）
  List<FileHandler> get fileHandlers => const [];

  /// 给全局搜索提供结果（可选）
  SearchProvider? get searchProvider => null;

  /// 挂在外壳上的常驻组件，比如迷你播放条（可选）
  Widget? buildShellAccessory(BuildContext context) => null;

  /// 在设置页里显示的设置分区（可选）
  Widget? buildSettingsSection(BuildContext context) => null;

  /// 第一次真正用到时才调用（懒初始化）：打开数据库、恢复状态等
  Future<void> init(ModuleContext ctx) async {}
  Future<void> dispose() async {}
}

/// 外壳交给模块的「工具箱」
class ModuleContext {
  final String moduleId;
  final Directory dataDir;          // <应用数据目录>/modules/<id>/
  final ModuleSettings settings;    // 读写设置时自动加上 "<id>." 前缀
  final Logger log;
  final FileOpener files;           // 把文件交给能处理它的模块
  final CommandBus commands;        // 执行命令（包括别的模块注册的命令）
}
```

**模块的生命周期：** 已注册（编译进 App）→ 已启用（用户开关，持久化保存）→ 已初始化（第一次进入，或首页小组件第一次需要它时）

- 禁用的模块：不出现在导航里、不初始化、它的路由重定向到首页、它的小组件和命令都不显示
- 「懒加载」指的是**运行时延迟初始化**，不是动态加载代码（原因见 ADR-0002）

## 5. 模块之间怎么协作

| 场景 | 做法 |
|---|---|
| 在文件查看器里点一首歌 | files 调用 `ctx.files.open(file)`，注册表找到 music 注册的 FileHandler |
| 首页显示「正在播放」 | music 提供 HomeWidgetSpec，home 从注册表读出来渲染。home 并不认识 music |
| 命令面板 | 汇总所有已启用模块的 `commands` |
| 音乐和视频都要播放 | 播放引擎放在 `core/services/media`，两个模块都用它，而不是让 video 去 import music |

## 6. 路由与导航

- 用 go_router；外壳用 `StatefulShellRoute` 保住各模块的页面状态（切走再切回来，滚动位置不丢）
- 路由前缀统一是 `/<模块id>`，比如 `/music/album/:albumId`
- 用哪种导航按**窗口宽度**决定（断点见 DESIGN.md），不按平台决定

## 7. 数据存储

```
<应用数据目录>/                     path_provider: getApplicationSupportDirectory()
  shell/
    background.jpg               用户选的背景图（缩小后的副本，属于用户数据）
  modules/
    music/library.sqlite           drift 数据库
    music/covers/                  封面缩略图缓存（可以删掉重建）
    authenticator/vault.bin        加密文件
  logs/
```

| 数据类型 | 存在哪 |
|---|---|
| 小而简单的设置 | shared_preferences，键名带模块前缀（`music.shuffle`、`shell.themeMode`） |
| 结构化数据 | drift（SQLite），**每个模块一个独立的数据库文件** |
| 敏感数据 | 主密钥存 flutter_secure_storage，数据加密后写入磁盘 |
| 缓存 | 模块目录下，可以随时删掉重建，不参与同步 |

数据设计规则见 ADR-0003（UUID 主键、UTC 时间、updated_at、软删除）。

## 8. 公共服务（计划）

| 服务 | 作用 | 阶段 |
|---|---|---|
| SettingsService | 带命名空间的键值设置 | P1 |
| ModuleRegistry | 模块清单、启用状态、排序 | P1 |
| CommandRegistry / CommandBus | 汇总和执行命令 | P1 |
| HomeWidgetRegistry | 首页小组件 | P1 |
| SearchService | 汇总全局搜索结果 | P1 |
| FileHandlerRegistry / FileOpener | 「用…打开」 | P1 定协议，P3 用起来 |
| MediaEngine | 封装音视频播放引擎 | P2 |
| MediaSessionService | 系统媒体控制（通知栏、锁屏、媒体键） | P2 |
| SecureStore | 加密存储 | P5 |

## 9. 依赖清单

状态说明：**已用** = 已经写进 pubspec；**计划** = 已经决定，到对应阶段再加；**候选** = 到对应阶段先验证再决定。
加新包之前，先按 CONVENTIONS.md 第 8 节检查。

| 包 | 用途 | 阶段 | 状态 |
|---|---|---|---|
| flutter_riverpod | 状态管理 | P0 | 已用 |
| go_router | 路由 | P0 | 已用 |
| shared_preferences | 设置存储 | P0 | 已用 |
| path_provider | 应用目录 | P0 | 已用 |
| logging | 日志 | P0 | 已用 |
| uuid | 生成 ID（v7） | P0 | 已用 |
| flutter_localizations / intl | 国际化 | P1 | 计划 |
| ~~phosphor_flutter~~ | 图标：和 Flutter 3.50 不兼容，改为自带 Phosphor 字体（ADR-0005） | P1 | 不用 |
| window_manager | 桌面窗口控制 | P1 | 计划 |
| flutter_acrylic | Windows Mica/Acrylic、macOS vibrancy | P1 | 候选 |
| hotkey_manager | 全局快捷键 | P1/P2 | 候选 |
| drift、drift_flutter、drift_dev、build_runner | 数据库 | P2 | 计划 |
| media_kit 系列 / just_audio | 播放引擎 | P2 | 候选（P2-1 验证） |
| audio_service | 系统媒体控制（安卓、苹果） | P2 | 候选 |
| smtc_windows | Windows 系统媒体控制 | P2 | 候选 |
| audio_metadata_reader / metadata_god | 读取标签和封面 | P2 | 候选 |
| file_picker | 选择文件和文件夹（P1 用来选背景图） | P1 | 候选 |
| pdfrx | PDF 渲染 | P3 | 候选 |
| flutter_secure_storage | 安全存储 | P5 | 候选 |
| local_auth | 生物识别 | P5 | 候选 |
| mobile_scanner | 扫二维码 | P5 | 候选 |
| crypto / cryptography | HMAC、备份加密 | P5 | 候选 |
