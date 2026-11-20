# 开发进度

> 每次会话结束时都要更新。「当前状态」这一节必须永远是最新的。
> 会话日志里，新的记录写在最上面。超过 15 条后，把老的记录压缩成一行摘要。

## 当前状态

- **当前阶段：** Phase 1 · 外壳与设计系统（进行中）
- **下一个任务：** **P1-5** 响应式外壳（宽屏完整侧栏、中屏图标侧栏、窄屏底部 Dock，页面切换动画）
- **Flutter 版本：** 3.50.0 / Dart 3.14.0（AI 环境和 Windows 都已安装）
- **最近一次验证：**
  - 2026-11-20 Linux 镜像目录：`bash tools/dev/check.sh` 全部通过（analyze 0 个问题，test 121/121）
  - 2026-11-19（P0 时）：
    - Windows：`flutter run -d windows` 成功（编出了 `mosaic.exe`）
    - 安卓：在 22011211C（Android 16 / API 36）上 `flutter run` 成功

## 待用户决定 / 确认

- [ ] P1-4 改了启动流程（启动前先读设置、找数据目录）：确认 Windows 和安卓都还能正常打开，没有报错。界面上没有新东西
- [ ] P1-2、P1-3 的真机检查（pubspec.yaml 改了，加了字体，先跑一次 `flutter pub get`）。打开后首页是「组件预览」，在 Windows 和安卓上各看一遍：
  1. 文字：英文和数字是 Inter，汉字正常（Windows 上应该是微软雅黑），没有方框或日文字形
  2. 图标都能显示（不是方框或问号）
  3. 外观：点「浅色 / 深色」整页切换，有渐变过渡；换强调色、密度、圆角、毛玻璃，组件跟着变
  4. 按钮和图标按钮：鼠标悬停变色（Windows）、按下有轻微缩小再弹回；图标按钮停一会儿出现文字提示
  5. 开关：可以点，也可以按住滑块左右拖；分段控件的选中块滑动顺滑
  6. 输入框：点进去有蓝色焦点框，输入后出现清空按钮
  7. 毛玻璃区块：底部那条玻璃能透出后面模糊的彩色背景
  8. 弹出层：「打开 Sheet」（Windows 是居中弹窗，手机是从底部出来、能往下拖关闭）、「显示轻提示」、在灰色区域点右键（手机上长按）出菜单
  9. 圆角看起来顺滑（用的是连续曲率圆角，如果某个平台边缘发虚或有锯齿，告诉我，可以一键退回普通圆角）
  10. Windows 上按 Tab 键能在控件之间移动，有一圈蓝色焦点框，回车或空格能触发
- [ ] （可选）在 GitHub 建私有仓库做备份；推送前要先问用户

## 已知问题 / 技术债

- 建议用户把 Path 里的 `C:\platform-tools` 换成 `E:\Android_Studio_sdk\platform-tools`：两个不同版本的 adb 会互相抢着连手机（`flutter doctor` 有警告，不影响构建）
- 临时代码（到对应任务时替换）：
  - `lib/app/dev/`：组件预览页临时当首页，P1-5 / P1-8 之后改成从调试入口打开
  - `lib/app/router.dart`：已经由模块清单生成；首页暂时是组件预览，P1-5 加外壳（StatefulShellRoute），P1-8 换成首页模块
  - `lib/app/module_list.dart`：现在还是空的，P1-7（设置）、P1-8（首页）、P1-10（示例模块）陆续加进来
  - `lib/app/app.dart` 里 `seeThrough` 先写死为 false（窗口不透明，透明度不生效），P1-6 做窗口材质、P1-7 做背景图时接上
- 外观设置（`appearanceProvider`）现在只有默认值，重启后不保存，P1-7 做设置页时接上保存
- 中文兜底字体（微软雅黑 UI、苹方、思源黑体）只能在真机上确认（见上面的真机检查）
- 组件里有几处读屏文字直接写了中文（「清空」「关闭」「关闭菜单」），P1-11 做国际化时移进 ARB 文件
- 轻提示在手机布局下离底部的距离是估的（给 Dock 留了 96），P1-5 做好 Dock 后按实际高度调整
- Sheet 里如果放了能滚动的长列表，滚到顶部再往下拖不会关闭 Sheet（iOS 会），以后需要时再做
- 模块被关掉后马上又打开时，旧的 dispose 可能还没结束新的 init 就开始了（两者都是异步的）。现在没有模块，等有了真正用数据库的模块（P2）再看要不要加锁
- 建议：把这次用的「截图检查」做成工具（`tools/dev/` 下的脚本）：在 Linux 测试环境里加载真实字体，把页面渲染成 PNG，AI 自己能先看一眼界面效果。这次是临时在镜像目录里做的，没有提交
- `lib/` 下的空目录用 `.gitkeep` 占位，目录里有了真正的文件就删掉对应的 `.gitkeep`

## 性能基线

| 日期 | 阶段 | 平台 | 冷启动 | 空闲内存 | 安装包体积 | 备注 |
|---|---|---|---|---|---|---|
| | | | | | | 调试版的体积没有参考价值（安卓调试版 APK 有 94 MB），所以第一条正式版基线放到 P1-12 记录 |

## 会话日志

<!--
每条记录的格式：
### YYYY-MM-DD · 任务编号 · 一句话标题
- 做了什么：
- 没做完 / 留下的问题：
- 需要用户确认的：
- 下一步：
-->

### 2026-11-20 · P1-4 · 模块协议

- 做了什么：
  - `core/services/settings/`：设置服务。每个模块拿到的设置自动加上自己的前缀（`music.shuffle`），互不干扰；类型对不上时当没有值；系统存储打不开时退回内存存储，保证 App 能启动
  - `core/services/app_paths.dart`：应用数据目录和每个模块的数据目录
  - `core/module/`：AppModule（模块的统一写法）、ModuleContext（交给模块的工具箱）、ModuleRegistry（启动时检查模块清单写没写错）、ModuleLayout（开关和顺序，保存后重启能恢复）、ModuleRuntime（懒初始化、失败可重试、关掉时释放）
  - `app/router.dart`：路由由模块清单生成；被关掉的模块的页面会重定向到首页，正在看的模块被关掉时自动回首页
  - `app/shell/module_gate.dart`：模块页面先初始化再显示，失败时显示「重试」
  - `main.dart` 改成启动前先准备好设置、数据目录和模块清单
  - 测试 95 → 121 个；用假模块测了懒初始化、失败重试、开关保存和恢复、保存的数据被改坏时也能恢复、路由重定向
- 做的决定：
  - AppModule 现在只有基本能力（名字、图标、路由、init/dispose），首页小组件、命令、搜索、「用…打开」等到对应任务时再加（都是带默认实现的可选项，已有模块不用改）。避免现在就定死还没用到的接口
  - 开关状态保存的是「被关掉的模块」和「完整顺序」：新加的模块自动按它的默认值出现，不会因为旧的保存数据而丢失
- 界面上没有变化；真正的模块（首页、设置、示例模块）在后面的任务里加
- 下一步：P1-5 响应式外壳

### 2026-11-20 · P1-3 · 基础组件

- 做了什么：
  - 图标：phosphor_flutter 和 Flutter 3.50 不兼容（`IconData` 变成了 final class），改为自带 Phosphor 官方字体 + 脚本生成 `AppIcons`，写了 ADR-0005
  - `lib/design/components/`：Pressable（统一的点击底层）、AppSurface / GlassPanel、AppButton、AppIconButton、AppListTile、AppSwitch、SegmentedControl、AppTextField、showAppSheet、AppContextMenu、AppToast。悬停、按下、禁用、键盘焦点四种状态都有
  - 组件尺寸照原型（按钮 32、开关 40×24、分段控件 26+4……），手机上可点的都放大到 44；写进 DESIGN.md 第 14 节
  - tokens 补充：dangerInk、knob、accentFillHover/Pressed、Sheet 和浮层的动画时长和曲线（原型里的 460ms / 240ms）
  - 组件预览页临时当首页，页面上能直接改外观设置
  - 新增 `AppDefaults`：App 外层提供默认文字样式（不用 Scaffold 时，Flutter 会把文字显示成红字黄下划线，截图时发现的）
  - 测试从 52 个增加到 95 个，覆盖点击、悬停、拖动、键盘、读屏、弹出和关闭
  - 在 Linux 测试环境里加载真实字体把预览页渲染成截图检查过：浅色/深色 × 电脑/手机，以及菜单、Sheet、弹窗的样子
- 遇到的问题：
  - Flutter 的悬停回调在「触屏模式」下不触发，改成直接监听鼠标进出
  - 组件被移除时手势会补发「取消」，那时不能再刷新界面，已处理
- 需要用户确认的：见上面「待用户决定 / 确认」
- 下一步：P1-4 模块协议

### 2026-11-20 · P1-2 · 设计 tokens 和浅色/深色主题

- 用户确认：原型里的「背景与透明」效果没问题
- 用户提出远期想法「一切皆模块 + 创意工坊（以后可能联网，比如第三方客户端）」：只记录、不实现。写进了 ROADMAP 想法池，并在 ADR-0002 末尾加了「后续」说明
- 做了什么：
  - `lib/design/tokens/`：颜色、字体、间距和密度、圆角、阴影、动效（弹簧）、毛玻璃、布局断点、图标尺寸、强调色预设
  - `lib/design/theme/`：`AppTheme.build()` 生成主题；`AppTokens`（ThemeExtension）挂在主题上，界面里用 `context.tokens` 取；`appearanceProvider` 存外观设置（纯数据，以后好导出成主题文件）
  - `lib/core/platform/form_factor.dart`：设备形态（电脑/手机）
  - 打包 Inter 字体（4 个字重，约 1.6 MB），许可证登记到「关于」页的开源许可里
  - 强调色的派生算法（按钮底色、按钮文字、当文字用的颜色）照搬原型的 JS 代码，测试里用原型算出的 10 种预设 × 浅色/深色共 20 组结果做标准答案，全部一致
  - 主题切换的过渡动画用 standard（220ms）
- 做的决定（已写进 DESIGN.md）：
  - 字号按设备形态区分（Windows/macOS 用电脑档，安卓/iOS 用手机档），导航布局仍按窗口宽度区分
  - 卡片描边照原型用浅色黑 5%、深色白 6%（DESIGN 原来写的是 separator，和原型对不上）；补记了分段控件选中块的颜色和阴影
- 发现的坑（已写进 DESIGN.md 第 6 节，P1-3 要处理）：Flutter 的 BoxShadow 会画在组件下面，半透明组件会被阴影弄脏，CSS 不会
- 没有加新的依赖包
- 需要用户确认的：见上面「待用户决定 / 确认」
- 下一步：P1-3 基础组件

### 2026-11-19 · P1-1 · 视觉方案定稿

- 用户反馈：效果不错，希望再加透明度选项（尤其是 Windows 版）、自定义背景图和模糊效果，加完就采用这个方案
- 做了什么：
  - 原型新增「背景与透明」：窗口材质（不透明/云母/亚克力/透明）、透明度（0–90%）、背景图（无/两张预设/本地图片）、背景图模糊（0–40）。原来的「毛玻璃强度」改名「浮层毛玻璃」
  - 和用户说明了限制：Windows 系统材质的模糊强度由系统决定，App 调不了，所以只有浮层和背景图的模糊可以调
  - 修正强调色按钮的文字颜色规则：优先白字，只有浅色的强调色才用深色字（深色模式下的蓝按钮之前是黑字，很别扭）
  - 在本机用 Node 跑了原型脚本的 5 组状态，确认模板引用的值都存在、点击处理不报错（真正的显示效果仍需用户确认）
  - DESIGN.md 写入定稿值（第 2、4、5、6、7、11 节）；ROADMAP 的 P1-6、P1-7 补充了这些设置；file_picker 提前到 P1（选背景图要用）
- 下一步：P1-2

### 2026-11-19 · P1-1 · 做好可点击的界面原型

- 做了什么：用 Design 画布做了原型（https://claude.ai/artifact/GRqBYjumDPpscbco6qvbxb），电脑版和手机版并排放
  - 能点：侧栏/Dock 切换模块、音乐列表点歌播放、电脑版命令面板（点搜索框）、手机版正在播放页（点迷你播放条）、验证码复制、模块开关
  - 能调（原型里的「设置」页或画布的 Tweaks 面板）：浅色/深色、强调色、毛玻璃强度、圆角、界面密度、窗口按钮、壁纸
  - 数值用的是 DESIGN.md 的初版；图标是从官方包下载的 Phosphor 原始路径
  - 新增一条设计细节：强调色按钮上的文字，如果白字和黑字都达不到 4.5:1 的对比度（比如默认的蓝色），就把按钮底色稍微压暗一点
- 下一步：等用户反馈 → 把定稿值写回 DESIGN.md → P1-2

### 2026-11-19 · P0-8、P0-9 · 两个平台都跑起来了，Phase 0 完成

- 做了什么：
  - Windows：`flutter run -d windows` 一次就成功了
  - 安卓：中间遇到两个问题，都解决了，原因和解决办法写在 SETUP.md 的「安卓构建常见问题」里
    1. Flutter 把 SDK 认成了 `C:\`。原因是没设置 `ANDROID_HOME`，Flutter 根据 Path 里的 `C:\platform-tools\adb.exe` 去猜了位置。用 `flutter config --android-sdk E:\Android_Studio_sdk` 解决
    2. NDK 28.2.13676358 没法自动安装：Gradle 调用的新版 Android 命令行工具不认这种包名。用户在 Android Studio 的 SDK Manager 里手动装上了 NDK 和 CMake
  - 为什么一定要 NDK：`path_provider_android` 和 `shared_preferences_android` 都依赖 `jni`，它要在安卓上编译 C++ 代码
  - 新增 `tools/dev/check.sh` 和 `tools/dev/pub.sh`：AI 端在 Linux 本地的镜像目录里检查和改依赖，不再改动 Windows 正在用的 `.dart_tool/`。这样之前记下的「Linux 端建不了符号链接」的风险也一并解决了
  - 打了 tag `phase-0`
- 下一步：P1-1。建议开一个新会话再开始 Phase 1

### 2026-11-19 · P0-2 · Windows 环境就绪（用户报告）

- 用户报告：`flutter doctor -v` 的 Flutter、Windows、Visual Studio、Android 几项都通过了
  - Flutter 3.50.0 / Dart 3.14.0，用的是 `E:\flutter\flutter` 下已有的 SDK，已加入用户 Path（没有用一键脚本）
  - 编译工具：Visual Studio Build Tools（使用 C++ 的桌面开发）
  - Android SDK 在 `E:\Android_Studio_sdk`，补齐了命令行工具和 API 36，许可已同意
- AI 没法直接核实：项目里还没有 Windows 端留下的记录。等 P0-8 运行后，再通过编译产物核对
- 下一步：P0-8

### 2026-11-19 · P0-3 到 P0-7 · 搭好项目骨架

- 做了什么：
  - P0-3：AI 环境装好了 Flutter 3.50.0，方式是从 GitHub 浅克隆。1.5 GB 的完整安装包下载太慢、超时失败了
  - P0-4：`flutter create` 生成了四个平台的项目，应用 ID `com.mosaic.mosaic`；`.gitignore` 补上了签名文件
  - P0-5：更严格的 lint 规则（strict 类型检查 + CONVENTIONS 里的规则）；按 ARCHITECTURE 建好目录；示例计数器换成了占位外壳；版本号改为 0.1.0+1
  - P0-6：依赖 flutter_riverpod 3.5.0、go_router 18.1.4、shared_preferences 2.5.6、path_provider 2.1.6、logging 1.3.0、uuid 4.6.0（material_ui 1.11.1 由模板带入）；移除了 cupertino_icons；接入了日志、ProviderScope 和路由
  - P0-7：架构守卫测试 `test/architecture_test.dart`，用 5 种故意违规的写法验证过，都能拦住
- 新发现：
  - **Flutter 3.47 起，Material 和 Cupertino 拆成了独立的包 `material_ui` / `cupertino_ui`**，旧的 import 已经弃用。已写进 AGENTS.md「容易写错的地方」
  - `flutter analyze` 会自动在 `analysis_options.yaml` 里加上排除平台目录的配置，属于正常现象
- 需要用户确认的：见上面的「待用户决定 / 确认」
- 下一步：用户完成 P0-2 → P0-8 真机运行 → P0-9

### 2026-11-19 · P0-1 · 确定名称，完善提交规范

- 做了什么：
  - 名称 **Mosaic**，Dart 包名 `mosaic`，应用 ID `com.mosaic.mosaic`
  - 用户确认：AI 环境的 `/e/codexwork/new` 就是 Windows 上的 `E:\codexwork\new`
  - 统一 Flutter 版本为 3.50.0（当时最新的 stable）
  - 用户要求经常提交，并授权 AI 直接提交（推送到远程仓库仍然要先问）
  - 重写 CONVENTIONS.md 的 Git 一节：改正了 `style` 的含义（是代码格式，不是界面样式），新增类型表和常见错误对照
  - 新增 `tools/git-hooks/commit-msg` 自动检查提交格式；Linux 端通过 includeIf 包装（详见 SETUP.md）
  - 新增 `docs/SETUP.md`：Windows 环境搭建和安卓手机调试的完整步骤
- 留下的问题：
  - 应用 ID `com.mosaic.mosaic` 自己装着用没问题；如果以后要上架应用商店，上架前要确认它没被别人占用（上架后就不能再改）
- 下一步：P0-2（用户），P0-3（AI）

### 2026-11-19 · 规划 · 建立项目方向和文档体系

- 做了什么：
  - 确定方向：macOS 风格的模块化工具箱；平台优先级是 Windows/安卓先做，macOS/iOS 后做
  - 确定技术：Flutter（ADR-0001）；编译期内置模块 + 可开关（ADR-0002）；本地优先、数据设计兼顾以后的同步（ADR-0003）；核心库选型（ADR-0004）
  - 建好文档：AGENTS.md、CLAUDE.md、README.md、docs/ 下的路线图、架构、规范、设计系统、ADR、模块模板
- 用户确认的需求：
  - 音乐先只做本地，NAS 和在线以后再说
  - 同步是附属功能，先把本地功能做好
  - 用户主要靠 AI 开发，所以需要完善的阶段划分和文档，让每个会话都能接上
- 下一步：P0-1 → P0-2
