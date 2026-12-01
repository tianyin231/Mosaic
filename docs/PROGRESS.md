# 开发进度

> 每次会话结束时都要更新。「当前状态」这一节必须永远是最新的。
> 会话日志里，新的记录写在最上面。超过 15 条后，把老的记录压缩成一行摘要。

## 当前状态

- **当前阶段：** Phase 4 · 插件系统（2026-11-26 方向调整，ADR-0014；Phase 3 已完成，tag `phase-3`）
- **下一个任务：** 等用户在 Windows 和手机上确认 **P4-2**（见会话日志，**先 `flutter pub get`**：加了 rfw、jsf），然后 **P4-3 安装管理**
  - 性能基线（Phase 3）还没测，有空时请用户跑 `tools/perf/measure-baseline.ps1`
  - **Windows 上先 `flutter pub get`**：项目文件夹从验证分支切回了 main（依赖不一样）
- **会话状态：** 2026-12-01 P4-2 写完；Windows 上编译通过、死循环保护有效（用户试过），还有几项和手机没试
- **Flutter 版本：** 3.50.0 / Dart 3.14.0（AI 环境和 Windows 都已安装）
- **用户现在怎么用：** Windows 上是安装包装的「Mosaic」，手机上是正式版「Mosaic」（版本 0.2.0+2）；开发时 `flutter run` 出来的是另一个「Mosaic Dev」，数据分开。发新版本：改版本号（`pubspec.yaml` 和 `lib/core/app_info.dart`，`+` 后面的编号要变大）→ 用户跑 `tools/release/` 下的脚本（docs/RELEASE.md、ADR-0012）
- **最近一次验证：**
  - 2026-12-01 P4-2：Linux 镜像目录 check 全部通过（analyze 0 个问题，test 588/588）；Windows 上编译、启动、死循环保护用户试过，手机还没试
  - 2026-12-01 P4-1 用户确认
  - 2026-11-26 P3-1 到 P3-6 逐个在 Windows 和手机上确认（tag `phase-3`）；Linux 镜像目录 check 全部通过（analyze 0 个问题，全部测试通过）
  - 2026-11-25 用户确认 P2-13：Windows 安装包、安卓正式版都装好、用着没问题；Linux 镜像目录 check 全部通过（analyze 0 个问题，test 407/407）
  - 2026-11-22 至 25 P2-1 到 P2-12 逐个在 Windows（i7-12700H）和手机（22011211C，安卓 16）上确认
  - 2026-11-22 Phase 1 全部在 Windows 和手机上确认，P1-12 性能基线（tag `phase-1`）

## 待用户决定 / 确认

- [x] 2026-11-26 方向调整：用户觉得「定制化、一切皆模块」越来越远，参考 DeepSeek Harness（dsh）的「一切皆插件」。讨论了三条路（1 Flutter + 界面描述 + JS 脚本；2 插件用网页 WebView；3 换网页技术栈重写），**用户选路线 1**，面向轻度开发者：自己写插件，直接导入到软件。验证通过（ADR-0014）
- [x] 2026-11-26 路线图：用户确认「一切皆插件」= 原生插件（软件基底：音乐、文件、视频、2FA）+ 脚本插件（导入即用的小工具），同一个体系；原生能力逐步开放给脚本插件。插件系统插进来成为 Phase 4，视频 → 5、2FA → 6、苹果 → 7、同步 → 8

- [x] 测 Phase 2 的性能基线（2026-11-26，见「性能基线」表：没有明显变差）
- [x] 下一步做什么：2026-11-26 用户选「直接进文件查看器」。音乐打磨项留在 ROADMAP 想法池
- [x] 安卓上怎么访问文件：2026-11-26 用户选「所有文件访问权限」（推荐项），不用系统文件夹选择器（SAF）
- [ ] 测 Phase 3 的性能基线（加了 pdfrx，看安装包体积和启动有没有明显变化）
- [ ] （可选）发一个带文件模块的新版本（现在装的是 0.2.0+2，没有文件模块）
- [ ] （可选）设计 App 图标：现在 Windows 和安卓上都还是 Flutter 默认的图标
- [ ] （可选，2026-11-25 用户说先不做）在 GitHub 建私有仓库做备份；推送前要先问用户
- 已确认：Phase 0、1、2、3 的全部任务。每一项用户是怎么确认的，见下面的会话日志和 git 里的 `docs: 用户确认 …` 提交

## 已知问题 / 技术债

### 插件（P4-1）

- 设置页的「管理插件」多了一层，以后要不要加命令「管理插件」（命令面板直接打开）再定
- 「已隐藏」里的每个「恢复」按钮读屏都只读「恢复」，没带插件名（`AppButton` 没有单独的读屏文字）
- **脚本插件（P4-2）：**
  - 正式版里还没有导入的入口（调试版在「插件实验室」），P4-3 做；卸载后插件存的数据（设置里的 `<id>.data.*`）和空的 `modules/<id>/` 文件夹留着，P4-3 决定怎么问用户
  - 读不出来的插件只记日志、跳过，界面上看不到；P4-3 在插件管理页里说明
  - 打断之前最多卡 1 秒（脚本在主线程上跑）；没完没了的 Promise 不会卡住，但一直占 CPU，不检测
  - `setState` 和 `storage` 的大小没有单独的上限（受 64 MB 内存上限约束）
  - 界面里写了 rfw 才能发现的错（参数类型不对之类）时，那一块会变成 Flutter 的错误框，没有好看的说明
  - 验证分支时装的插件没有 `api`，启动时日志里会有「读不出来，跳过」；同名的重新装一次就好，不用处理

### 文件（P3-3）

- 「收藏」还不能拖动排序（`FilesPrefsController.moveFavorite` 已经有了，界面没接上）；电脑上还不能在面包屑里直接输入路径
- Windows 的「隐藏」属性没读（要调系统接口），按常见系统文件名认（`file_entry.dart`）；常用文件夹按 `%USERPROFILE%\Desktop` 等猜，用户挪过「文档」位置时不对（以后用 Known Folder 接口）
- 右键菜单没有「属性」
- 「用…打开」（P3-5）：曲库外的歌（文件里点的）不写进曲库，下次打开 App 时会从恢复的队列里去掉；以后可以考虑「加到曲库」
- 预览（P3-4）：手机上下滑关闭、点一下隐藏顶部栏没做；PDF 没有「跳到第几页」；Markdown 里相对路径的链接点了没反应（网页链接只在电脑上能打开）；Markdown 代码块不知道语言（flutter_markdown_plus 不传），按通用规则上色；图片和 PDF 没做深色全屏
- `music_shell_test` 的「随机播放全部、打开正在播放」在全量测试里偶尔失败（单独跑通过），没查原因

### 环境和工具

- 建议用户把 Path 里的 `C:\platform-tools` 换成 `E:\Android_Studio_sdk\platform-tools`：两个不同版本的 adb 会互相抢着连手机（`flutter doctor` 有警告，不影响构建）
- AI 截图检查还没做成正式工具：P1 时是临时在镜像目录里做的（测试环境的中文字体缺几个常用字）；2026-11-25 再试时，在 setUpAll 里用 FontLoader 加载字体后界面测试卡死（CPU 空闲，不加载中文字体也卡），没查出原因。测试环境默认是安卓平台，「电脑档」的字号只能在 Windows 真机上看
- Windows 正式版要先删 `build\flutter_assets` 再编（否则混进调试版的 `kernel_blob.bin`）：打包脚本和测量脚本都自动处理了，手动 `flutter build windows --release` 时要记得
- P2-1 验证页（没合并）在 tag `archive/spike-p2-1`（分支已删）；P3-1 验证页在 tag `archive/spike-p3-1`（分支已删）
- `lib/` 下的空目录用 `.gitkeep` 占位，目录里有了真正的文件就删掉对应的 `.gitkeep`

### 打包（P2-13）

- App 图标还是 Flutter 默认的
- Windows 安装包没有代码签名：别的电脑第一次运行会被 SmartScreen 提示，要点「仍要运行」
- Windows 调试版的数据目录靠 `Runner.rc` 里的 `_DEBUG` 区分（`mosaic-dev`）；用户确认打包时一切正常，但没专门看 `%APPDATA%\com.mosaic` 下有没有 `mosaic-dev`
- 安卓 APK 只带 arm64：要在 x86_64 模拟器上跑时，临时在 `build.gradle.kts` 的 abiFilters 里加上

### 外壳和设计（Phase 1 留下的）

- 占位模块：`lib/app/module_list.dart` 里的文件、视频、验证器只有「即将推出」页面，到 Phase 3–5 再做
- 设置页还没做的（docs/modules/settings.md「以后再做」）：恢复默认设置、删除「我的图片」、导出 / 导入主题、在命令面板里直接搜设置项
- 命令面板还不支持拼音搜索：已经有 `core/utils/pinyin.dart`，可以直接接进 `search_match`（要先问用户要不要）；命令面板里音乐搜索每个模块最多 5 条（外壳的限制），没有「显示更多」
- 外壳里没有通用的「返回」按钮：模块内的子页面在顶部放 `AppPageHeader`（带返回按钮）。以后子页面多了再考虑放进工具栏
- 中文兜底字体（微软雅黑 UI、苹方、思源黑体）只在真机上看过，没有自动检查
- Sheet 里如果放了能滚动的长列表，滚到顶部再往下拖不会关闭 Sheet（iOS 会），以后需要时再做
- 页面切换动画是自己写的（所有平台一样），iOS 上没有「从左边缘右滑返回」的手势。Phase 6 做 iOS 时再加
- 模块被关掉后马上又打开时，旧的 dispose 可能还没结束新的 init 就开始了（两者都是异步的）。音乐模块已经在用数据库，暂时没遇到问题；出问题再加锁
- 外壳一次只显示一个挂件（迷你播放条）。Phase 4 视频模块也要挂的话再定谁优先
- 系统媒体控制整个 App 只有一个，现在只有音乐用。Phase 4 视频模块接进来时要定「谁在用」（比如后开始播放的接管，另一个暂停），写进 `core/services/media`

### 性能

- Phase 2 基线（2026-11-26）和 Phase 1 比没有明显变差，但两个老问题还在：Windows 冷启动 922 ms 比安卓（506 ms）慢不少，比 Phase 1 又多了 51 ms（main 里等窗口恢复位置、读设置、准备媒体服务才 runApp，可能是原因）；安卓空闲内存 PSS 167 MB 偏高（毛玻璃、背景渐变的离屏纹理可能占了一部分）。以后再涨就用 DevTools 查
- 封面存原图、显示时按尺寸解码；一万首滚动卡的话再生成小缩略图。曲库里已经没人用的封面文件还不会清理（以后加「清理缓存」）
- 命令面板搜音乐用的曲库索引和音乐页的索引是分开算的（一万首时内存里有两份，等看了内存再定要不要合并）
- 正在播放页的流动背景只在「减少动态效果」打开时停，还没有按设备性能自动降级

### 音乐模块（Phase 2 留下的，以后挑着做；打磨方向见 ROADMAP 想法池）

- 浏览：字母索引条没做
- 播放：
  - 队列里「左滑移出」没做，只有 × 按钮
  - 右键菜单里「在文件夹中显示」没做（要在 `core/platform` 里加打开资源管理器的接口）
  - 在音乐页面上焦点停在按钮上时，空格是播放暂停、不是按那个按钮
  - App 被直接关掉时，最多丢最后 5 秒的进度（每 5 秒、暂停、切歌时保存）
  - 「播放出错」的判断：media_kit 的错误消息只在「正在打开、还没开始放」时当作这首放不了，其他时候只记日志
- 系统控制：单击耳机键要等 0.4 秒才知道不是连按，暂停有一点点延迟（各家播放器都这样）；没做「锁屏上显示歌词」
- 迷你播放条：手机上收起 / 展开只看页面往哪个方向滚，没有按滚动距离做渐变；平板（手机档控件、电脑布局）上放不下进度条，只有按钮
- 正在播放页：封面颜色只存在内存里，每次打开 App 第一次看到时现算（32×32 很快）；电脑上没有封面飞入（只有淡入放大）
- 歌词：只认同名 `.lrc`（还不能在设置里指定单独的歌词文件夹）；MP3 的 SYLT（带时间的内嵌歌词）没读，只读 USLT；逐字高亮没做，只按整行；改了 `.lrc` 要重新打开正在播放页才会重新读
- 首页「正在播放」：上次在放歌、但后台初始化失败时，小组件一直空着（不显示「随便听听」）
- 收藏和歌单：
  - 专辑、艺人整张「加到歌单 / 收藏」没做（右键菜单只有单首歌）；也没有多选
  - 从歌单移出、取消收藏没有「撤销」（轻提示还不支持按钮）
  - 歌单封面只用第一首有封面的歌，没做四宫格拼图
  - 命令面板搜不到歌单
  - 做了删除标记的记录不会自动清理（ADR-0003 第 3 条的「定期清理」，等同步时一起做）
  - 找不到文件的歌，名字从 track_key 里取，是小写的（英文歌名会变小写）
- 安卓权限：同时申请 READ_MEDIA_AUDIO 和 READ_EXTERNAL_STORAGE，按结果判断。安卓 12 及以下的手机没实测过（用户的手机是安卓 16）

## 性能基线

| 日期 | 阶段 | 平台 | 冷启动 | 空闲内存 | 安装包体积 | 备注 |
|---|---|---|---|---|---|---|
| 2026-11-22 | P1-12（提交 fc1d02d） | Windows（i7-12700H / 16 GB） | 871 ms（842 / 871 / 892） | 工作集 119 MB，专用内存 311 MB | 正式版文件夹约 30 MB（脚本报 136.2 MB，其中 105.9 MB 是混进来的调试版 kernel_blob.bin，已修脚本） | 冷启动 = 引擎启动到首帧画出（profile 版），不含系统创建进程的时间 |
| 2026-11-22 | P1-12（提交 fc1d02d） | 安卓（22011211C） | 483 ms（510 / 483 / 312） | PSS 168 MB | APK（arm64）18.5 MB | 同上 |
| 2026-11-22 | P2-1 验证页（spike 分支 af206b2，两个引擎都编进去） | Windows | 898 ms（898 / 899 / 882） | 工作集 115 MB，专用内存 292 MB | 正式版文件夹 45.8 MB（`libmpv-2.dll` 14.8 MB） | 只用来看引擎的体积，不算正式基线 |
| 2026-11-22 | 同上 | 安卓 | 530 ms（645 / 530 / 370） | PSS 168 MB | APK（arm64）25.5 MB（`libmpv.so` 5.9 MB） | 同上 |
| 2026-11-26 | Phase 2 完成（tag `phase-2`，提交 028fa27） | Windows（i7-12700H / 16 GB） | 922 ms（928 / 922 / 919） | 工作集 135 MB，专用内存 252 MB | 正式版文件夹 51.1 MB | 和 P1-12 比：启动 +51 ms（+6%），体积 +21 MB（libmpv 和 VC++ 运行库，ADR-0009 预计过）。测内存时用的是日常版的数据（上次在放歌，音乐模块会在后台初始化），工作集 +16 MB 可能是这个原因 |
| 2026-11-26 | 同上 | 安卓（22011211C） | 506 ms（540 / 506 / 403） | PSS 167 MB | APK（arm64）29.2 MB | 和 P1-12 比：启动 +23 ms（三次之间就差 100 多 ms，在波动范围里），内存不变，APK +10.7 MB（主要是 libmpv）。只带 arm64 后从 42.1 MB 降到这里 |

## 会话日志

<!--
每条记录的格式：
### YYYY-MM-DD · 任务编号 · 一句话标题
- 做了什么：
- 没做完 / 留下的问题：
- 需要用户确认的：
- 下一步：
-->

### 2026-12-01 · P4-2 · 脚本插件宿主正式版（等用户确认）

- **引擎换成 jsf**（用户同意，ADR-0015）：原定的 flutter_js 在 Windows 上没有打断接口，插件写个死循环整个 App 卡死（查了三个平台的库，Linux 实测卡死）。jsf 在 Linux 上用同一批用例实测全部拦住
- 卡死保护：一次运行最多 1 秒、内存 64 MB、栈 512 KB；卡住或内存超了插件停下来，界面上说明，可以「重新启动」，别的不受影响
- 装 / 换 / 卸马上生效，不用重启：脚本插件共用一个外壳分支，路由和模块运行时不重建（音乐不停、页面状态不丢）
- 导入前的检查：说明和界面文件，错误都说清楚；安装先写临时文件夹再换
- 界面文字进了 ARB；P4-1 记的「从验证分支整理时要改的」全部做了（`Icon` 重名、`api` 必填、null、图标表、文档例子的测试……）
- 踩的坑：注册表 → 装好的插件 → 模块运行时 → 注册表循环依赖（安装拆成独立的 `pluginInstallerProvider`）；排队的 Future 把错误悄悄吞掉（AGENTS 记了）；`MusicModule.shellAccessory` 每次是新对象，装插件时迷你播放条会重建闪一下（原来开关任意模块也会），改成只建一次
- 更正：ADR-0014 说安卓「从源码编译」flutter_js，其实是 JitPack 上的预编译包（ADR-0015 里写了）
- 测试：新增 110 个，全部 588 个通过
- **请用户试：**（先 `flutter pub get`；手机第一次编译会下载 NDK / CMake，慢一些）
  1. Windows 和手机能不能编译、启动（`flutter run`）。编译报错把红字发给 AI
  2. 设置 →「关于」→「插件实验室（开发用）」→「安装示例插件」：**不重启**，侧栏 / Dock、首页小组件、命令面板里马上有计数器、天气、每日一句；天气的图标是太阳
  3. **卡死保护**：「安装「捣乱」」→ 打开「捣乱」页面 → 点「死循环」：卡约 1 秒后提示「插件卡住了，已经停下来」，App 其他地方照常 → 点「重新启动」恢复。「吃内存」「无限递归」「写错了」也试试
  4. 「速度测试」：看各项用时，最后一行要是「死循环被拦住」（Windows 和手机都看）
  5. 放着歌装、卸插件：歌不停，迷你播放条不闪
  6. 正在看某个插件的页面时，去插件实验室把它卸载：自动回首页
  7. 电脑上「从文件夹导入…」选 `E:\codexwork\new\docs\plugins\examples\notes`（便签），能用；设置 → 管理插件里看它的详情（脚本插件、权限）
- 用户第一次试（Windows）：能编译、启动；示例插件装、卸正常；**死循环被拦住、「重新启动」恢复**（日志 `InternalError: interrupted`）。反馈「每日一句没加载出来」：
  - 没能完全确定是哪一种：它没有页面、不在侧栏里，装完要回首页看（日志里别的插件都是从侧栏点开才初始化的，quote 一次也没有，也没有失败）；或者它在设置里是关着的
  - 查的时候发现真缺陷并修了：插件关掉 → 卸载 → 重新装，还是关着的，界面上什么都看不到。现在新装的一定是开着的（换新版本时保留原来的开关）
  - 插件实验室装好后说明在哪里能看到
- 还没试到（日志里没有）：吃内存、无限递归、写错了、速度测试、放歌时装卸、手机
- 下一步：用户确认 → 勾选 ROADMAP → P4-3

### 2026-12-01 · P4-1 · 统一插件模型（用户确认）

- 底层（2026-11-27 写的，这次提交）：`PluginInfo`（原生 / 脚本、版本、作者、权限）、`PluginFeatures`（自动列出提供的功能）、模块布局支持「隐藏」
- 插件管理页：设置里的「模块」分组换成一行「管理插件」→ 单独的页面（用户同意用单独的页面）。列表开关和拖动排序、核心插件一组、已隐藏一组；详情页有开关、信息、权限、提供的功能、隐藏 / 恢复
- 界面上的「模块」统一改叫「插件」（侧栏标题、搜索提示、首页空状态）；「模块化工具箱」没改，代码里还是叫模块
- 接口文档 `docs/plugins/`：README（例子、运行方式、接口版本规则）、manifest、ui、api、permissions。照验证分支的代码和 rfw 2.0.0 源码写，例子用 rfw 的解析器核对过
- 踩的坑：隐藏后马上返回，详情页会被 go_router 推回来（AGENTS 记了），改成留在详情页、按钮原地变「恢复」；rfw 同名组件先 import 的赢，验证分支的 `Icon` 其实是错的（见「已知问题」）
- 测试：插件管理页 20 个（换掉旧模块分组的 4 个），加上插件说明、隐藏、排序的单元测试，全部 478 个通过
- **请用户试：**（Windows 上先 `flutter pub get`）
  1. 设置 →「管理插件」：开关、拖动排序（电脑按住左边把手，手机长按整行），看侧栏 / Dock 跟着变
  2. 点「视频」进详情：看信息和「提供的功能」；点「隐藏」→ 侧栏里没有了 → 返回列表，在最下面「已隐藏」里 → 点「恢复」
  3. 隐藏一个以后再拖动排序，恢复它，看是不是回到原来的位置；重启 App，隐藏的还是隐藏的
  4. 看看行的样子：图标、说明、「›」、开关挤不挤；鼠标停上去时只有中间一块变色
- 用户：「可以」。下一步：P4-2

### 2026-11-26 · 方向调整：一切皆插件（ADR-0014，路线图改了）

- 用户试了验证分支：「速度在 15ms 左右，功能也全都正常，我觉得可以」（Windows 和手机）
- 用户：音乐、视频、2FA 也应该是插件形式，和设计初衷一致。讨论后定为：**原生插件**（Flutter 写、跟着 App 编译，做软件基底和重活）+ **脚本插件**（rfw + QuickJS，导入即用），同一个体系、同一套挂载点、同一个管理页；原生能力逐步开放给脚本插件当积木；音乐、文件不重写成脚本（质感、性能），2FA 必须原生（安全）。用户：「原生可以做几个功能作为软件基底，要不然就是一个空壳子，那就按这个路线确定下来」
- 写了 ADR-0014（补充 ADR-0002，取代「不支持第三方插件」）；ROADMAP 新的 Phase 4 · 插件系统（P4-1 到 P4-6），后面的阶段顺延（视频 5、2FA 6、苹果 7、同步 8），文档和代码注释里的阶段号跟着改了（ADR 是历史记录，不改）；AGENTS「项目是什么」和铁律 2、ARCHITECTURE 总览和数据目录
- 验证分支留了 tag `archive/spike-plugins`（分支还在，P4-2 从它整理进主线）；项目文件夹切回 main，**Windows 上要先 `flutter pub get`**
- 下一步：P4-1

### 2026-11-26 · 插件化技术验证（用户试过，通过）

- 起因：用户觉得「定制化、一切皆模块」越来越远，参考 DeepSeek Harness（dsh，TypeScript + Cordis，一切皆插件、网页界面、能让 AI 当场写插件）。Flutter 正式版不能运行时加载 Dart 代码，所以选路线 1：**插件 = plugin.json + ui.rfwtxt（rfw 文本格式的界面）+ main.js（QuickJS 跑的逻辑）**，界面用我们自己的设计组件画
- 候选包（pub.dev 实时数据）：rfw 2.0.0（Flutter 官方，2026-10，已经用 material_ui）；flutter_js 0.8.7（QuickJS；Windows 带预编译的 quickjs_c_bridge.dll，安卓从源码编译，Linux 带 .so）。没选 fjs（Rust，要装 Rust 工具链）、js_interpreter（纯 Dart，太新）、dart_eval（解释 Dart，生态小）
- 验证分支 `spike/plugins`：
  - `lib/app/plugins/`：说明文件解析、插件存放（`<数据目录>/plugins/<id>/`，导入后**重启生效**）、运行时（rfw Runtime + DynamicContent + QuickJS，JS 只通过一个 `sendMessage('mosaic')` 通道和 App 说话，在这里检查权限）、组件库（PageFrame、Card、Label、Button、IconButton、ListTile、Switch、TextField、Icon、Gap、Divider；rfw 的基础排版去掉 Image、Container，防止绕过联网权限）、PluginModule（插件包装成普通模块：导航、首页小组件、命令面板、模块管理都通用，懒初始化）、插件实验室（开发页面：装示例、从文件夹导入、卸载、加载用时、速度测试）
  - JS 接口 `mosaic`：setState、on、onCommand、storage.get/set（storage 权限）、fetch（network 权限，Dart 这边 HttpClient）、toast、log；错误显示在插件界面下面
  - 示例：计数器、天气（open-meteo）、每日一句（打包在 assets）；便签在 `docs/plugins/examples/notes/`（试「从文件夹导入」）；写插件的说明 `docs/plugins/README.md`
  - 测试 9 个：示例能解析、组件能画、事件能传；整个 App 里计数器的首页小组件 / 页面 / 命令 / 存储；没声明权限时联网和存储被拦住；脚本出错时显示错误不崩。QuickJS 在 Linux 测试里要 `LD_LIBRARY_PATH`（check.sh 在分支上加了）
  - 发现：rfw 的 `v<T>` 只认 String / int / double / bool；QuickJS 的 `e.stack` 不带错误信息
- 没验证：Windows / 安卓上能不能编译（Windows 用的是包里预编译的 dll）、安装包大多少、真机上的速度和样子
- 用户在 Windows 和手机上试过：全部正常，速度测试约 15 ms

### 2026-11-26 · P3-6 · 首页小组件、命令、搜索（用户确认，Phase 3 完成）

- 首页小组件「最近文件」（宽）：最近 5 个，点了直接打开（交给文件处理器：音频播放，其他预览）；右上角「›」进「最近」；没有时显示「打开文件」按钮。只读设置，不初始化模块
- 命令：「最近的文件」「收藏 / 取消收藏这个文件夹」（不在文件夹页上时提示）
- 命令面板搜索：收藏的文件夹 + 最近的文件，可以用拼音和首字母（`searchFiles`），不搜整个磁盘
- 测试：新增 5 个
- **请用户试：**
  1. 首页：「最近文件」小组件（没看过文件时的样子、看过几个以后），点一个打开；点歌会播放
  2. Ctrl+K 打开命令面板：输入最近看过的文件名（试试拼音首字母），回车打开；输入收藏的文件夹名
  3. 在一个文件夹里，命令面板输入「收藏」→「收藏 / 取消收藏这个文件夹」
  4. 首页的排列：「最近文件」和「正在播放」都是宽的小组件，看看排得好不好（顺序跟着侧栏里模块的顺序）
- 用户在 Windows 和手机上试过：「都正常 打个标签吧」→ 打了 tag `phase-3`。性能基线还没测（等用户跑脚本）
- 下一步：性能基线 → P4-1

### 2026-11-26 · P3-5 · 「用…打开」（用户确认）

- 模块协议加了 `fileHandlers`（`core/module/file_handler.dart`）：`fileHandlersProvider` 汇总打开着的模块的处理器，`handlersFor` 按优先级排
- 音乐注册音频（优先级 10）：`MusicActions.playFile` → `MusicLibrary.trackForFile`（在曲库里用曲库的；不在就后台读标签和封面，id -1 不写数据库）→ `playNow`（插到正在放的后面马上放）
- 文件模块：自己的预览注册成兜底（`*`，-100）；点文件交给第一个处理器，都记进「最近」；右键菜单「打开」下面列出其余的（音频多一项「在文件里预览」）；音乐模块关掉时音频用预览打开
- 测试：新增 5 个（处理器排序 2、界面 3）
- 没做：曲库外的歌下次打开 App 不会恢复到队列里（记进已知问题）
- **请用户试（Windows 和手机，这次没加依赖）：**
  1. 在「文件」里找一首不在曲库里的歌（比如「下载」里的），双击（手机上点一下）：应该马上开始放，迷你播放条出现，封面、歌名对
  2. 正在放歌时再点另一首：插到正在放的后面马上放，原来的队列还在（打开队列看看）
  3. 右键（手机长按）一首歌：菜单里有「在文件里预览」，点了显示文件信息
  4. 设置里把「音乐」模块关掉，再点歌：变成显示文件信息
- 用户在 Windows 和手机上试过：「都没问题」
- 下一步：P3-6

### 2026-11-26 · P3-4 · 文件预览（用户确认）

- 加了依赖 pdfrx 3.1.0、val_highlight 0.1.1、flutter_markdown_plus 1.0.12（ADR-0013）。**Windows 上先 `flutter pub get`**
- 文本解码（BOM → UTF-8 → GBK）从音乐模块挪到 `core/utils/text_decode.dart`，加了「二进制判断」和「只读了一部分时末尾半个字符」的处理；音乐的歌词照常用它
- 预览页按类型显示：
  - 图片：缩放（双指、滚轮、双击 2 倍）、拖动；同一文件夹里的图片左右切换（← →、两边按钮、手机左右滑），顺序和文件夹页一样；按屏幕两倍大小解码
  - PDF：pdfrx，连续滚动、缩放、选字，下面显示页码
  - 文本和代码：后台 isolate 里读和高亮（val_highlight），按行画、行号、可选中复制；最多读 10 MB；没有扩展名的文件先当文本试，是二进制就显示文件信息
  - Markdown：样式全部用设计 token（`markdownStyles`）；代码块高亮；相对路径图片；「预览 / 源码」切换
  - 音频、视频、压缩包：文件信息 +「用默认应用打开」（P3-5 音频交给音乐）
- 设计 token：`AppTypography.mono` / `monoFamily` / `codeLineHeight`
- 测试：新增 7 个（文本读取 3、预览页 4），文件模块共 33 个全部通过。PDF 的渲染要原生 PDFium，测试里不测
- **请用户试（先 `flutter pub get`，再 `flutter run -d windows`；手机同样）：**
  1. 图片：滚轮 / 双击缩放、拖动；← → 切换同文件夹的图片，标题跟着变；手机上双指缩放、左右滑；gif 会动、手机的 HEIC
  2. PDF：多页滚动、缩放、选中文字复制、页码；中文 PDF
  3. 代码：打开一个大的代码文件（几千行），滚动顺不顺；颜色在浅色 / 深色模式下好不好看；选中复制
  4. Markdown：样子（标题、列表、表格、引用、代码块、图片）；「源码」切换
  5. 文本：GBK 编码的老 txt 有没有乱码；一个几十 MB 的 log 文件（应该只显示前 10 MB 并提示）
  6. 打开一个 exe 或 zip：显示文件信息
- 用户在 Windows 和手机上试过：「都没问题」
- 下一步：P3-5「用…打开」

### 2026-11-26 · P3-3 · 文件浏览（用户确认）

- core/platform 新增：`storage_access.dart`（安卓「所有文件访问权限」；安卓 10 及以下 permission_handler 返回 restricted，改用读存储权限）、`file_places.dart`（常用文件夹、Windows 磁盘 A–Z、安卓内部存储）、`file_launcher.dart`（Windows 用 explorer.exe 「在资源管理器中显示」「用默认应用打开」，不加包）。AndroidManifest 加 `MANAGE_EXTERNAL_STORAGE`
- 文件模块：「位置」「最近」两个视图（侧栏子项 / 分段控件）；文件夹页（面包屑、过滤框可用拼音、收藏、刷新、列表 / 网格、排序：电脑列表点表头，网格和手机用菜单）；列表和网格每行高度固定、只画看得见的；电脑上单击选中、双击 / 回车打开，方向键、Home / End、Backspace / Alt+↑ 上一级、Alt+← 返回；网格里图片显示缩略图（按显示尺寸解码，只在内存）；右键 / 长按菜单；预览页 P3-3 先显示文件信息 +「用默认应用打开」等按钮；设置分区（显示隐藏文件、清空最近、安卓权限状态）
- 收藏、最近（50 条）、视图、排序、显示隐藏文件都存在设置里（`files.` 前缀），不建数据库
- 设计 token 新增 `FileBrowserSizes`（layout.dart）、`AppMotion.loadingDelay`；图标新增 13 个
- 测试：domain / data 21 个、界面 5 个，全部通过。全量测试里 `music_shell_test` 的「随机播放全部、打开正在播放」失败了一次，单独跑通过（机器忙时的时序问题，和这次改动无关），记进已知问题
- **请用户试（Windows 和手机都要）：**
  1. 先在项目文件夹跑 `flutter run -d windows`（不用 pub get，没加新依赖）。点侧栏「文件」→「位置」：常用文件夹和磁盘对不对（C:、D:……）
  2. 点进几个文件夹：排序（点表头）、过滤（试试拼音首字母）、网格（图片有缩略图）、收藏（工具条的星星，回「位置」看最上面）、面包屑
  3. 键盘：单击选中，上下键移动，回车打开，Backspace 到上一级
  4. 点开一个文件：显示文件信息，「用默认应用打开」「在资源管理器中显示」好不好用；回「最近」能看到它
  5. 找一个文件很多的文件夹（比如 `C:\Windows\System32`，几千个文件）：打开快不快、滚动顺不顺
  6. 手机：`flutter run -d <手机>`，进「文件」→ 点「去打开权限」→ 在系统设置里打开 → 返回 App 应该直接显示「位置」；浏览 DCIM 看缩略图
- 用户在 Windows 和手机上试过：「看下来都没问题」
- 下一步：P3-4 预览（加 pdfrx、val_highlight、flutter_markdown_plus）

### 2026-11-26 · P3-2 · 文件模块说明（用户确认，按推荐）

- 写了 `docs/modules/files.md`：MVP 只读（浏览 + 预览，不做复制移动删除）；位置 / 最近 / 文件夹 / 预览四个页面；列表和网格、排序、隐藏文件、收藏、最近 50 条；预览图片、PDF、文本代码（按行虚拟滚动，BOM → UTF-8 → GBK）、Markdown；文件处理器注册表（音频交给音乐 `playNow`）；数据放设置里不建数据库不同步；要挪到 core 的：文本解码、存储权限、在资源管理器中显示
- 用户确认：「可以，按推荐来」（只读、数据放设置、音频交给音乐、缩略图只做图片且只在内存）
- 下一步：P3-3

### 2026-11-26 · P3-1 · 文件查看器技术验证（完成，ADR-0013）

- 用户选「直接进文件查看器」；安卓访问方式选「所有文件访问权限」（MANAGE_EXTERNAL_STORAGE，按路径读，和音乐模块一致）
- 查了候选包（pub.dev 实时数据）：
  - PDF：pdfrx 3.1.0（2026-11，要求 Flutter ≥ 3.50，已经改用 material_ui）。PDFium 由 pdfium_dart 的构建钩子从 bblanchon/pdfium-binaries 下载（固定了 sha256），**还要编译一小段 C 代码**：Linux 上只认 clang → AI 环境 `sudo apt-get install clang`（Debian clang 19）后测试才能跑；Windows 用 MSVC（VS 2026 能不能被认出来要实测）
  - 代码高亮：flutter_highlight / highlight 只支持 Dart 2，装不上。候选 re_highlight 0.0.3（highlight.js 移植，197 种语言，2024 后没更新）和 val_highlight 0.1.1（2026-10，纯 Dart、零依赖、55 种语言）。syntax_highlight 只有 15 种语言还依赖 super_clipboard（原生），不考虑
  - **Linux 上实测：300 KB / 1 万行的 Dart，re_highlight 20 秒，val_highlight 90–210 ms**（快 100 倍以上）
  - Markdown：flutter_markdown 已停更；flutter_markdown_plus 1.0.12 还用旧的 `package:flutter/material.dart`，而 **material_ui 是另一份 Material（类型不同）**，它取不到我们的主题和文案。AI 环境里测了：渲染、长按选字都不报错，样子要真机看。markdown_widget 依赖只支持 Dart 2 的高亮包，装不上；gpt_markdown 是给 AI 聊天用的（带 LaTeX、SVG、网络）
- 验证页（`lib/modules/files/spike/`，分支 `spike/p3-1`）：Windows 选文件夹、安卓申请权限后浏览存储；点文件预览 PDF / 图片 / Markdown / 代码（两个高亮库切换、显示耗时）；「代码高亮速度测试」
- 用户要试的（Windows 和手机都试）：编译有没有报错（pdfrx 要下载 PDFium、编译 C 代码，Windows 上 VS 2026 能不能用是重点）；浏览文件夹的速度；PDF（多页、中文、缩放、选字）；Markdown 的样子和「可选中文字」；代码文件两个高亮库对比；图片（gif 动不动、手机的 HEIC）；「代码高亮速度测试」的数字。安卓上先点「申请所有文件访问权限」，`Android/data` 进不去是系统限制
- 2026-11-26 会话结束：项目文件夹切回 main；Windows 那边在验证分支上自动重新生成的插件登记文件（多了 pdfrx 带的 url_launcher）提交在验证分支上
- 用户在 Windows 和手机上试了验证页：「都正常」。用户同意选型：安卓所有文件访问、pdfrx、val_highlight（不要 re_highlight）、flutter_markdown_plus（样式自己传，以后不兼容了改成自己画）、图片用自带的 Image.file → 写了 ADR-0013，更新 ARCHITECTURE 依赖清单（状态「计划」）、AGENTS 容易写错的地方
- 验证分支留了 tag `archive/spike-p3-1` 后删掉。依赖到 P3-3 / P3-4 真正用的时候再加进 pubspec（main 上现在没有新依赖，Windows 不用重新 pub get）
- 下一步：P3-2 写 `docs/modules/files.md`

### 2026-11-25 · 收尾 · Phase 2 完成：整理文档和 git

- 用户：「落一下文档吧，git 也整理一下，先不做远端」
- 文档：PROGRESS 的当前状态改成 Phase 2 完成、列出待用户决定的三件事（性能基线、下一步方向、图标）；已知问题按「环境和工具 / 打包 / 外壳和设计 / 性能 / 音乐」分组，删了两条已经解决的（轻提示离底部的距离、音乐是占位模块）；Phase 1 的五条会话日志压缩成摘要。music.md 标明 P2 已全部完成；SETUP.md 指向 RELEASE.md；ARCHITECTURE 依赖表加了 Inno Setup
- 代码：`module_list.dart` 里「音乐是占位模块」的旧注释改掉
- git：`android/.kotlin/`（Kotlin 编译缓存）加进 .gitignore；确认没有提交签名文件、key.properties、构建产物；只有 main 一个分支；打 tag `phase-2`。没有远端
- 2026-11-26 用户跑了性能测量（提交 028fa27，就是 tag `phase-2` 那个）：Windows 启动 922 ms / 安卓 506 ms，体积 51.1 MB / 29.2 MB，内存和 Phase 1 差不多。记进「性能基线」表。APK 29.2 MB 也说明只带 arm64 生效了（之前 42.1 MB）

### 2026-11-25 · P2-13 · 打包：Windows 安装包、安卓正式版签名（完成，用户确认）

- 用户确认 P2-12，同意先做 Phase 2 收尾；Windows 安装包按推荐用 Inno Setup（ADR-0012）
- Windows：`windows/installer/mosaic.iss` + `tools/release/build-windows.ps1`（删 flutter_assets → 编正式版 → 放进 VC++ 运行库 → 出 `build\release\Mosaic-Setup-<版本>.exe`）。只给当前用户装、不用管理员权限，覆盖升级，卸载不删数据
- 安卓：`tools/release/android-key.ps1`（一次性生成签名文件和 `android/key.properties`，签名文件放项目外）、`build-android.ps1`（编 arm64 正式版，可以直接装到手机）。`build.gradle.kts` 读 key.properties；`proguard-rules.pro` 保留 media_kit 的 Java 辅助类和 audio_service（正式版才有 R8 压缩，以前从没测过）
- **开发版和日常版分开**：安卓 debug / profile 的 ID 加 `.dev`、名字「Mosaic Dev」（同一个 ID 的话 flutter run 会把正式版卸掉）；Windows 调试版数据在 `%APPDATA%\com.mosaic\mosaic-dev`、窗口标题「Mosaic Dev」，以前积累的数据归日常版
- 发现：Windows 数据目录由 `Runner.rc` 的 CompanyName / ProductName 决定，以后不能改（记进 AGENTS）；测性能脚本以前用拆分 APK（版本编号 +2000），改成和打包脚本一样只编 arm64，免得以后装不上
- 版本号 0.1.0+1 → 0.2.0+2（`lib/core/app_info.dart` 一起改）。镜像目录不再同步 key.properties 和签名文件
- 新文档 `docs/RELEASE.md`（给用户的打包步骤）、ADR-0012
- 没验证的：所有脚本都没在 Windows 上跑过（只用 Linux 上的 PowerShell 7 检查了语法）；Windows 资源编译器能不能拿到 `_DEBUG`（拿不到的话调试版和日常版还是共用数据，和以前一样）
- 第三次：用户「都成功了，没问题」→ 勾选 P2-13。`spike/p2-1` 分支改成 tag `archive/spike-p2-1`（ADR-0009 引用了它的提交，删分支的话提交迟早被清掉）
- 下一步：用户跑性能测量脚本 → 记进「性能基线」→ tag `phase-2`
- 用户第一次跑 build-android.ps1 失败：`Library projects cannot set applicationIdSuffix ... build type 'profile'`。Flutter 把 App 的 profile 构建类型抄给插件库，库不能有 applicationIdSuffix → 改用 `androidComponents.onVariants` 设开发版 ID 和名字（AGP 9 文档核对过 `applicationId` / `manifestPlaceholders`）
- 同时发现：用户把签名文件放在带中文的文件夹里，android-key.ps1 用 ASCII 写 key.properties，中文变成了「?」（检查时 Test-Path 把「?」当通配符，所以没报错）。改成 UTF-8 无 BOM 写、Gradle 按 UTF-8 读；build-android.ps1 遇到「?」时按通配符找回真实路径、只改那一行（在 Linux 上用 PowerShell 7 模拟过）
- 第二次：APK 编出来了（42.1 MB），装的时候签名不一致（预料中，旧的是调试签名），但脚本没认出来：PowerShell 5.1 把 adb 的报错按窗口宽度折了行，关键字被拆开。改成逐行转字符串（Linux 上用假 adb 测过）；认出来后问用户要不要卸载旧的（要输入 yes）
- APK 42 MB 比 P2-1 时的 25.5 MB 大：`--target-platform` 只管 Flutter 自己的库，Flutter 默认的 abiFilters 让 libmpv 带了三种 CPU。`defaultConfig.ndk.abiFilters` 只留 arm64-v8a（Flutter 插件源码里写明以这里为准）

### 2026-11-25 · P2-12 · 收藏和歌单（完成，用户确认）

- 用户确认 P2-11（「我看了没问题」），已勾选
- 顺手修了 Windows 每次编译的红字「Nuget.exe not found…」：来自 permission_handler_windows，在 `windows/CMakeLists.txt` 里先替它找好或下载好 nuget.exe（ADR-0010、AGENTS 已记）。在 Linux 上用 CMake 模拟过新旧构建目录，**Windows 上还没实际编译确认**
- 数据库 v1 → v2：新表 favorites、playlists、playlist_items（UUID v7、UTC 毫秒、软删除，只用 track_key 认歌）。迁移用 drift 的 stepByStep，迁移测试检查老曲库一首不少（`test/drift/music_library/`）
- `data/playlist_store.dart`：收藏 / 取消、歌单新建 / 改名 / 删除、加歌（重复的跳过）、移出、挪位置（小数位置取中间值，放不下时整单重新编号，`domain/playlist_order.dart`）
- 界面：第五个视图「歌单」（侧栏子项、手机分段控件），封面网格：「我喜欢」+ 自己的歌单 +「新建歌单」；歌单页（播放 / 随机、⋯ 里改名和删除、拖动排序、找不到的歌显示灰色）；电脑歌曲表格加了收藏列；正在播放页歌名旁的爱心；右键 / ⋯ 菜单加了「收藏」「加到歌单…」「从歌单中移除」；命令「收藏 / 取消收藏正在放的歌」
- 自己定的小取舍（可以改）：同一首歌在一个歌单里不重复；「我喜欢」按收藏时间、最近的在前，不能拖；删除歌单先问一下；手机歌单页里长按是拖动（菜单点 ⋯）
- 测试：排序位置 3 个、读写 9 个、迁移 2 个、界面 5 个（check 407 个全过）
- 用户确认「这个阶段都正常」→ 勾选 P2-12
- 下一步：P2-13 打包

### 2026-11-25 · P2-11 · 首页「正在播放」、音乐命令和快捷键、命令面板搜音乐（完成，用户确认）

- 外壳：命令的快捷键可以「在输入框里让开」（`shortcutInTextField`）、「按条件生效」（`shortcutEnabled`）；不生效时键接着往上传（`GlobalShortcuts` 从 CallbackShortcuts 换成 Shortcuts + 会禁用的 Action）。顺手修了汇总命令时漏传字段。快捷键显示方向键为 ← →
- `core/module/shell_content.dart`：内容区导航栈的公共入口，命令、首页小组件也能把正在播放页推到内容区（侧栏还在）
- 模块协议：`search` 多了 `BuildContext` 参数（只取文案用），ARCHITECTURE 已更新
- 音乐命令：播放 / 暂停（空格，只在音乐页面或正在播放页）、下一首（Ctrl+→）、上一首（Ctrl+←）、随机播放全部歌曲、打开正在播放、重新扫描曲库；快捷键都在输入框里让开，切歌的快捷键在没用过音乐时不初始化模块
- 首页小组件「正在播放」：封面、歌名艺人、上一首 / 播放 / 下一首、细进度线；没放过歌是「随便听听」。**不为首页初始化音乐模块**（不拖慢启动、不每次都检查新歌），music.md 第 4 节已改
- 命令面板搜音乐：歌名、专辑、艺人（拼音也行），点歌插到正在放的后面马上放（`MusicPlayer.playNow`），点专辑 / 艺人打开页面
- 修了首页 `EqualHeightRow` 的 bug：格子内容后来变高时这一行不重新量（会溢出）。记进了 AGENTS「容易写错的地方」
- 测试：快捷键 3 个、`playNow` / restore 2 个、搜索排序 4 个、等高行 1 个、音乐和外壳的界面 6 个
- 下一步：用户真机确认 P2-11 → 勾选 → P2-12

### 2026-11-23 · P2-10 · 后台播放、系统媒体控制、耳机线控（完成，用户确认）

- 用户同意把 audio_session 改成直接依赖（不增加体积）→ ADR-0011；`core/services/media/audio_focus.dart`（只有安卓用真实现）
- 耳机线控：audio_service 只把单击变成播放 / 暂停，不认连按；在 `MosaicAudioHandler.click` 里自己数：一下播放暂停、两下下一首、三下上一首
- `data/system_media_bridge.dart`：歌名、封面、播放状态告诉系统（只在拖进度、切歌时更新位置，平时系统自己走）；系统的操作变成播放器的操作；划掉通知 = 暂停 + 去掉通知；音频焦点：来电暂停、打完接着放（用户自己暂停过就不放），导航播报压低到三成，拔耳机暂停
- 这次打开 App 后还没放过歌时不打扰系统（安卓不弹通知）；安卓 13 以上第一次放歌时申请通知权限（`core/platform/notification_access.dart`，manifest 加了 POST_NOTIFICATIONS）
- 测试：耳机连按 1 个、桥 8 个（显示、拖进度、各种命令、清空、来电、拔耳机、压低音量、不让出声）。check 通过（371 个测试）
- 用户确认「2-10 也过了」→ 勾选 P2-10，本次会话结束
- 下一步：P2-11

### 2026-11-23 · P2-9 · 迷你播放条挪进外壳（完成，用户真机确认）

- 模块协议新能力「外壳挂件」（`core/module/shell_accessory.dart`）：`visible` / `build(slot)` / `initEarly`。外壳只显示第一个可见的，把它占的高度加进页面的 padding；轻提示也会躲开它（`AppToast.shellBottomInset`）
- `moduleIsReadyProvider`：模块现在是不是初始化好了，watch 它不会触发初始化（`ModuleRuntime.changes`）
- 电脑：播放条浮在内容区底部；内容区套了自己的导航栈（`ContentNavigator`），正在播放页和新做的「右边滑出的队列面板」只盖住内容区
- 手机：播放条和 Dock 合成一块玻璃；页面往下滚收成一行（圆按钮 + 播放条），往上滚或点圆按钮恢复（挂件用 GlobalKey 搬家，状态不丢）
- 启动：播放器把「队列里有没有歌」记在设置 `music.hasQueue`；有的话第一帧之后在后台初始化音乐模块，播放条早点出来（音乐模块文档第 11 节那个待定问题定了）
- 踩坑：嵌套 Navigator 里 PageRoute 的遮罩会把侧栏从读屏里挡掉（窗口按钮测试发现的）；套 Semantics 边界又触发 Flutter 断言 → 最底下那页改用 OverlayRoute。写进了 AGENTS「容易写错的地方」，顺便补了 `RepeatMode` 撞名
- 测试：界面测试改成真的手机尺寸（Dock 布局），新增 4 个（跨模块还在、队列面板、手机收起展开、启动时提前初始化 / 不初始化）。check 通过（363 个测试）
- 用户「目前没发现什么问题」→ 勾选 P2-9。差距清单用户决定**先不打磨**，继续推进（清单移到了 ROADMAP 想法池）
- 下一步：P2-10

### 2026-11-23 · P2-8 · 歌词（完成，用户真机确认）

- 解析（`domain/lyrics.dart`）：一行多个时间、1–3 位小数和冒号分隔、`[offset:]`、信息标签忽略、增强格式逐字时间去掉、时间相同的第二行当翻译、空时间行当间奏、没有时间轴时按纯文本整理
- 找歌词（`data/lyrics_loader.dart`）：同名 `.lrc`（先试 `.lrc` `.LRC`，再不分大小写找）→ 内嵌歌词（`readMetadata().lyrics`，后台 isolate）；编码 BOM → UTF-8 → GBK（charset 包，ADR-0010 已有，没加新依赖）
- 界面（`ui/widgets/lyrics_view.dart`）：当前行高亮放大、其他行缩小变淡（`NowPlayingSizes.lyricInactive*`），用 `Scrollable.ensureVisible` 平滑滚到上面三分之一；点一行跳过去；手动滚动后 3 秒不自动跟（`AppMotion.lyricsResumeFollow`）；上下边缘淡出
- 正在播放页：宽（≥ 820）两栏，窄的时候和封面切换（新图标 `AppIcons.quotes`；手机也可以左右滑）。排版拆到了 `now_playing_layout.dart`
- 测试：解析 8 个、找歌词 4 个（包括 GBK、UTF-16、扩展名大小写）、界面 2 个。check 通过（359 个测试）
- 用户试了 8 项「都没问题」→ 勾选 P2-8。同时反馈整体交互和视觉要多向 Apple Music / 网易云学习（记进了「待用户决定」）
- 下一步：P2-9

### 2026-11-23 · P2-7 · 正在播放页（完成，用户真机确认）

- 取色（`domain/cover_palette.dart`，没加依赖）：封面缩到 32×32 → 4096 个颜色格子 → 按「出现得多 + 鲜艳」挑 3 个差得够远的；遮罩深浅按 WCAG 公式算，保证白字对比度 ≥ 4.5
- 背景（`now_playing_background.dart`）：三个颜色的径向渐变色块缓慢绕圈（24 秒一圈，`AppMotion.ambient`），上面盖遮罩；减少动态效果时不动；没有封面或设置里关掉时是深灰底；换歌时淡入
- 页面：大封面（暂停时缩到 0.92、阴影变淡）、歌名艺人、进度、按钮、音量、队列；不管浅色深色都是深色主题（新组件 `design/theme/forced_dark_theme.dart`）
- 打开方式（`now_playing_route.dart`）：手机推到最外层导航栈，从下面滑上来，封面从播放条飞到大图；往下拖直接改路由动画的进度（跟手），松手按距离和速度决定收起还是弹回。电脑推到模块的导航栈，淡入放大，Esc 收起
- 原来 P2-6 的手机「播放控制面板」删掉了，换成正在播放页
- 设置：音乐分区加了「正在播放页用封面颜色」开关（`music.coverBackground`，默认开）
- 踩坑：测试里在 `runAsync` 里 await 播放器会卡死（保存队列的 Future 属于假时钟），写进了 CONVENTIONS 第 6 节
- 测试：取色和对比度 5 个；界面测试加了打开 / 拖动收起 / 弹回 / Esc，以及开着动画时「封面在飞、拖到一半页面跟着手指」。check 通过（345 个测试）
- 用户在 Windows 和手机上试了 7 项「都正常」（流畅度也没问题）→ 勾选 P2-7
- 下一步：P2-8 歌词

### 2026-11-23 · P2-6 · 播放（完成，用户真机确认）

- 播放队列（`domain/play_queue.dart`，纯逻辑）：两份顺序（原顺序 + 播放顺序），随机时正在放的不变、其余打乱；列表循环 + 随机时每轮重新打乱，刚放完的不会马上又放；下一首播放、加到末尾、移除（包括正在放的）、拖动排序、清空、保存恢复。同一首歌可以在队列里出现多次
- 播放器（`data/music_player.dart`）：队列 + 播放引擎。引擎（libmpv）第一次真正播放时才创建；暂停时切歌只记下来、不打开文件；文件不见了 / 打不开就提示并跳过（整个队列都放不了就停）；随机、循环、音量存在设置里；队列和位置存进 `playback.json`（每 5 秒、暂停、切歌、关闭模块时），重开 App 恢复但不自动放
- 公共服务改动：`MediaPlayer.open` 加了 `start` 参数（media_kit 1.2.6 的 `Media(start:)`），恢复进度时直接从那里开始
- 界面：点歌播放（电脑双击 / 悬停时序号变播放按钮，手机点一下）、正在放的高亮 + 跳动的音量柱、右键 /「⋯」菜单、「播放全部 / 随机播放」（歌曲、专辑、艺人、文件夹页）、播放条（电脑：封面、按钮、进度、音量、队列；手机：小条 + 控制面板）、播放队列
- 踩坑：Flutter 3.50 的 widgets 里有一个 `RepeatMode`，和我们的循环方式撞名，改叫 `LoopMode`
- 设计 token：加了 `AppMotion.levelMeter`、`CoverSizes.playerBar/playerSheet`、`PlayerBarSizes`（DESIGN.md 第 8 节）
- 测试：队列 17 个、播放器 14 个、界面 3 个。check 通过（339 个测试）
- 用户在 Windows 和手机上试了 8 项「都没问题」→ 勾选 P2-6
- 下一步：P2-7 正在播放页

### 2026-11-22 · P2-5 · 浏览（完成，用户真机确认）

- 拼音：`core/utils/pinyin.dart`，对照表从 Unicode Unihan 数据生成（`tools/dev/pinyin/gen_pinyin.py`，2.7 万字），没加依赖；Unicode 许可证放进了「开源许可」
- 侧栏子项：AppModule 新能力 `navChildren`（ARCHITECTURE 第 4 节），完整侧栏里显示在当前模块下面
- 音乐浏览：歌曲（电脑是可以点表头排序的表格）、专辑网格 → 专辑页（多碟分组）、艺人网格 → 艺人页、文件夹（一层层进）；搜索支持拼音全拼和首字母；排序记住
- 曲库在内存里分组（`LibraryIndex`，后台 isolate 算）；扫描时数据库变化合并成最多每 0.5 秒刷新一次。1 万首：分组约 160 ms（调试模式、后台），搜索约 8 ms
- 修了一个 bug：文件夹视图没有搜索框时，关页面会报错（输入框的控制器在页面关掉时才创建）
- 手机编译失败：permission_handler_android 要求 compileSdk 37，改了 `android/app/build.gradle.kts`（ADR-0010 记了）
- 用户反馈：专辑网格 → 专辑页、艺人网格 → 艺人页「有明显的割裂感」。原因：四种视图用的是不带动画的页面，详情页推进来时它不往左让开、不淡出，和新页面叠在一起。改成四种视图共用一个普通页面（固定 key，切换视图只换内容），加了回归测试
- 测试：拼音、分组、节流、页面（侧栏子项、专辑和艺人页、拼音搜索、文件夹）。check 通过（304 个测试）
- 用户在 Windows 和手机上确认「都没问题」→ 勾选 P2-5
- 下一步：P2-6 播放

### 2026-11-22 · P2-4 · 曲库（完成，用户真机确认）

- 用户同意加依赖（「可以」）：drift 2.35.4、drift_flutter、drift_dev、build_runner、audio_metadata_reader 1.8.1、permission_handler 13.0.2、charset 2.0.1 → ADR-0010。生成的数据库代码提交进仓库，`tools/dev/gen.sh` 负责生成
- 做了什么：
  - 数据库 `modules/music/library.sqlite`：`tracks` 表（v1，表结构快照在 `drift_schemas/`）
  - 扫描在后台 isolate 里做：一层层找音频文件（跳过隐藏文件夹和没权限的文件夹）→ 和数据库比大小、修改时间，只读新的和变过的 → 读标签（MP3 自己取艺人和专辑艺人）→ 封面按内容去重存到 `covers/` → 分批写进数据库，界面显示进度
  - 找不到的曲库文件夹（比如移动硬盘没插）：里面的歌先保留，页面上提示
  - 安卓权限（`core/platform/audio_access.dart`）；选文件夹改用 `pickDirectory`，安卓的 content:// 地址转成路径
  - 音乐页（临时）：空曲库引导「添加音乐文件夹」、扫描进度、全部歌曲（小封面、歌名、艺人 · 专辑、时长）
  - 设置分区「音乐」：曲库文件夹（添加 / 移除）、重新扫描（显示上次时间和歌曲数）、打开时检查新歌
- 测试：纯逻辑、扫描（增量、坏文件、找不到的文件夹）、数据库、曲库服务、页面和设置分区。check 通过（291 个测试）
- 需要用户确认的：见「待用户决定 / 确认」
- 下一步：P2-5 浏览

### 2026-11-22 · P2-3 · 公共媒体引擎服务（完成，用户真机确认）

- 用户确认 P2-2（「还不错，可以做」），第 10 节 4 个问题按推荐定下来写进了 music.md
- 加了依赖 media_kit 1.2.6、media_kit_libs_audio 1.0.7、audio_service 0.18.19、audio_service_win 0.0.6（ADR-0009 已同意，和 spike 同版本）
- `core/services/media/`：`MediaPlayer` 接口 + media_kit 实现（libmpv 第一次创建播放器时才加载，不拖慢启动）；`MediaSession` 接口 + audio_service 实现（系统按键变成 `MediaCommand`，自己不播放）；`MediaBackend.start()` 在 main.dart 里调用，不等系统准备好
- 平台：安卓 manifest（前台服务、媒体按键接收器）、`MainActivity` 改继承 `AudioServiceActivity`；`windows/CMakeLists.txt` 加两个编译开关
- 开发用测试页「媒体引擎」（设置 → 关于，只在调试版）：选文件、播放暂停、上一首下一首、拖进度、音量、状态和最近一次系统操作
- 测试：系统媒体控制的桥（按键 → 命令、状态 → 系统）、测试页（假的播放器）；`test/helpers/fake_media.dart` 给以后的模块测试用。check 通过（266 个测试）
- 需要用户确认的：见「待用户决定 / 确认」
- 下一步：P2-4 曲库（drift、扫描、读标签，要先跟用户说明 drift 和权限的包）

### 2026-11-22 · P2-2 · 音乐模块文档和界面原型（完成）

- 删掉了临时的示例模块 demo（连同测试、文档、文案）；`settleIo` 挪到 `test/helpers/io_harness.dart`，check 通过（259 个测试）
- 写了 `docs/modules/music.md`：功能范围、页面和交互、对外提供（含新的外壳挂件能力）、数据表（缓存和用户数据分开，歌单收藏用 `track_key`）、权限、性能目标、测试要点、4 个待拍板的问题
- 做了可点击原型（Design 画布）：桌面 + 手机，曲库五种视图、专辑/艺人/歌单页、排序和搜索、迷你播放条、正在播放页（封面取色流动背景 + 滚动歌词）、播放队列、扫描中和空曲库状态。图标是从项目自带的 Phosphor 字体里提取的，和 App 一致
- 下一步：用户确认后做 P2-3 公共媒体引擎服务

### 2026-11-22 · P2-1 · 播放引擎技术验证（完成）

- 做了什么：在本地分支 `spike/p2-1` 写了验证页（示例模块里，不合并），对比 media_kit 和 just_audio，接了 audio_service(+_win) 和 audio_metadata_reader
- 踩到的坑：VS 2026 编译 audio_service_win、just_audio_windows 报 STL1011（弃用的 experimental/coroutine）和 C4819（中文代码页），在 `windows/CMakeLists.txt` 加两个开关绕过（ADR-0009 记了写法）
- 结果：media_kit 在 Windows 和手机上全部没问题（各格式、拖进度、后台、通知栏、锁屏、媒体卡片、媒体键）；just_audio 在 Windows 上中文路径打不开，还会多登记一条媒体卡片
- 体积：libmpv 让 Windows 正式版多约 15 MB、APK 多 7 MB；冷启动、内存基本没变
- 决定：写成 ADR-0009，用户同意 → 勾选 P2-1
- 下一步：删掉示例模块，然后 P2-2 写音乐模块文档

### 更早的记录（摘要）

- 2026-11-22 · P1-12：性能基线（Windows 冷启动 871 ms、安卓 483 ms，见上表）；发现 Windows 正式版混进调试版的 kernel_blob.bin，修了测量脚本；用户确认掉帧没问题，打 tag `phase-1`，**Phase 1 完成**
- 2026-11-21 · P1-11：国际化框架（gen-l10n，ADR-0008，文案都在 `app_zh.arb`）；material_ui 要用自己的 `appLocalizationsDelegates`
- 2026-11-21 · P1-10：示例模块 demo（只在调试版登记，Phase 2 开始后删掉了）；修了命令里弹轻提示找不到 Overlay 的 bug；发现测试里真读写文件要 `tester.runAsync`
- 2026-11-20 · P1-9：命令面板和全局快捷键（Ctrl+K）、模块的命令和内容搜索；修了「Windows 原生」窗口按钮被搜索框挤到中间的问题
- 2026-11-20 · P1-8：首页模块（固定在导航最上面）和小组件协议 `homeWidgets`（网格、等高行、按需初始化模块）
- 2026-11-20 · 修 P1-7 用户反馈的三个问题（裁剪背景图、切换不露缝、有背景图时材质变灰）
- 2026-11-20 · P1-7：设置模块（外观、窗口材质、背景图裁剪、模块开关和排序、关于和开源许可），之后修了用户反馈的三个问题
- 2026-11-20 · P1-6：修了两个窗口材质问题（亚克力下侧栏不透明、切换材质时闪黑），用户确认后 P1-6 完成
- 2026-11-20 · P1-6：桌面窗口（window_manager 0.5，记住窗口位置大小、自绘标题栏和窗口按钮、云母 / 亚克力 / 透明材质；ADR-0006 说明为什么不升 0.6）
- 2026-11-20 · 修复：切换主题、密度时卡顿 → 换色改成「截图淡出」（`app/theme_crossfade.dart`），密度、圆角、毛玻璃直接生效；AnimatedSurface 只在交互状态变化时播放渐变
- 2026-11-20 · P1-5：响应式外壳（完整侧栏 / 图标侧栏 / 手机 Dock，StatefulShellRoute 分支保留状态，页面切换动画写在主题里），四个占位模块
- 2026-11-20 · P1-4：模块协议（设置服务带模块前缀、数据目录、AppModule / ModuleRegistry / ModuleLayout / ModuleRuntime 懒初始化、ModuleGate），路由由模块清单生成
- 2026-11-20 · P1-3：基础组件（Pressable、Surface / GlassPanel、按钮、列表行、开关、分段控件、输入框、Sheet、菜单、轻提示）；图标改用自带 Phosphor 字体（ADR-0005）
- 2026-11-20 · P1-2：设计 tokens 和浅色 / 深色主题（`context.tokens`）、Inter 字体、强调色派生算法（和原型结果一致）；想法池记下「一切皆模块 + 创意工坊」
- 2026-11-19 · P1-1：可点击的界面原型（https://claude.ai/artifact/GRqBYjumDPpscbco6qvbxb）定稿，加了「背景与透明」设置，定稿值写进 DESIGN.md
- 2026-11-19 · 规划：确定方向（macOS 风格模块化工具箱，Windows / 安卓先做）和技术（Flutter、编译期内置模块、本地优先，ADR-0001 到 0004），建好文档体系
- 2026-11-19 · P0-8、P0-9：Windows 和安卓（22011211C）上都跑起来了，打 tag `phase-0`，Phase 0 完成
- 2026-11-19 · P0-2：用户在 Windows 上装好了 Flutter 和安卓 SDK
- 2026-11-19 · P0-3 到 P0-7：搭好项目骨架（目录结构、依赖、日志、架构检查测试、tools/dev 镜像脚本）
- 2026-11-19 · P0-1：定名 Mosaic（包名 `mosaic`、应用 ID `com.mosaic.mosaic`，上架前要确认没被占用）；Flutter 统一 3.50.0；用户授权 AI 直接提交（推送要先问）；加了提交格式检查钩子和 SETUP.md
