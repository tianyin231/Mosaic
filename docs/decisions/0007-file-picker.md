# ADR-0007 选择本地文件：file_picker

- 状态：已采纳
- 日期：2026-11-20

## 背景
P1-7 的设置页要让用户选一张自己的图片当背景（DESIGN.md 7.2）。Flutter 本身没有「打开文件」对话框，需要调用各平台的系统选择器。
以后的文件查看器（P3）、音乐模块导入文件夹（P2）也会用到。

## 决定
用 **file_picker ^13.4.0**（用户 2026-11-20 同意）。

- 选单个文件：`FilePicker.pickFile(type: FileType.image)`，返回 `PlatformFile?`（取消时是 null），再用 `readAsBytes()` 读内容
- 只在模块的界面代码里调用；拿到字节后交给 core 里的服务处理（比如背景图：`core/services/background_image.dart` 负责缩小和保存）

## 理由
- 用的人最多（30 天下载 500 多万次，pub 评分 150/160），一直有人维护，四个目标平台都支持
- **Windows、Linux 端是纯 Dart 实现**（Windows 用 FFI 调系统对话框，Linux 用 D-Bus），不用编译 C++，不会像 window_manager 0.6+ 那样拖垮 AI 端的测试（ADR-0006）
- 安卓用系统的文件选择器（Storage Access Framework），**不需要申请存储权限**，也不用改 AndroidManifest

## 代价与风险
- 13.x 的 API 和网上大多数教程（旧版）不一样：旧版是 `FilePicker.platform.pickFiles(withData: true)`，新版是静态方法 `FilePicker.pickFile()` / `pickFiles()`，结果是 `PlatformFile`，要自己 `readAsBytes()`。已记进 AGENTS.md「容易写错的地方」
- 安卓上如果以后自己改写了 MainActivity 的 `onActivityResult`，必须调用 `super`，否则选文件会没反应（android_file_picker 的 README）
- 安卓上 `initialDirectory` 不起作用
- 新增的间接依赖：win32、ffi、dbus、xml、cross_file 等

## 考虑过的其他方案
- **file_selector**（Flutter 官方）：桌面端每个平台是原生插件（Windows 是 C++），AI 端测试环境同样要编译原生代码；安卓端选图片的体验不如系统图库
- **image_picker**（Flutter 官方）：只适合手机相册，桌面端支持有限
- **自己写**：要分别调用 Windows 的 IFileOpenDialog、安卓的 SAF、macOS 的 NSOpenPanel，工作量大，不值得
