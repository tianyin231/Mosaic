# 架构

## 1. 总览：外壳 + 模块

```
app/       外壳：负责组装一切，是唯一知道「都有哪些模块」的地方
  │
  ├──→ modules/*   功能模块：首页、设置、音乐、文件、视频、密码（2FA）……
  │        │
  └────────┴──→ core/ + design/   基础设施 + 设计系统（不知道任何具体模块）
```

做新功能 = 在 `modules/` 下新建一个文件夹 + 在 `app/module_list.dart` 里登记一行。外壳和其他模块都不用改。

**一切皆插件（ADR-0014，Phase 4 正在做）：** 上面的「模块」就是**原生插件**；另外还有**脚本插件**：
一个文件夹（`plugin.json` + `ui.rfwtxt` + `main.js`），放在 `<应用数据目录>/plugins/<id>/`，运行时由 App 解释执行
（界面：rfw + 我们的组件库；逻辑：QuickJS，只能通过 `mosaic` 接口调用 App，接口检查权限）。
脚本插件被包装成普通模块（`PluginModule`），和原生插件走同一套挂载点（第 4 节），在 App 里是同一个体系。
接口文档（插件格式、组件、JS 接口、权限、接口版本）在 `docs/plugins/`，宿主的代码在 `lib/app/plugins/`（第 6 节末尾、ADR-0015）。

## 2. 目录结构

```
lib/
  main.dart                 启动：初始化日志、存储、模块注册表，然后 runApp
  app/
    app.dart                根组件：主题、路由、全局快捷键
    commands/               命令面板（command_palette）、汇总命令（commands）、全局快捷键（global_shortcuts）
    plugins/                脚本插件的宿主（P4-2）：说明和界面的检查、存放、JS 引擎 engine/、运行实例、包装成模块、装 / 换 / 卸
    router.dart             把各个模块的路由组装进 go_router
    module_list.dart        内置模块清单（唯一 import 各个模块的地方）
    shell/                  外壳：app_shell（按宽度选布局）、side_nav（侧栏）、dock、branch_switcher（模块切换动画）、module_gate、
                            background_layer（背景图，模糊结果缓存）、toolbar_search（工具栏中间的搜索框）
    dev/                    开发用页面（组件预览）：只在调试版登记到 devToolsProvider，从设置「关于」打开
  core/
    module/                 AppModule 协议、ModuleRegistry、ModuleContext、各种注册表
    services/               公共服务：设置 settings/、媒体 media/（播放器和系统媒体控制，ADR-0009）、系统通知 notifications/（ADR-0019）、
                            加密 secure/（AES-GCM、PBKDF2、口令加密的备份格式、安全随机数、系统安全存储、加密文件，ADR-0022）、背景图……
    platform/               平台差异封装（唯一允许出现 Platform.isXxx 的地方）：设备形态 form_factor.dart、
                            系统判断 platform_info.dart、桌面窗口 window/（ADR-0006）、读音频的权限 audio_access.dart、
                            所有文件访问权限 storage_access.dart、常用位置和磁盘 file_places.dart、交给系统打开 file_launcher.dart（P3-3）、
                            放密码的剪贴板 secure_clipboard.dart（不进剪贴板历史，到时间只清自己那条，ADR-0023）、
                            读剪贴板里的截图 clipboard_image.dart（Windows，ADR-0024）、相机扫码 qr_camera.dart（安卓，camera 包，ADR-0024）
    log/                    日志
    dev/                    devToolsProvider：调试版登记的开发页面（模块不用 import app/ 也能打开）
    app_info.dart           App 名字和版本号（测试检查它和 pubspec.yaml 一致）
    utils/                  通用小工具；qr_reader.dart 从图片、截图里认二维码（zxing2，ADR-0024）
  design/
    tokens/                 颜色、字体、间距、圆角、阴影、动效、毛玻璃、布局断点
    theme/                  AppTheme（生成主题）、AppTokens（ThemeExtension）、外观设置
    components/             基础组件（GlassPanel、AppButton……，清单见 DESIGN.md 第 14 节）
    icons/                  AppIcons：Phosphor 图标常量（由 tools/dev/icons/ 生成）
  l10n/                     界面文案：app_zh.arb（全部文案）、l10n.dart（context.l10n 和 delegates）；生成的 app_localizations*.dart 不提交（ADR-0008）
  modules/
    home/                   首页（小组件墙），核心模块，不能关闭
    settings/               设置，核心模块，不能关闭
    music/                  音乐（docs/modules/music.md）：data/ 里是数据库（drift）、扫描器、读标签、播放器（队列 + 引擎）；domain/ 里是播放队列等纯逻辑
    files/                  文件（docs/modules/files.md）：data/ 读文件夹（后台 isolate）；domain/ 文件类型、排序、路径、最近和收藏的规则；收藏、最近、视图都存在设置里，不建数据库
    video/                  视频（Phase 5 做；以前的「即将推出」占位页 UI-1 拿掉了，现在还没有这个目录）
    authenticator/          密码和验证码（docs/modules/authenticator.md，ADR-0021；id 是历史原因，不改）：domain/ 里是 Base32、TOTP、
                            条目和保险库的数据格式（迁移）、验证链接、列表的排序和搜索；data/vault_store.dart 读写保险库；
                            ui/controllers/ 是保险库的状态（`vaultControllerProvider`，先改界面再存，存不进去时提醒）、
                            每秒的时钟、复制；ui/pages/ 列表、条目（详情 ↔ 编辑）、新建、最近删除、导入导出；ui/widgets/ 表单、验证码等；
                            data/backup_files.dart 选文件、另存为；domain/mosaic_backup.dart、vault_import.dart 备份格式和导入合并；
                            domain/quietkey.dart 栖钥的格式（读写）、browser_csv.dart 浏览器导出的密码 CSV、
                            import_formats.dart 认出要导入的是什么；访问密码（P6-9，ADR-0025）：domain/access_password.dart
                            校验值、ui/controllers/vault_lock.dart 什么时候锁、ui/widgets/vault_lock_gate.dart 每个页面外面的锁屏
assets/
  fonts/inter/              Inter 字体和它的许可证（OFL.txt）
  fonts/phosphor/           Phosphor 图标字体和许可证（ADR-0005）
test/                       目录结构和 lib/ 一一对应
docs/
windows/runner/window_effect.cpp   Windows 窗口材质（云母、亚克力、透明），Dart 通过 mosaic/window_effect 通道调用
windows/runner/secure_clipboard.cpp  Windows 安全剪贴板（不进剪贴板历史、云剪贴板），通道 mosaic/secure_clipboard（ADR-0023）
windows/runner/clipboard_image.cpp   读剪贴板里的位图（截图），通道 mosaic/clipboard_image（ADR-0024）
android/app/src/main/kotlin/com/mosaic/mosaic/SecureClipboard.kt  安卓安全剪贴板（标成敏感内容，回到 App 时再清），同一个通道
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
| `modules/A/` | `core/`、`design/`、`l10n/`、自己内部 | **其他模块**、`app/` |
| `design/` | `core/`、`l10n/` | `modules/`、`app/` |
| `core/` | 只用第三方包 | `design/`、`modules/`、`app/`、`l10n/`（core 不放界面文字） |
| `l10n/` | 只用第三方包 | 本项目别的目录 |

## 4. 模块协议（P1-4 已实现，代码在 `lib/core/module/`）

```dart
abstract class AppModule {
  /// 全局唯一：一个小写英文单词（可以带数字），定下来就永远不改。
  /// 数据目录、设置的命名空间、路由前缀、文案 key 前缀都依赖它。shell / app / core / design / common / l10n 是保留字
  String get id;

  String title(BuildContext context);   // 显示名，从文案文件里取：context.l10n.music_title
  String? description(BuildContext context) => null;  // 一句话说明（插件管理页里显示）
  PluginInfo get pluginInfo => PluginInfo.builtIn;     // 插件说明：原生 / 脚本、版本、作者、权限；原生插件用默认值
  IconData get icon;
  IconData get selectedIcon => icon;

  bool get canDisable => true;          // 核心模块（首页、设置）返回 false
  bool get enabledByDefault => true;    // 第一次安装时是否打开
  NavPin get navPin => NavPin.none;     // 导航里固定的位置：top（首页）/ bottom（设置），不参与排序

  /// 模块的页面。每条路由的路径必须是 '/$id' 或以 '/$id/' 开头
  List<RouteBase> get routes;

  /// 第一次真正用到时才调用（懒初始化）；调用前数据目录已经建好
  Future<void> init(ModuleContext context) async {}
  Future<void> dispose() async {}       // 被关掉或 App 退出时
}

/// 外壳交给模块的「工具箱」，页面和控制器用 ref.watch(moduleContextProvider('<id>')) 取
class ModuleContext {
  final String moduleId;
  final Directory dataDir;          // <应用数据目录>/modules/<id>/
  final ScopedSettings settings;    // 读写设置时自动加上 "<id>." 前缀
  final Logger log;                 // 名字是 module.<id>
}
```

**设置分区（P1-7 已实现）：** `Widget? buildSettingsSection(BuildContext context) => null;`
返回一个 `SettingsGroup`（design/components/settings_rows.dart），显示在设置页「插件」分组后面，只在模块打开着时显示。
打开设置页**不会初始化模块**，所以分区里只能读写设置（`moduleContextProvider('<id>').settings`）。

**插件说明（P4-1 已实现）：** `core/module/plugin_info.dart`。`PluginInfo`：种类（`PluginKind.native` / `script`）、版本、作者、权限（`PluginPermission`，只有脚本插件声明）。
`PluginFeatures.of(module, context)` 从上面这些挂载点**自动列出**它提供了什么（页面、小组件、命令、文件类型……），插件详情用；只读说明，不会初始化模块。

**首页小组件（P1-8 已实现）：** `List<HomeWidgetSpec> homeWidgets(BuildContext context) => const [];`
`HomeWidgetSpec`（core/module/home_widget.dart）：`id`、`title`、`size`（small 占 1 列 / wide 占 2 列）、`builder`、`needsInit`。
首页按模块在导航里的顺序排，宽的放不下时把后面窄的挪上来填空；`needsInit` 为 true 时首页先初始化模块（加载中 / 失败可重试），
画的时候抛异常只影响这一个小组件。卡片用 `HomeWidgetCard`（design/components）。

**命令和搜索（P1-9 已实现）：**
- `List<AppCommand> commands(BuildContext context)`：命令面板里的命令（名字、图标、关键词、可选快捷键、`run(context)`）。带快捷键的在整个 App 里都能用
  - P2-11 加了两个可选项：`shortcutInTextField`（默认 true；空格、Ctrl+← → 这种输入框自己要用的给 false，在输入框里按时让给输入框）、
    `shortcutEnabled(context)`（按键时再问一次现在要不要生效，比如空格只在音乐页面上播放暂停）。不生效时这个键接着往上传，交给输入框、按钮自己处理
    （外壳用 `Shortcuts` + 一个会「禁用」的 Action 实现，不用 CallbackShortcuts——它一匹配就把键吃掉）
- `SingleActivator? get openShortcut`：「打开 xx」这条命令的快捷键（设置是 Ctrl+, / ⌘,）。外壳自动给每个模块加「打开 xx」，模块不用自己加
- `bool get searchable` + `Future<List<SearchResult>> search(BuildContext context, String query)`：搜模块内容。面板先初始化模块再调用；停止输入 150ms 后才搜，过时的结果丢掉；每个模块最多显示 5 条。
  `context` 只用来取文案（P2-11 加的，结果右边的说明要用），要在第一个 await 之前取好
  - `SearchResult.actions`（P6-8）：除了「打开」以外的操作（`SearchAction`：名字、图标、可选快捷键、`run`），比如密码条目的「复制密码」（Ctrl+C）。
    电脑上选中的那一行右边出现小按钮、底下一行写着快捷键；手机上每行都有按钮。快捷键只对选中的那一行有效；搜索框里选中了文字时让给输入框（Ctrl+C 复制选中的字）
  - 命令的 `run(context)`、结果的 `open` / 操作没有 WidgetRef：要读 provider 用 `ProviderScope.containerOf(context, listen: false)`（密码模块的 `ui/vault_commands.dart`）
- 匹配规则 `core/utils/search_match.dart`：不分大小写、空格分开的每个词都要对上；名字开头 > 名字包含 > 关键词。暂时不支持拼音（用户决定），常用命令靠关键词
- 打开命令面板：Ctrl+K / ⌘K（`core/platform/shortcuts.dart`）、电脑工具栏中间的搜索框、手机首页的搜索按钮和下拉。
  模块里想打开它就发 `OpenCommandPaletteIntent`，外壳在最外层（`app/commands/global_shortcuts.dart`）处理，模块不用 import 外壳

**侧栏子项（P2-5 已实现）：** `List<NavChild> navChildren(BuildContext context) => const [];`
`NavChild`（core/module/nav_child.dart）：名字、图标、地址。只在**完整侧栏**里、这个模块是当前模块时，缩进显示在模块下面；
当前地址等于子项地址或在它下面时选中（这时模块那一行只变色、不画选中底色）。图标侧栏和手机上不显示，模块要在页面里自己放切换控件。

**外壳挂件（P2-9 已实现）：** `ShellAccessory? get shellAccessory => null;`
`ShellAccessory`（core/module/shell_accessory.dart）：`visible`（一个 provider，模块初始化好以后外壳才 watch 它）、`build(context, slot)`、`initEarly(ModuleContext)`（只读设置，决定启动后要不要在后台提前初始化模块）。
`slot` 是 `desktopBar`（电脑：内容区底部浮着的一条，挂件自己画玻璃）或 `dockRow`（手机：和 Dock 合成一块的那一行，玻璃由外壳画）。
外壳只显示第一个可见的挂件，并把它占的高度加进页面的 MediaQuery padding（页面用 SafeArea 就能避开）。
**外壳不会为了显示挂件去初始化模块**（用 `moduleIsReadyProvider` 判断，watch 它不会触发初始化）。
- 电脑布局的内容区（工具栏 + 页面 + 挂件）外面套了一个**内容区自己的导航栈**（`app/shell/shell_accessory_host.dart` 的 `ContentNavigator`）：从挂件里 `Navigator.of(context).push(...)` 推的页面只盖住内容区，侧栏还在（音乐的正在播放页、队列面板）。页面里的 `Navigator.of(context)` 拿到的还是各模块自己的导航栈。它最底下那一页故意用 `OverlayRoute`（不带遮罩），否则会把侧栏从读屏里挡掉
- 不在它下面的地方（命令的 `run(context)`、首页小组件）要往内容区推页面时，用 `ShellContent.navigatorOf(context)`（`core/module/shell_content.dart`，P2-11）：电脑布局是内容区的导航栈，手机布局（没有内容区导航栈）是最外层的

**文件处理器（P3-5 已实现）：** `List<FileHandler> get fileHandlers => const [];`
`FileHandler`（core/module/file_handler.dart）：`id`（`<模块id>.<名字>`）、`label(context)`（菜单里的「用音乐播放」）、`icon`、`extensions`（小写不带点；`*` 是什么都能打开）、`priority`（越大越优先）、`open(context, path)`（要初始化模块的自己做）。
`fileHandlersProvider` 汇总**打开着的模块**的处理器，`handlersFor(all, path)` 按优先级排好。
文件模块里点文件交给第一个，右键菜单把其余的列出来；文件模块自己的预览是 `*`、优先级 -100 的兜底。音乐注册音频（优先级 10）。
没有另做 FileOpener 服务：一个 provider + 一个函数就够了。

**以后的任务会继续给 AppModule 加可选能力**（都有默认实现，已有模块不用改）：ModuleContext 也许会加上 CommandBus。

**模块的生命周期：** 已注册（编译进 App）→ 已启用（用户开关，持久化保存）→ 已初始化（第一次进入它的页面，或首页小组件第一次需要它时）

| 代码 | 作用 |
|---|---|
| `ModuleRegistry`（`moduleRegistryProvider`） | 全部模块；创建时检查 id 格式、重复、路由前缀，写错了启动就报错 |
| `ModuleLayout`（`moduleLayoutProvider`） | 用户的顺序、开关和隐藏，存在 `shell.moduleOrder`、`shell.disabledModules`、`shell.hiddenModules`；新模块排最后，已删除的模块忽略，核心模块永远打开。**隐藏**（`setHidden`）是原生插件的「卸载」：隐藏的一定是关着的，恢复时一起打开，数据不动。插件管理页拖动排序用 `setOrder(layout.orderWith(看得见的))`：固定的和隐藏的留在原来的位置 |
| `enabledModulesProvider` | 打开着的模块，按用户顺序。导航、首页、命令面板从这里取 |
| `ModuleRuntime`（`moduleRuntimeProvider`） | 懒初始化（同时多次请求只初始化一次，失败可重试），模块被关掉时 dispose，App 退出时全部 dispose |
| `moduleReadyProvider(id)` | 页面显示前等模块初始化好（`app/shell/module_gate.dart` 用它）。**watch 它会触发初始化** |
| `moduleIsReadyProvider(id)` | 模块现在是不是已经初始化好了（`ModuleRuntime.changes` 一变就更新）；watch 它**不会**触发初始化，外壳挂件用它 |

- 禁用的模块：不出现在导航里、不初始化、它的路由重定向到首页、它的小组件和命令都不显示
- 「懒加载」指的是**运行时延迟初始化**，不是动态加载代码（原因见 ADR-0002）
- 启动时 `main.dart` 先准备好设置存储、数据目录、模块清单，再通过 ProviderScope 的 overrides 交给 App；测试用 `test/helpers/app_harness.dart` 的 `testAppOverrides()`

## 5. 模块之间怎么协作

| 场景 | 做法 |
|---|---|
| 在文件查看器里点一首歌 | files 调用 `ctx.files.open(file)`，注册表找到 music 注册的 FileHandler |
| 首页显示「正在播放」 | music 提供 HomeWidgetSpec，home 从注册表读出来渲染。home 并不认识 music |
| 命令面板 | 汇总所有已启用模块的 `commands` |
| 音乐和视频都要播放 | 播放引擎放在 `core/services/media`，两个模块都用它，而不是让 video 去 import music |

## 6. 路由与导航

- 用 go_router，路由由模块清单生成（`app/router.dart` 的 `routerProvider`）
- 每个模块的路由外面包一层 ShellRoute + `ModuleGate`：先初始化模块再显示页面；初始化失败显示「重试」
- 打开 `/`、被关掉的模块、不认识的地址都重定向到导航里的第一个模块（一般是首页；`redirect` + 开关变化时 `refreshListenable` 触发重新检查）
- 外壳用 `StatefulShellRoute`：每个有页面的模块（包括首页）各是一个分支（原生插件，`shellBranchIdsProvider` 决定顺序，**包括被关掉的模块**，这样分支编号不会变），切走再切回来页面状态不丢
- **脚本插件共用最后一个分支**（`scriptBranchId`，路由 `/:pluginId`）：分支数量在运行中不能变，变了要重建整个路由、丢掉所有页面的状态（ADR-0015）。分支里 `PluginPages` 给每个打开过的插件留一页；导航点脚本插件用 `context.go`，不用 `goBranch`
- 分支第一次被打开时才创建（所以模块也是那时才初始化）；被关掉的模块，它的分支页面直接销毁
- 导航入口（`navModulesProvider` / `shellDestinations`）= 固定在最上面的（首页）+ 打开着的模块（按用户顺序）+ 固定在最下面的（设置）；再点一次当前模块回到它的第一页
- 路由前缀统一是 `/<模块id>`，比如 `/music/album/:albumId`

**脚本插件的宿主（P4-2，`lib/app/plugins/`）：**

- 注册表会变：`moduleRegistryProvider` = `nativeModulesProvider`（编译进来的）+ `installedPluginsProvider`（装好的）。**路由、模块运行时不能 watch 它**（会重建，音乐会停、页面状态会丢），用到时再 `read`
- `installedPluginsProvider` 只管「现在有哪些」；装、换、卸、重启在 `pluginInstallerProvider`（要用模块运行时，放一起会循环依赖）
- 插件管理页（模块）不能 import `app/`，通过 `PluginManager`（core/module/plugin_manager.dart）用：`inspect` 只读和检查、不写任何东西 → 用户确认 → `install`；`uninstall(id, deleteData:)` 只能卸脚本插件；读不出来的在 `brokenPluginsProvider`（P4-3，ADR-0016）
- 一次装插件：检查（`PluginPackage.parse`）→ 写文件（先临时文件夹再换）→ 释放旧的 → 换掉模块对象 → `invalidate(moduleReadyProvider(id))`
- `PluginInstance`：rfw 的 `Runtime` + `JsEngine`。脚本只能通过 `_onMessage` 一个口子调用 App，权限都在那里检查。出错记在 `PluginStatus`，界面（`PluginView`）显示
- 调试日志（P4-5a）：`PluginLogBook`（`core/module/plugin_logs.dart`，`pluginLogBookProvider`）每个插件在内存里留最近 300 条，插件管理页（设置模块的 `PluginLogsPage`）读。`PluginModule` 给实例一个**独立的** Logger（`PluginLogSink`）：同时转给 App 日志和 `PluginLogBook`，所以正式版（App 日志只收警告以上）也记得到 `console.log`。`console` 在 prelude 里换成同步发消息的版本（引擎自带的晚一步才到，先后会乱）
- 开发模式（P4-5b，只在电脑上）：插件可以连接一个文件夹（`plugin_folders.dart`，存在设置 `shell.pluginFolders`，界面看 `pluginFoldersProvider`）。装的时候照常复制进 App；`PluginFolderWatcher`（App 第一帧之后启动）用 `Directory.watch` 盯着，变了等 300 毫秒再读：写错了、id 改了、**要了新权限**都不装，原因写进调试日志、弹一句（新权限要用户在详情里「重新导入」看过再装）；和装着的一样就不动；别的走 `PluginInstaller.install` 重新装上。「新建插件」从打包在 App 里的 `docs/plugins/template/`（pubspec 的 assets）生成，换上 id 和名字，装上并连接。卸载时先断开
- 用哪种导航按**窗口宽度**决定（断点见 DESIGN.md），不按平台决定

## 7. 数据存储

```
<应用数据目录>/                     path_provider: getApplicationSupportDirectory()
                                    Windows：%APPDATA%\com.mosaic\mosaic（调试版 mosaic-dev，ADR-0012）
  shell/
    background.png               用户选的背景图（缩小到最长边 1600 的副本，属于用户数据）
  modules/
    music/library.sqlite           drift 数据库（曲库缓存 + 收藏和歌单）
    music/covers/                  封面（从标签里取出来，按内容去重；属于缓存，可以删掉重建）
    music/playback.json            上次的播放队列和位置（只属于这台设备，不同步）
    authenticator/vault.bin        密码模块的保险库（加密的，ADR-0021）；旁边可能有 .bak（上一版）、.tmp（写到一半）、
                                   .broken、.unreadable-<时间>、.schema<N>（都是留着的旧文件）。安卓上不进系统备份
  flutter_secure_storage.dat       （Windows）系统安全存储，DPAPI 加密：密码模块的钥匙、访问密码的校验值（P6-9，ADR-0025）。安卓上在 Keystore + 几个 FlutterSecure*.xml
  plugins/<id>/                    脚本插件（plugin.json、ui.rfwtxt、main.js，ADR-0014）；插件存的数据在设置里（`<id>.data.*`），用户选给它的图片在 `modules/<id>/images/`（缩小的副本，ADR-0018）
  logs/
```

| 数据类型 | 存在哪 |
|---|---|
| 小而简单的设置 | shared_preferences，键名带模块前缀（`music.shuffle`、`shell.themeMode`） |
| 结构化数据 | drift（SQLite），**每个模块一个独立的数据库文件** |
| 敏感数据 | 随机生成的钥匙存在系统安全存储里，数据整个加密成一个文件（密码模块的 `vault.bin`，ADR-0021）；不进 shared_preferences、不进 drift |
| 缓存 | 模块目录下，可以随时删掉重建，不参与同步 |

数据设计规则见 ADR-0003（UUID 主键、UTC 时间、updated_at、软删除）。

## 8. 公共服务（计划）

| 服务 | 作用 | 阶段 |
|---|---|---|
| SettingsService | 带命名空间的键值设置（`core/services/settings/`） | P1 ✅ |
| ModuleRegistry / ModuleLayout / ModuleRuntime | 模块清单、启用状态、排序、懒初始化（`core/module/`） | P1 ✅ |
| AppPaths | 应用数据目录、每个模块的数据目录（`core/services/app_paths.dart`） | P1 ✅ |
| BackgroundImageStore | 用户的背景图：缩小到 1600 后存成 `shell/background.png`（`core/services/background_image.dart`） | P1 ✅ |
| 命令 / 搜索 | 模块通过 `AppModule.commands` / `search` 提供，外壳在 `app/commands/` 汇总；命令面板和全局快捷键 | P1 ✅ |
| 首页小组件 | 模块直接通过 `AppModule.homeWidgets` 提供，首页从 `enabledModulesProvider` 取，不需要单独的注册表 | P1 ✅ |
| fileHandlersProvider / handlersFor | 「用…打开」（`core/module/file_handler.dart`） | P3 ✅ |
| MediaPlayer | 播放器接口（`core/services/media/media_player.dart`）：打开本地文件、播放暂停跳转音量、状态流。模块用 `ref.read(mediaPlayerFactoryProvider)()` 自己创建、自己释放；实现是 media_kit（`media_kit_player.dart`），libmpv 在第一次创建时才加载 | P2 ✅ |
| AudioFocus | 音频焦点（`audio_focus.dart`，ADR-0011）：要出声前 `activate()`，监听 `events`（暂停 / 恢复 / 压低音量 / 拔耳机）。只有安卓有真实现（audio_session），其他平台什么都不做（`audioFocusProvider`，由 `MediaBackend.start()` 准备） | P2 ✅ |
| MediaSession | 系统媒体控制（`media_session.dart`）：`show` 正在放的内容、`update` 播放状态、监听 `commands`（通知栏、锁屏、媒体卡片、媒体键、耳机线控）。整个 App 一个（`mediaSessionProvider`），实现是 audio_service（`system_media_session.dart`）。两者都由 `MediaBackend.start()` 在 main.dart 里准备好（ADR-0009） | P2 ✅ |
| PlaybackCoordinator | 谁在播放（`core/services/media/playback_coordinator.dart`，ADR-0020）：**一次只放一个**，要出声先 `claim`（顺便申请音频焦点），原来在放的收到 `onYield` 暂停；`MediaSession`、`AudioFocus` 只交给拿着播放权的。音乐（`SystemMediaBridge`）、脚本插件（`app/plugins/plugin_audio.dart`）都经过它，以后的视频也要 | P4 ✅ |
| SystemNotifications | 系统通知（`core/services/notifications/`，ADR-0019）：马上弹、排到以后由系统弹（App 关着也会弹）、取消、点了哪条（`taps`）。实现是 flutter_local_notifications（`local_system_notifications.dart`），用到时才初始化；`systemNotificationsProvider` 在 main.dart 里覆盖。脚本插件经过 `app/plugins/plugin_notifications.dart`（编号、上限、关掉时取消） | P4 ✅ |
| 加密工具 | `core/services/secure/`（ADR-0022）：`aes_gcm.dart`（AES-256-GCM，「密文 + 标签」和 WebCrypto 一样，错了抛 `DecryptFailure`）、`pbkdf2.dart`、`password_seal.dart`（口令加密的备份格式，和栖钥一样；PBKDF2 在 `Isolate.run` 里算）、`secure_random.dart`。模块里不直接用加密包 | P6 ✅ |
| KeyStore / EncryptedFile | 也在 `core/services/secure/`（P6-3）：`key_store.dart` 系统安全存储里的钥匙（`SystemKeyStore` 用 flutter_secure_storage；测试用 `test/helpers/memory_key_store.dart`）；`encrypted_file.dart` 一把钥匙加密的文件（先写 .tmp 再换名、留 .bak、坏了用上一版、坏的正本不盖 .bak） | P6 ✅ |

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
| flutter_localizations / intl | 国际化（gen-l10n，ADR-0008） | P1 | 已用 |
| ~~phosphor_flutter~~ | 图标：和 Flutter 3.50 不兼容，改为自带 Phosphor 字体（ADR-0005） | P1 | 不用 |
| window_manager | 桌面窗口控制（0.5.x，不要升到 0.6+，原因见 ADR-0006） | P1 | 已用 |
| screen_retriever | 判断屏幕位置（恢复窗口位置时用） | P1 | 已用 |
| ~~flutter_acrylic~~ | 窗口材质：没人维护，改为自己写（ADR-0006） | P1 | 不用 |
| rfw | 脚本插件的界面（ADR-0014） | P4 | 已用 |
| jsf | 脚本插件的逻辑：QuickJS（ADR-0015；版本写死，Windows 用包里预编译的 dll） | P4 | 已用 |
| archive | 导入 zip 插件（ADR-0016；不用 `ZipDecoder`，只读目录） | P4 | 已用 |
| ~~flutter_js~~ | 脚本插件的逻辑：Windows 上拦不住死循环（ADR-0015） | P4 | 不用 |
| flutter_local_notifications | 系统通知，能排到以后（ADR-0019；安卓要开 desugaring，Windows 编一个 C++/WinRT 的 DLL） | P4 | 已用 |
| timezone | 给 flutter_local_notifications 传时间（只用 UTC，不打包时区数据库，ADR-0019） | P4 | 已用 |
| ~~awesome_notifications~~ | 系统通知：Windows 没实现（ADR-0019） | P4 | 不用 |
| hotkey_manager | 系统级全局快捷键（App 在后台也能用；现在的快捷键只在 App 窗口里有效） | 想法池 | 候选 |
| drift、drift_flutter、drift_dev、build_runner | 数据库（ADR-0004、ADR-0010；生成的 `*.g.dart` 提交进仓库） | P2 | 已用 |
| permission_handler | 安卓权限（读音频，ADR-0010） | P2 | 已用 |
| charset | GBK 解码（读老歌词，ADR-0010） | P2 | 已用 |
| media_kit、media_kit_libs_audio | 播放引擎（ADR-0009；视频模块换 media_kit_libs_video） | P2 | 已用 |
| ~~just_audio~~ | 播放引擎：Windows 上中文路径打不开（ADR-0009） | P2 | 不用 |
| audio_service、audio_service_win | 系统媒体控制（安卓、Windows；Windows 编译要加两个开关，见 ADR-0009） | P2 | 已用 |
| audio_session | 安卓的音频焦点：来电、别的 App 放声音、拔耳机时暂停，导航播报时压低音量（ADR-0011；本来就是 audio_service 的依赖，不增加体积） | P2 | 已用 |
| ~~smtc_windows~~ | Windows 系统媒体控制：久未更新、要 Rust（ADR-0009） | P2 | 不用 |
| audio_metadata_reader | 读取标签和封面（纯 Dart，ADR-0009） | P2 | 已用 |
| Inno Setup 6（不是 Dart 包） | 做 Windows 安装包，只装在用户的 Windows 上（ADR-0012，docs/RELEASE.md） | P2 | 已用 |
| file_picker | 选择文件和文件夹（P1 用来选背景图，ADR-0007） | P1 | 已用 |
| pdfrx | PDF 渲染（第一次编译时下载 PDFium，Linux 要装 clang，ADR-0013） | P3 | 已用 |
| val_highlight | 代码高亮（纯 Dart，ADR-0013） | P3 | 已用 |
| flutter_markdown_plus | 显示 Markdown（样式要自己传，ADR-0013） | P3 | 已用 |
| ~~re_highlight~~ | 代码高亮：大文件慢 100 倍以上（ADR-0013） | P3 | 不用 |
| flutter_secure_storage | 安全存储：密码模块的钥匙（^11.2.0，Windows 用 DPAPI，ADR-0022）。Windows 上会编一个用 ATL 的 C++ 插件；安卓上它的设置文件不进备份（`res/xml/`） | P6 | 已用 |
| local_auth | 系统验证：密码模块的 App 锁。2026-12-07 用户说先不做，P6-9 改成自己设的访问密码（ADR-0025），挪到想法池 | 以后 | 不用（现在） |
| zxing2 | 认二维码（纯 Dart，只在 `core/utils/qr_reader.dart` 里用；0.2.4 的中文毛病在那里补了，ADR-0024） | P6 | 已用 |
| camera | 手机相机扫码（官方包，安卓是 CameraX；只在 `core/platform/qr_camera.dart` 里用，ADR-0024）。没有 Windows 实现（不多编 C++）；它顺带声明的麦克风、写存储权限在安卓清单里去掉了 | P6 | 已用 |
| ~~mobile_scanner~~、~~flutter_zxing~~ | 扫二维码：ML Kit 会把使用数据发给谷歌、没有 Windows；刚发的大版本、依赖多、编译时现编 C++（ADR-0024） | P6 | 不用 |
| cryptography | AES-256-GCM（只用纯 Dart 的 `DartAesGcm`，ADR-0022） | P6 | 已用 |
| crypto | HMAC（TOTP）、PBKDF2 自己用它串（比 cryptography 自带的快一倍，ADR-0022）；原来就是间接依赖 | P6 | 已用 |
| ~~pointycastle~~、~~webcrypto~~、~~cryptography_flutter~~ | 加密：太慢；要从源码编 BoringSSL、Windows 装 NASM；不支持 Windows（ADR-0022） | P6 | 不用 |
