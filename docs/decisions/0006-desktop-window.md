# ADR-0006 桌面窗口：window_manager 0.5.2 + 自己写 Windows 窗口材质

- 状态：已采纳（Windows 上的实际效果待用户验证）
- 日期：2026-11-20

## 背景
P1-6 要做：无边框窗口 + 自绘标题栏、窗口按钮（mac 圆点 / Windows 原生）、记住窗口大小和位置、
窗口材质（不透明 / 云母 / 亚克力 / 透明，DESIGN.md 7.3）。ROADMAP 要求先验证用哪个包，结论写成 ADR。

调查的候选（2026-11-20）：

| 方案 | 情况 |
|---|---|
| window_manager 0.7.0 | 8 天前发布，0.6 起改用 nativeapi 架构，自带云母/亚克力（`VisualEffect`）。但它的 cnativeapi 会在**每个平台**的编译时构建一整套 C++ 原生库，包括安卓。实测：装上后 AI 端在 Linux 上的 `flutter test` 全部失败（缺 GTK 开发库）；安卓安装包会多一个用不上的原生库；新架构才发布三周 |
| window_manager 0.5.2 | 2026-07 发布，每月约 100 万次下载，MIT。只有 Windows/macOS/Linux 原生代码，安卓不受影响。实测在 Flutter 3.50 上能编译，静态检查 0 个问题。没有窗口材质。引用了 Flutter 3.47 起弃用的 `material.dart`（现在还能用） |
| flutter_acrylic 1.1.4 | 专门做窗口材质，但代码仓库 2024-06 以后没有更新，27 个问题没人处理 |
| bitsdojo_window 0.1.6 | 2023-12 以后没有更新 |

## 决定
1. 用 **window_manager ^0.5.2**（以及它用到的 **screen_retriever ^0.2.2**，我们直接用它判断屏幕位置）做窗口控制
2. 窗口材质**自己写**：`windows/runner/window_effect.cpp`（约 200 行 C++），通过 `mosaic/window_effect` 通道调用系统接口
   - Windows 11 22H2+：`DWMWA_SYSTEMBACKDROP_TYPE`（云母、亚克力）
   - Windows 11 21H2：`DWMWA_MICA_EFFECT`（只有云母）
   - Windows 10 1803+：`SetWindowCompositionAttribute`（亚克力、透明，系统未公开的接口，flutter_acrylic 用的也是它）
   - 不支持的组合退回「不透明」，Dart 端拿到实际生效的材质，再决定外壳要不要画底色
   - **切换顺序（2026-11-20 补充，修闪黑）**：窗口任何时候都不能「既没有材质、App 又画透明」，否则露出黑色。
     所以原生端先打开新材质再关旧的（云母 ↔ 亚克力直接改类型，不经过「无」）；
     变成透出桌面时，系统材质先设好、等约 50ms 显示出来，App 才变透明；变成不透明时，App 先画实色底、等这一帧显示出来，才去掉材质。
     Dart 端的请求排队一个一个处理（`app/app.dart`）
   - **启动时的深浅色（2026-12-01 补充，待用户确认）**：用户发现启动时浅色窗口底下的材质是深色的，切一次深色再切回来才对。
     推测系统材质只在「深色」开关（`DWMWA_USE_IMMERSIVE_DARK_MODE`）真的变了时才换深浅色，而启动时设的值和窗口创建时一样。
     所以每次打开系统材质后，原生端把开关先设成相反的值再设回来
3. 窗口按钮、标题栏全部自己画（`app/shell/window_controls.dart`）；macOS 保留系统红绿灯（Phase 6 再细调），macOS 的 vibrancy 也放到 Phase 6
4. Windows 原生工程不再在第一帧时自己显示窗口，改由 Dart 端恢复位置和大小之后再显示（避免窗口先出现在默认位置再跳过去）

## 理由
- 0.5.2 稳定、用的人多、对安卓和 AI 测试环境没有影响
- 窗口材质只是调用几个系统接口，自己写几十行比引入一个没人维护的包更可控（CONVENTIONS 第 8 节：能自己写几十行就别加）
- 自绘窗口按钮本来就是设计要求（mac 圆点 / Windows 原生两种样式）

## 代价与风险
- 0.5.2 引用了弃用的 `material.dart`：以后某个 Flutter 版本删掉它时，要升级到 window_manager 0.6+（那时 nativeapi 应该也更成熟了，再评估它对测试环境的影响）
- Windows 原生代码 AI 端编译不了，只能在 Windows 上验证；C++ 文件只能用 ASCII 字符（编译选项是 `/W4 /WX`，没开 UTF-8，见 CONVENTIONS 第 1 节）
- `SetWindowCompositionAttribute` 是未公开接口，Windows 10 上亚克力拖动窗口时可能会卡（DESIGN.md 7.3 已注明）
- Flutter 在 Windows 上透明绘制要和系统材质配合，需要在真机上确认没有黑底

## 考虑过的其他方案
- **window_manager 0.7.0**：功能最全，但会破坏 AI 端测试环境、给安卓加原生库，暂不采用
- **flutter_acrylic**：没人维护
- **完全自己写窗口控制（不用 window_manager）**：无边框窗口要处理很多系统细节（拖动、缩放边框、贴靠布局、最大化时的边距），不值得
