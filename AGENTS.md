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

## 容易写错的地方（按需查阅，详见 `docs/GOTCHAS.md`）

为避免每轮会话加载 15 KB 历史坑位明细，新版本变化与平台踩坑（50 条）已迁移至 `docs/GOTCHAS.md`，发现新坑也补在那里；**改动下列领域前必先按需读取对应条目**：
- **Flutter 3.47/3.50 & UI/路由**：`material_ui`/`cupertino_ui` 独立包、`IconData final`、Riverpod 3 `Override`/`retry`、`go_router` 固定 key、`GlobalShortcuts`、`RenderBox`、`flutter_markdown_plus`
- **Windows / Android 构建与打包**：`kernel_blob.bin`、`MSVC ATL`、VS 2026 `STL1011`、`Runner.rc` 数据目录、`compileSdk 37`、R8、`--target-platform android-arm64`、`--no-tree-shake-icons`
- **插件 / 加密 / 通知 / 媒体 / 相机与测试**：`jsf 1.2.1`、`rfw` 重名组件、`ZipDecoder` 安全、`flutter_local_notifications 23`、云母材质恢复、`PlaybackCoordinator`、`core/services/secure/`、`qr_reader`/`qr_camera`、`rootBundle(cache: false)`、`tester.runAsync`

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
bash tools/dev/screens.sh [关键词]   # 把各页面截成图（电脑/手机 × 浅色/深色 + 两种窄电脑窗口，带示例数据），存到 ~/.cache/mosaic-screens/，改界面时自己先看一遍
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
| `docs/GOTCHAS.md` | 版本变化与各子系统踩坑手册（改动 Flutter UI/构建/插件/原生能力/测试前按需查阅） |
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
