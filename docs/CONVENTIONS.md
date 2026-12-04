# 开发规范

## 1. 代码风格

- 用 `dart format` 格式化；`flutter analyze` 必须 0 个问题
- lint 规则：`flutter_lints`，再加上这些（写在 `analysis_options.yaml` 里）：
  `avoid_print`、`always_use_package_imports`、`prefer_const_constructors`、`prefer_const_declarations`、
  `prefer_final_locals`、`always_declare_return_types`、`unawaited_futures`、`cancel_subscriptions`、`close_sinks`
- 标识符用英文，注释可以用中文。公开的类和方法写 `///` 文档注释，说明「做什么、为什么」
- 单个文件尽量不超过 300 行，单个 `build` 方法尽量不超过 80 行，超了就拆
- **Windows 原生代码（`windows/runner/` 下的 C++）只能用 ASCII 字符，注释用英文**：编译选项是 `/W4 /WX`（警告当错误），又没开 UTF-8，中文注释在中文 Windows 上可能直接编译失败。AI 端编译不了 C++，改完要请用户在 Windows 上编译验证
- 能加 `const` 的都加；优先用 `StatelessWidget` 或 `ConsumerWidget`
- **不要按状态决定「包不包一层」**（`visible ? Wrapper(child: child) : child`）：多一层、少一层，Flutter 会把里面的东西整个拆掉重建，输入框的焦点、输入法连接、滚动位置、动画都会丢。一直包着同一层，只改它的参数（比如 `CustomPaint` 的 painter 给 null）。2026-12-04 的「输入框要点两下才能打字」就是 `FocusRing` 这样写造成的。例外：`Opacity` 在不透明度 1 时也多一个图层，按钮这种到处都有的东西，切换时重建没关系就照旧按需包（`DisabledFade`）

## 2. 命名

| 对象 | 规则 | 例子 |
|---|---|---|
| 文件 | snake_case | `now_playing_page.dart` |
| 类 | PascalCase | `NowPlayingPage` |
| 变量、方法 | camelCase | `currentTrack` |
| Provider | xxxProvider | `playerControllerProvider` |
| Notifier | XxxController | `PlayerController` |
| 模块 id | 一个小写英文单词，**定下来就永远不改** | `music`、`files`、`video`、`authenticator` |
| 设置键 | `<模块id>.<键>` | `music.shuffle`、`shell.themeMode` |
| 路由 | `/<模块id>/...` | `/music/album/:albumId` |
| 文案 key | `<模块id>_<名称>` | `music_playAll` |

## 3. 状态管理（Riverpod）

- 用 `flutter_riverpod`（版本以 `pubspec.lock` 为准）。**手写** `Notifier` / `AsyncNotifier`，不用 riverpod_generator 代码生成
- 页面级的状态用 autoDispose（离开页面自动释放）；全局状态（播放器、设置）常驻
- 异步状态用 `AsyncValue` 渲染「加载中、出错、有数据」三种状态，**每种都要有界面**
- 不在 `build()` 里发请求或者做重活

## 4. 性能

- 长列表一律用 `ListView.builder` 或 `SliverList`（懒构建）；列表项高度固定时设置 `itemExtent`
- 重活放进后台 isolate（`Isolate.run`）：扫描文件夹、解析标签、生成缩略图、解析大文件
- 图片按显示尺寸解码（`cacheWidth`/`cacheHeight` 或 `ResizeImage`）；封面缩略图缓存到磁盘
- 动画用 `FadeTransition`、`ScaleTransition` 这类 Transition 组件，不要用 `Opacity` 加 `setState` 逐帧重建
- 频繁变化的部分（进度条、歌词）用 `RepaintBoundary` 隔离；进度这类高频状态用 `ValueListenable` 或 `select`，避免整页重建
- 毛玻璃的使用规则见 DESIGN.md（同一屏最多 2 层）
- 性能问题用 `flutter run --profile` 加 DevTools 定位，不靠猜
- **性能基线**：每个阶段结束时在 Windows 上跑一次 `tools/perf/measure-baseline.ps1`（冷启动、安装包体积、空闲内存，手机连着会一起测），结果记进 PROGRESS 的「性能基线」表，和上一次比。
  冷启动 = 引擎启动到第一帧画出来（`flutter run --profile --trace-startup`，不含系统创建进程的时间），取 3 次的中间值
- **看掉帧**：`flutter run --profile` 后在终端里按 `P` 打开性能浮层，上下两条图（界面线程、绘制线程）的竖条不超过横线就是不掉帧

## 5. 错误处理与日志

- 用 `core/log` 的日志工具（基于 `logging` 包），分 debug、info、warning、error 四级；不用 `print`
- **不准写空的 catch。** 捕获的异常要么处理掉（给用户能看懂的提示），要么记下日志后继续往上抛
- 给用户看的错误信息要说人话，并且告诉用户下一步能做什么（比如「无法读取文件夹，请检查权限」，旁边放一个「去授权」按钮）
- 日志里不能出现敏感数据（2FA 密钥、口令、验证码）

## 6. 测试

- `domain/` 里的纯逻辑必须有单元测试，比如 TOTP 算法、LRC 歌词解析、排序和搜索、数据库迁移
- 关键组件写 widget 测试
- 修 bug 时，能写回归测试就写
- 架构守卫测试（`test/architecture_test.dart`）必须一直通过
- widget 测试用的是假时钟：**真的读写文件**（模块 init、读数据目录）不会自己完成，要用 `tester.runAsync` 放行，每一步读写放行一轮（用 `test/helpers/io_harness.dart` 的 `settleIo`）
- **不要在 `tester.runAsync` 里 `await` 会用到「测试开始时就创建好的 Future」的代码**（比如 `PlaybackStore` 的保存队列）：那个 Future 属于假时钟，它后面的步骤要等 pump 才会执行，而 runAsync 里没人 pump，会一直卡住（测试看起来像死循环）。改成在外面 `unawaited(...)` 发起，再交替 `runAsync(短暂等待)` 和 `pump()`（例子：`test/modules/music/ui/playback_ui_test.dart` 的 `letIoRun`）
- 用到播放器或系统媒体控制的测试：覆盖 `mediaPlayerFactoryProvider` 和 `mediaSessionProvider`，用 `test/helpers/fake_media.dart` 里不出声的 `FakeMediaPlayer` / `FakeMediaSession`（AI 端没有 libmpv）
- 用到脚本插件引擎的测试：`skip: skipWithoutJsEngine`（`test/helpers/js_engine.dart`；AI 端由 check.sh 准备好库，Windows 上直接跑 `flutter test` 时没有库、自动跳过）。装插件有几十步文件读写，用 `settleManyIo`；步数、快慢说不准的（插件里选图片、联网……）用 `waitFor` 等到界面上出现，不要靠加轮数
- 新建文件前先看有没有同名的（P4-4b 覆盖过一次 `test/helpers/images.dart`）
- **长表单里打字、点按钮前先 `ensureVisible`**：在窗口外面的输入框 `enterText` 打的字会丢（不报错，只是没进去，P6-4a 踩了），按钮点不到会只打一行警告。写个小助手统一先滚过去（例子：`test/modules/authenticator/ui/vault_ui_test.dart` 的 `type`、`tapFinder`）
- **输入框的测试要照真人的操作点一下再打字**（`tester.tap` → `tester.testTextInput.enterText`）：`tester.enterText` 会自己重新连上输入法，「点了打不了字」这类问题测不出来（例子：`test/design/components/text_field_test.dart`）
- 图标按钮按读屏文字找（`find.bySemanticsLabel`），**不要用 `find.byTooltip`**：它认的是旧 `package:flutter/material.dart` 的 `Tooltip`，我们的 `AppTooltip` 用的是 material_ui 的，找不到
- 测试文件的位置和 `lib/` 对应：`lib/modules/music/domain/lrc_parser.dart` → `test/modules/music/domain/lrc_parser_test.dart`

## 7. 平台差异

- `Platform.isXxx` 只能出现在 `core/platform/` 里，其他地方都调用 `core/platform` 提供的接口
- 布局按窗口宽度决定（断点见 DESIGN.md），不按平台决定
- 桌面端必须支持：鼠标悬停状态、右键菜单、键盘快捷键（Windows 用 Ctrl，mac 用 ⌘）、拖放（适用的地方）
- 手机端必须支持：触感反馈、系统返回手势、安全区（刘海和手势条）、横竖屏（视频）

## 8. 引入新依赖的规则

加任何新包之前，先检查下面几点并告诉用户结果：

1. 支持 Windows 和 Android 吗？（最好四个平台都支持）
2. 还在维护吗？（近 12 个月有更新，issue 有人回应）
3. 许可证宽松吗？（MIT、BSD、Apache 等）
4. 对安装包体积影响多大？（尤其是带原生库的包）
5. 能不能自己写几十行代码搞定？能的话就别加

检查通过并且用户同意后：更新 ARCHITECTURE.md 的依赖清单；重要的依赖单独写一份 ADR。

## 9. 数据与迁移

- 遵守 ADR-0003：UUID 主键、UTC 时间、`updated_at`、软删除
- 每个模块用独立的数据库文件。改表结构时必须：升 `schemaVersion` + 写 migration + 写迁移测试
- drift 生成的代码（`*.g.dart`）、表结构快照（`drift_schemas/`）、迁移测试辅助（`test/drift/`）**都提交**（ADR-0010）。AI 端改了表结构后运行 `bash tools/dev/gen.sh`，它会在镜像目录里跑 build_runner 和 `drift_dev make-migrations`，再把生成的文件拷回来
- 数据库测试用内存数据库：`LibraryDatabase(NativeDatabase.memory())`（`package:drift/native.dart`）
- 分清两种数据：
  - **用户数据**（歌单、收藏、2FA 条目、设置）：绝对不能丢，以后要同步
  - **缓存**（曲库索引、缩略图）：可以删掉重建，不参与同步

## 10. 文案与国际化

- 界面文案不写死在代码里，统一放进 `lib/l10n/app_zh.arb`，代码里用 `context.l10n.xxx`（`lib/l10n/l10n.dart`）；先只做中文（ADR-0008）
- key 写成 `<前缀>_<名字>`：前缀是 `common`（大家共用的词）、`shell`（外壳）、`design`（设计组件）或模块 id，比如 `music_playAll`。测试会检查前缀
- 带参数的用 ARB 的占位符（`"打开{module}"`），不要在代码里拼字符串；数量用 `{count}` 加 `int` 类型
- 改了 ARB 后，`flutter pub get` / `flutter run` 会自动重新生成代码；生成的 `app_localizations*.dart` 不提交
- 纯 Dart 的 `domain/` 不碰文案：返回枚举或数字，在 UI 层换成文字（例子：`modules/home/domain/greeting.dart` + `ui/home_texts.dart`）
- 不用搬进 ARB 的：日志、给开发者看的异常和断言、调试版才有的开发页面、用户或模块的「内容」（歌名、文件名）
- 文案风格：简短、口语化；按钮用动词（写「添加文件夹」，不写「确定」）

## 11. Git 提交

### 什么时候提交

用户已授权 AI 直接提交，并且要求**经常提交**。

- 每完成一个 ROADMAP 任务，至少提交一次
- 任务比较大时，每完成一个能独立运行的小步骤就提交一次（比如「建好数据表」和「写好页面」分两次提交）
- 提交前必须：`dart format .`，`flutter analyze` 0 个问题，`flutter test` 通过。**不提交跑不起来的半成品**
- 一次提交只做一件事。改了三件不相干的事，就分三次提交
- **看检查的真实退出码再提交**：`check.sh | grep … && git commit` 这种写法，管道的结果是 `grep` / `head` 的，测试没过也会照样提交（P4-3 犯过）。后台跑全量检查时把退出码写进日志再看
- **按具体路径 `git add`**，不要整个文件夹加：用户测试时会在项目里留文件（比如 `docs/plugins/examples/*.zip`），别带进去（P4-4a 犯过）
- **测试要证明真的会失败**：安全、时序这类测试写完后，临时把代码改坏跑一次，看它是不是真的红（P4-3 有一条一开始是空转的）。改坏时别写 `if (false)`、`x || true` 这种：`flutter analyze` 报 dead_code，check.sh 在跑测试之前就停了（P6-2、P6-3 踩过），要用分析器看不出来的改法
- 每个阶段完成后打 tag：`phase-0`、`phase-1`……
- **推送到远程仓库（GitHub 等）之前要先问用户**
- 这些东西**不能提交**：`build/`、`.dart_tool/`，以及密钥和签名文件（`*.jks`、`*.keystore`、`key.properties`）

### 格式：约定式提交（Conventional Commits）

```
类型(范围): 说明                ← 标题，必填

为什么改、怎么改的、要注意什么    ← 正文，可选，和标题之间空一行

BREAKING CHANGE: ……             ← 脚注，可选，只在有不兼容改动时写
```

`tools/git-hooks/commit-msg` 钩子会自动检查标题，格式不对的提交会被拦下来。

### 类型（必填，全部小写）

| 类型 | 什么时候用 | 例子 |
|---|---|---|
| `feat` | 新功能，用户能感知到的新东西（包括新的界面效果） | `feat(music): 新增 LRC 歌词滚动` |
| `fix` | 修 bug（包括界面显示错误） | `fix(files): 修复中文文件名显示乱码` |
| `perf` | 性能优化 | `perf(music): 曲库列表改为懒加载` |
| `refactor` | 重构：代码结构变了，但功能和行为没变 | `refactor(core): 拆分模块注册表` |
| `style` | **只改代码格式**（缩进、空格、换行），完全不影响运行 | `style: 统一格式化代码` |
| `docs` | 只改文档 | `docs: 更新路线图进度` |
| `test` | 只加或改测试 | `test(music): 补充歌词解析测试` |
| `build` | 依赖和构建配置（pubspec、Gradle、平台工程文件） | `build(deps): 添加 go_router` |
| `ci` | 自动化流程配置 | `ci: 添加自动测试流程` |
| `chore` | 其他杂项（工具脚本、配置文件） | `chore: 添加提交信息检查钩子` |
| `revert` | 撤销之前的某次提交 | `revert: 撤销「feat(music): 新增均衡器」` |

> ⚠️ 注意：`style` **不是**「界面样式」。调了颜色、间距、动画这类界面视觉，要按性质用 `feat`（新效果）或 `fix`（显示有问题）。

### 范围（建议填）

写模块 id（`music`、`files`、`video`、`authenticator`、`home`、`settings`），或者 `shell`、`core`、`design`、`l10n`、`deps`。
只能用小写英文、数字、`-` 和 `_`。改动跨越很多地方时可以不写范围：`docs: 更新路线图进度`。

### 说明（必填）

- 用中文，动词开头：「新增……」「修复……」「调整……」「移除……」
- **具体写清楚做了什么**：要写「修复切歌后进度条不归零」，不写「修复 bug」「修复问题」
- 尽量不超过 30 个字，末尾不加句号

### 常见错误对照

| ❌ 常见写法 | ✅ 正确写法 | 错在哪 |
|---|---|---|
| `fix：修复` | `fix(music): 修复切歌后进度条不归零` | 冒号要用**英文半角 `:`**，不能用中文全角 `：`；说明太空泛 |
| `fix:修复进度条` | `fix(music): 修复进度条拖动后跳回原位` | 冒号后面要有**一个空格** |
| `Fix: 修复bug` | `fix(files): 修复中文文件名显示乱码` | 类型要全部**小写**；说明要具体 |
| `update` / `改了点东西` | `refactor(core): 拆分模块注册表` | 没有类型，看不出改了什么 |
| `feat(music): 新增歌词，修复进度条，调整按钮颜色` | 分成三次提交 | 一次提交只做一件事 |
| `fix(music): 修复进度条问题。` | `fix(music): 修复进度条拖动后跳回原位` | 末尾不加句号；不写空泛的「问题」 |
| `style(music): 调整播放页按钮颜色` | `fix(music): 修正深色模式下播放按钮对比度不足` | `style` 只表示代码格式 |

### 不兼容的改动

如果改动会导致旧数据、旧设置读不出来（比如没写迁移就改了数据格式），就在类型后面加 `!`，并在脚注里说明：

```
feat(core)!: 模块设置改为按模块分开存储

BREAKING CHANGE: 旧版的设置会被重置，需要重新设置主题
```

正常情况下应该写迁移，尽量不要出现这种提交。

### 其他

- AI 代为提交时，末尾可能会带一行 `Co-Authored-By: ...`，这是 AI 工具的署名，正常
- 新克隆仓库后执行一次 `git config core.hooksPath tools/git-hooks`，启用格式检查（见 SETUP.md）
