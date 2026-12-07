# AGENTS.md — AI 协作入口

> 每个 AI 会话的入口文件。Claude Code 通过 `CLAUDE.md` 引用本文件，Codex 等工具会直接读取它。
> 这里只放「必须知道」的内容，细节在 `docs/` 里。**不要在这里写进度**，进度只写在 `docs/PROGRESS.md`。

## 项目是什么

一个 **macOS 风格的跨平台「模块化工具箱」App**：外面是一个精致的外壳，里面**一切皆插件**，可以自由开关、排序、安装（ADR-0014）。

- **原生插件**：Flutter 写、跟着 App 编译，是软件的基底，做重活（代码里叫「模块」，`lib/modules/<id>/`）：音乐播放器 ✅ → 文件查看器 ✅ → 密码与验证码（2FA，提前做，ADR-0021）→ 视频播放器 → ……
- **脚本插件**：`plugin.json` + `ui.rfwtxt`（rfw 界面）+ `main.js`（QuickJS），导入即用，给轻度开发者和 AI 写（Phase 4 插件系统）
- 两种插件在 App 里是同一个体系：同样的挂载点（页面、首页小组件、命令、搜索、文件处理器……）、同一个管理页。原生插件的能力逐步开放给脚本插件

关键词：**轻量、高级质感、流畅、模块化、可定制**。

- 平台：**Windows + Android 优先**，macOS + iOS 放在 Phase 7
- 技术：Flutter（stable）+ Dart 3，见 `docs/decisions/0001-flutter.md`
- 「一切皆模块」也是用户最在意的定制感：新的小工具**优先做成脚本插件**，只有要原生能力、要很高质感或涉及安全（密码、2FA）的才做原生插件
- 名称：**Mosaic**；Dart 包名 `mosaic`（import 写成 `package:mosaic/...`）；应用 ID `com.mosaic.mosaic`

## 每次会话开始（必做）

1. 读 `docs/PROGRESS.md`：当前阶段、上次做到哪、下一步做什么、有什么待决定的事
2. 读 `docs/ROADMAP.md` 里当前阶段的任务
3. 按需要再读：
   - 写代码前：`docs/CONVENTIONS.md`
   - 做界面：`docs/DESIGN.md`
   - 涉及结构、模块、数据：`docs/ARCHITECTURE.md`
   - 涉及某个模块：`docs/modules/<模块id>.md`
4. 先用一两句话跟用户确认「上次做到 X，这次准备做 Y」，再动手

## 铁律

1. **一次只做一个 ROADMAP 任务**（比如 P1-3）。做完、验证、记录之后，再开始下一个。
2. **模块之间不能互相 import。** 模块只能依赖 `core/`、`design/` 和 `l10n/`（界面文案）。模块之间要协作，就通过注册表（命令、文件处理器、首页小组件）或 `core/` 里的公共服务。脚本插件只能通过 `mosaic` 接口调用 App 的能力，每个接口都要检查权限；密码和 2FA 的数据永远不对脚本插件开放
3. **界面里不写死颜色、字号、间距、圆角、动画时长**，全部从 `design/` 的 tokens 里取；**界面文字也不写死**，放进 `lib/l10n/app_zh.arb`，用 `context.l10n.xxx`（CONVENTIONS 第 10 节）。
4. **不凭记忆写第三方库的 API。** 以 `pubspec.lock` 里锁定的版本为准，不确定就去查官方文档或源码。
5. **不擅自加依赖、不擅自改架构或技术选型。** 确实需要时，先向用户说明理由，用户同意后写 ADR（`docs/decisions/`）。
6. **数据库结构有变动，必须写迁移（migration）**，绝不能让用户已有的数据丢失。
7. **敏感数据（密码、2FA 密钥、口令）只能放在加密存储里**：不写进日志、不进普通数据库、不进剪贴板历史。密码模块（`authenticator`）不联网。
8. 不用 `print()`，统一用 `core/log` 里的日志工具。
9. 没做完的事不能只在代码里留个 TODO，必须写进 `docs/PROGRESS.md` 的「已知问题」。
10. **文档和代码一起改**：改了架构、规范或设计，就同时更新对应的文档。
11. **经常提交**：每完成一个能运行的小步骤就提交，不要攒一大堆。用户已授权 AI 直接提交；**推送到远程仓库要先问用户**。

## 容易写错的地方（新版本的变化，AI 的记忆里可能还是旧写法）

- **从 Flutter 3.47 开始，Material 和 Cupertino 都拆成了独立的包**：
  - Material：`import 'package:material_ui/material_ui.dart';`（**不要**写 `package:flutter/material.dart`）
  - Cupertino：`import 'package:cupertino_ui/cupertino_ui.dart';`（**不要**写 `package:flutter/cupertino.dart`）
  - 旧的写法已经弃用，`flutter analyze` 会报出来
  - `package:flutter/widgets.dart`、`foundation.dart`、`services.dart`、`physics.dart` 等仍然在 Flutter 本体里，照常使用
- **Flutter 3.50 里 `IconData` 是 `final class`**，不能被继承。继承了它的第三方图标包（比如 phosphor_flutter）会编译失败。图标用 `AppIcons`（ADR-0005）
- **Riverpod 3**：`Override` 类型不在 `flutter_riverpod.dart` 里，要 `import 'package:flutter_riverpod/misc.dart' show Override;`；`FutureProvider` 出错时默认会自动重试，不想重试要传 `retry: (_, _) => null`
- **flutter_test**：`containsSemantics` 已弃用，改用 `isSemantics`；不用 Scaffold 的页面要有 DefaultTextStyle（App 里由 `AppDefaults` 提供），否则文字是红字黄下划线
- **window_manager 不要升到 0.6+**：新版改用 nativeapi，会在每个平台（包括安卓、AI 端跑测试的 Linux）编译一整套 C++，AI 端测试会全部失败。原因和以后怎么升级见 ADR-0006
- **file_picker 13**：是静态方法 `FilePicker.pickFile(type: FileType.image)`（返回 `PlatformFile?`），再 `await file.readAsBytes()`。**不是**旧版的 `FilePicker.platform.pickFiles(withData: true)`（ADR-0007）
- **ReorderableList**：`onReorder` 已弃用，用 `onReorderItem`（新位置已经扣掉了被拿走的那一项，直接 `removeAt` 再 `insert`）
- **material_ui 自带 `GlobalMaterialLocalizations`**，和旧 `flutter_localizations` 里的同名类不是一个类型。MaterialApp 要用 `appLocalizationsDelegates`（`lib/l10n/l10n.dart`），**不要**用 gen-l10n 生成的 `AppLocalizations.localizationsDelegates`（ADR-0008）。测试里自己搭 MaterialApp 时也要传它，否则组件取文案会报错
- **Windows 正式版会混进调试版的 `kernel_blob.bin`**（100 多 MB）：各种模式共用 `build\flutter_assets`，`flutter build windows --release` 不会删掉调试版留下的这个文件。量体积、打包前先删 `build\flutter_assets`（`tools/perf/measure-baseline.ps1` 已经这样做）
- **gen-l10n 没有「合成包」了**：生成的代码在 `lib/l10n/app_localizations*.dart`（不提交），`import 'package:mosaic/l10n/l10n.dart';` 就行
- **flutter_test 里真的读写文件**（模块 init 写数据目录等）在假时钟下不会自己完成，页面会一直停在「加载中」：用 `tester.runAsync` 放行（见 CONVENTIONS 第 6 节）
- **VS 2026（MSVC 14.52）编译用了 C++/WinRT 的老插件会报 STL1011**（弃用的 `<experimental/coroutine>`），中文系统上还可能报 C4819。已经在 `windows/CMakeLists.txt` 里加了开关绕过（ADR-0009），别删
- **`windows/runner/Runner.rc` 里的 `CompanyName`、`ProductName` 不能改**：Windows 上的数据目录就是 `%APPDATA%\<CompanyName>\<ProductName>`（path_provider、shared_preferences 都按它找），改了日常版就找不到原来的曲库、设置、歌单。调试版的 ProductName 是 `mosaic-dev`（按 `_DEBUG`，ADR-0012）
- **开发版和日常版是两个 App**：安卓 debug / profile 的 ID 是 `com.mosaic.mosaic.dev`（「Mosaic Dev」），正式版是 `com.mosaic.mosaic`；Windows 调试版数据在 `mosaic-dev`。脚本里按 ID 操作手机（force-stop、meminfo）时要分清（ADR-0012）
- **安卓：不要在 `buildTypes` 里给 `profile` 加 `applicationIdSuffix`**：Flutter 会把 App 的 profile 构建类型原样抄给每个插件（库），库不允许有这个属性，编译直接失败。开发版的 ID 用 `androidComponents.onVariants` 设（`android/app/build.gradle.kts`）
- **`android/key.properties` 按 UTF-8 读、写时不要 BOM**：签名文件路径里可能有中文。Java 默认按 ISO-8859-1 读 properties，中文会坏
- **安卓正式版会做 R8 代码压缩，调试版和 profile 版不会**：用 JNI、反射的安卓插件可能只在正式版崩。新加这类插件时在 `android/app/proguard-rules.pro` 里加保留规则，并在正式版上实测（ADR-0012）
- **编 APK 统一用 `--target-platform android-arm64`，不要 `--split-per-abi`**：拆分的 APK 版本编号会加 2000，和正常编的混着装会变成「降级」装不上。`build.gradle.kts` 里 `abiFilters` 只留 arm64-v8a（否则插件的原生库三份都进 APK）；要用 x86_64 模拟器时临时加上
- **Windows 编译时的「Nuget.exe not found」红字**来自 permission_handler_windows，已经在 `windows/CMakeLists.txt` 里先替它准备好 nuget.exe 消掉了（ADR-0010），别删
- **file_picker 13 选文件夹**：`getDirectoryPath` 已弃用，用 `FilePicker.pickDirectory()`（返回 `Uri`）。电脑上是 `file:` 地址；**安卓上是 `content://` 地址**，音乐模块用 `folderPathFromUri` 转成 `/storage/...` 路径（有读音频的权限才能按路径读）
- **build_runner 2.17** 去掉了 `--delete-conflicting-outputs`（加了会警告），直接 `dart run build_runner build`
- **sqlite3 3.x（drift 用）第一次编译时从 GitHub 下载 SQLite**，下载失败会编译不过（ADR-0010 有办法）
- **go_router 的 `NoTransitionPage` / 自定义的 `CustomTransitionPage` 不会在被盖住时让开**：我们的页面没有底色，详情页推进来时两层内容会叠在一起（P2-5 专辑网格就踩了）。同一个模块里几个「视图」切换不想要推入动画时，用**同一个 `MaterialPage`（固定 key）**，只换内容（见 `music_module.dart`）
- **安卓 compileSdk 固定成 37**（`android/app/build.gradle.kts`）：permission_handler_android 14 要求，Flutter 3.50 默认的 36 会编译失败（ADR-0010）。以后有插件要求更高时再往上调
- **Flutter 3.50 的 widgets 里有 `RepeatMode`**（`RepeatingAnimationBuilder` 用的），自己的类型别再叫这个名字，会和 `package:flutter/widgets.dart` 撞名（音乐的循环方式因此叫 `LoopMode`）
- **嵌套的 Navigator**：要套 `HeroControllerScope.none`（不然和外层共用 HeroController 会报错）；它里面每个 PageRoute 的遮罩会把同一读屏边界里先画的东西（比如旁边的侧栏）挡掉，套 `Semantics(container: true)` 又会在某些页面触发 Flutter 断言。做法见 `app/shell/shell_accessory_host.dart`（最底下一页用 OverlayRoute）
- **全局快捷键会抢输入框的键**：`GlobalShortcuts` 在 MaterialApp.builder 里，比 Flutter 自带的文字编辑快捷键（Ctrl+←、空格打字……）更靠近焦点，一匹配就先拿走。和打字冲突的命令快捷键要给 `shortcutInTextField: false`（外壳用会「禁用」的 Action 让键继续往上传；`CallbackShortcuts` 做不到）
- **自己写 RenderBox 时，给子节点「定死」的约束（tight）会让它变成独立排版的边界**：子节点后来变高，父节点不会重新量。首页的 `EqualHeightRow` 第二遍排版因此改成「至少这么高」（P2-11 发现）
- 界面测试里直接 `await player.playList(...)`（连 `tester.runAsync` 里也是）会卡住不返回；通过点界面上的按钮触发就没问题（P2-11，原因没查清）
- **flutter_markdown_plus 用的是旧的 `package:flutter/material.dart`**，和我们的 material_ui 是两份不同的 Material：它取不到我们的主题，样式要显式传 `MarkdownStyleSheet`（由设计 token 生成，ADR-0013）
- **pdfrx 第一次编译时从 GitHub 下载 PDFium，还要编译一小段 C 代码**：Linux 上只认 clang（AI 环境已装），没有 clang 测试跑不起来（ADR-0013）
- **改了模块开关 / 隐藏，不要在同一帧里又返回页面**：开关变化会让 go_router 刷新，它会拿「返回之前」的地址重新解析，把刚退出的页面又推回来（P4-1 的插件详情踩了，改成留在原页面）
- **编正式版要加 `--no-tree-shake-icons`**（`flutter build windows --release`、`flutter build apk --release`）：rfw 在运行时生成图标，不加会报「Avoid non-constant invocations of IconData」编译失败（ADR-0014）。`tools/release/`、`tools/perf/` 的脚本已经加了；debug、profile 不受影响
- **rfw 按 import 的先后找组件**：两个库里有同名的组件时，先 import 的那个赢。我们的组件和 rfw 自带的重名（比如 `Icon`）时，要从自带的库里去掉（`docs/plugins/ui.md`）
- **脚本插件的 JS 引擎是 jsf，版本写死 1.2.1**（ADR-0015）：不要换回 flutter_js（它的 Windows DLL 没有打断接口，插件写个死循环整个 App 就卡死）。只有 `jsf_engine.dart` 能 import 它
- **archive 包不要用 `ZipDecoder` 读来路不明的 zip**：它解析时就把「符号链接」条目整个解压，几百 KB 的压缩包能吃掉几百 MB 内存。只读目录、自己挑文件（`plugin_zip.dart`，ADR-0016）
- **排队的 Future**（`_queue = result.then(..., onError: ...)`）：后面那个 `onError` 算「接住了」，前面的错误就不会再报出来，一定要在里面记日志（P4-2 的安装器因此一开始装插件悄悄失败）
- **flutter_local_notifications 23**（ADR-0019）：`initialize`、`show`、`zonedSchedule`、`cancel` 的参数**全是命名参数**（`show(id: …, title: …)`，不是旧版的位置参数）；`zonedSchedule` 必须传 `androidScheduleMode`。安卓要开 core library desugaring（`build.gradle.kts`，别删）；通知栏小图标 `ic_stat_mosaic` 靠 `res/raw/keep.xml` 才不会被正式版删掉。`LocalSystemNotifications` 里 Windows 的 AUMID、GUID **不能改**。Windows 编译要 VS 的 **C++ ATL 组件**（它 `#include <atlbase.h>`），「使用 C++ 的桌面开发」默认不带，没装报 C1083；**要装「最新 MSVC」、不带版本号的那个**（ID `Microsoft.VisualStudio.Component.VC.ATL`），带 v143 / 14.44 的是给旧编译器的，装了没用（docs/SETUP.md 第 3 步）
- **安卓通知编号和音乐的媒体通知共用一个范围**：自己发通知时用 `SystemNotifications.firstFreeId`（100000）以上的编号，不然会把通知栏的播放控制顶掉
- **Windows 上初始化系统通知之后，窗口的系统材质（云母 / 亚克力）会丢掉**，透明的地方露出黑底、浅色界面像蒙了一层深色（原因没查清）。`app/app.dart` 在 `SystemNotifications.initialized` 之后重新设一遍材质（`_refreshMaterial`），别删；以后别的「会卡住界面线程的原生初始化」出现同样的现象，也这样处理（ADR-0019）
- **要出声的新代码（视频模块、插件……）不要直接用 `mediaSessionProvider` / `audioFocusProvider`**：经过 `PlaybackCoordinator`（实现 `PlaybackClient`，出声前 `claim`），不然会和音乐、插件抢通知栏和耳机键（ADR-0020）
- **widget 测试里读打包的文件（`rootBundle.loadString`）要传 `cache: false`**：默认会把 Future 缓存起来，下一个测试再拿到的是上一个测试假时钟里的 Future，`await` 永远等不到（只单独跑一个测试时不出现，P4-5b 的「新建插件」踩了）
- **加密只用 `core/services/secure/` 里的**（ADR-0022）：AES-GCM 是 `cryptography` 的 `DartAesGcm`（用 `encryptSync` / `decryptSync`，输出拼成「密文 + 16 字节标签」才和栖钥、WebCrypto 一样）；PBKDF2 是自己用 `crypto` 的 HMAC 串的（比 `cryptography` 自带的快一倍），60 万次要一两秒，经过 `password_seal.dart` 放进 `Isolate.run`。`crypto` 的 `sha1`、`sha256`、`sha512` 和 `OtpAlgorithm` 的枚举值同名，枚举里写 `sha1` 指的是枚举值
- **测试里没有系统安全存储**（`flutter_secure_storage` 是原生插件）：用 `test/helpers/memory_key_store.dart`，密码模块用 `AuthenticatorModule(keyStore: …)` 传进去。它的 Windows 部分会编一段用 ATL 的 C++（和通知插件一样要 VS 的 ATL 组件）。安卓上它的几个设置文件和 `modules/authenticator/` 在 `res/xml/` 的两个备份规则里排除了，**两个文件要一起改**（ADR-0022）
- **flutter_test 的 `find.byTooltip` 找不到我们的提示**：它只认旧 `package:flutter/material.dart` 里的 `Tooltip`，和 material_ui 的不是一个类型。图标按钮用 `find.bySemanticsLabel` 找（CONVENTIONS 第 6 节）
- **testWidgets 里调一个没设替身（mock）的 MethodChannel 会一直等**：消息发给测试引擎，回复不在假时钟里，`await` 永远回不来（测试 10 分钟超时）。要测「原生代码没编进来」，就让替身抛 `MissingPluginException`（`test/core/platform/secure_clipboard_test.dart`）
- **安卓自己的原生通道在 `MainActivity.configureFlutterEngine` 里接**：引擎是 audio_service 缓存的（`AudioServiceActivity`），界面重建时会再调一次，引擎却还是原来那个。要跨界面重建保留的状态（比如安全剪贴板没清的记号）放在整个进程共用的对象里，不要放在 Activity 上（ADR-0023）
- **认二维码只用 `core/utils/qr_reader.dart`，不要直接用 zxing2**：zxing2 0.2.4 拿有符号的字节解码，二维码里的中文全变成 `�`，`qr_reader.dart` 里补了（ADR-0024）。它的编码器默认按 Latin-1 编，测试里要编中文得传 `EncodeHintType.characterSet`
- **相机只经过 `core/platform/qr_camera.dart`**（ADR-0024）：camera 包不管前后台，切到后台要自己关、回来再开；它的安卓插件声明了麦克风（`RECORD_AUDIO`）和写存储权限，我们在 `AndroidManifest.xml` 里 `tools:node="remove"` 去掉了，以后真要录音的功能要把那两行拿掉
- **widget 测试里，被测代码 `await` 一个广播流订阅的 `cancel()` 会卡住**：它返回的是一个早就完成的、属于根 zone 的 Future，后面的代码排在假时钟管不到的地方，`pump` 推不动（P6-7b 的「关相机」踩了）。不需要等的就 `unawaited(sub.cancel())`
- 发现新的「版本变化导致的坑」，就补充到这里

## 每次会话结束（必做）

1. `dart format lib test` → `bash tools/dev/check.sh` 全部通过（格式、`flutter analyze` 0 个问题、`flutter test`）
   （当前环境运行不了 Flutter 时，要明确告诉用户哪些地方没有验证）
2. 列出**需要用户在 Windows 或手机上亲自确认**的地方（AI 看不到真机效果）
3. 更新 `docs/PROGRESS.md`：做了什么、没做完什么、遇到了什么问题、下一步做什么
4. 在 `docs/ROADMAP.md` 里勾选完成的任务
5. 有新的技术决定，就写一份 ADR
6. 提交 git：格式严格按 `docs/CONVENTIONS.md` 第 11 节（`tools/git-hooks/commit-msg` 钩子会自动拦截格式不对的提交）

## 和用户沟通

- **用中文。** 用户会一点编程，但主要靠 AI 写代码：解释要通俗，用到术语时顺手解释一下。
- 需要用户自己动手时（装软件、在手机上测试、在 Windows 终端里跑命令），给出**完整、照着做就行**的步骤。
- 需要用户拍板的事（命名、取舍、体验偏好），**给出推荐选项和理由**，不要只抛一个问题。

## 常用命令

**AI 在 Linux 上：不要直接在项目文件夹里运行 `flutter` 命令**（原因见 `docs/SETUP.md` 第二节），改用：

```bash
bash tools/dev/check.sh              # 格式检查 + flutter analyze + flutter test（在镜像目录里跑）
bash tools/dev/check.sh test/xxx     # 只跑指定的测试
bash tools/dev/pub.sh add <包名>     # 增删依赖：在镜像目录里跑，再把 pubspec.yaml / pubspec.lock 拷回项目
bash tools/dev/gen.sh                # drift 代码生成（改了表结构后）：生成的文件要提交（ADR-0010）
python3 tools/dev/plugin_docs/gen_all_in_one.py   # 改了 docs/plugins/ 下的文档或模板后，重新合成 all-in-one.md（有测试检查）
dart format lib test                 # 格式化可以直接在项目文件夹里跑
```

**用户在 Windows 上打包（步骤见 `docs/RELEASE.md`）：**

```powershell
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-windows.ps1   # Windows 安装包
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-android.ps1   # 安卓 APK（先要有签名文件）
```

**用户在 Windows 上测性能（每个阶段结束时）：**

```powershell
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\perf\measure-baseline.ps1
```

**用户在 Windows 上：**

```bash
flutter pub get                    # 安装/更新依赖（切换环境后先跑一次）
flutter run -d windows             # 在 Windows 上运行
flutter devices                    # 列出设备（安卓手机需要打开 USB 调试）
flutter run -d <设备id>            # 在指定设备上运行
flutter run --profile -d windows   # 性能模式运行（测流畅度用）
flutter analyze                    # 静态检查，必须 0 个问题
flutter test                       # 运行全部测试
dart format .                      # 格式化代码
# 生成的数据库代码已经提交，Windows 上不用跑 build_runner
```

## 文档地图

| 文件 | 内容 |
|---|---|
| `docs/PROGRESS.md` | **当前进度、下一步、待决定事项、会话日志** |
| `docs/ROADMAP.md` | 分阶段任务清单（每个任务有编号，如 P2-4） |
| `docs/ARCHITECTURE.md` | 架构、目录结构、模块协议、数据存储、依赖清单 |
| `docs/CONVENTIONS.md` | 代码规范、测试、依赖引入规则、Git 规范 |
| `docs/DESIGN.md` | 设计系统：颜色、字体、间距、圆角、材质、动效、断点 |
| `docs/decisions/` | 技术决定记录（ADR），说明「为什么这么选」 |
| `docs/modules/` | 每个模块的需求和设计说明（模板：`_TEMPLATE.md`） |
| `docs/plugins/` | 脚本插件的接口文档：插件格式、组件、JS 接口、权限、接口版本；模板 `template/`、给 AI 的说明 `for-ai.md`（合成的 `all-in-one.md`） |
| `docs/SETUP.md` | 开发环境搭建步骤（Windows / Linux / Mac） |
| `docs/RELEASE.md` | 打包和安装：Windows 安装包、安卓签名和 APK、版本号 |

## 开发环境

- 用户设备：Windows 电脑、Mac、安卓手机、iPhone
- **Flutter 3.50.0 / Dart 3.14.0**，所有环境必须是同一个版本（搭建步骤见 `docs/SETUP.md`）
- AI 会话运行在 Linux 环境里，项目路径是 `/e/codexwork/new`，和 Windows 上的 `E:\codexwork\new` 是同一个文件夹（已确认）
- Windows 和 Android 的构建、运行都在 Windows 上进行；macOS 和 iOS 在 Mac 上进行（Phase 7）
- Windows 端：Flutter 装在 `E:\flutter\flutter`，Android SDK 在 `E:\Android_Studio_sdk`（已装命令行工具和 API 36）
- AI 端看不到 Windows，也没法调用 Windows 的命令。要确认 Windows 上的情况，可以查项目里留下的记录：`.dart_tool/package_config.json` 里的 `flutterRoot`、`android/local.properties`、`windows/flutter/ephemeral/`、`build/windows/`
- **`.dart_tool/`、`build/`、`android/local.properties`、`android/key.properties`（安卓签名密码）只归 Windows 使用，AI 不要读 `key.properties`。** AI 端通过 `tools/dev/` 下的脚本，在镜像目录 `~/.cache/mosaic-mirror` 里检查和测试，不去改动它们
- AI 改了依赖（pubspec）之后，要提醒用户：在 Windows 上运行之前，先跑一次 `flutter pub get`
- 换行符统一用 LF（由 `.gitattributes` 保证），`.bat` 和 `.cmd` 文件除外
