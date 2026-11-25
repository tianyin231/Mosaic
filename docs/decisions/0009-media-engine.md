# ADR-0009 播放引擎、系统媒体控制和标签读取

- 状态：已采纳
- 日期：2026-11-22

## 背景

Phase 2 要做本地音乐播放器，Phase 4 要做视频播放器，所以要选一个播放引擎、一套系统媒体控制方案（安卓的通知栏和锁屏、Windows 的媒体卡片和媒体键），以及一个读取标签和封面的库。

P2-1 在分支 `spike/p2-1` 上做了一个验证页（不合并），用户在 Windows（i7-12700H）和手机（22011211C，Android 16）上实测了 mp3、flac、m4a、wav、ogg。

## 决定

| 用途 | 选定的包（验证时的版本） |
|---|---|
| 播放引擎 | `media_kit` 1.2.6 + `media_kit_libs_audio` 1.0.7（内核是 libmpv） |
| 系统媒体控制 | `audio_service` 0.18.19（安卓） + `audio_service_win` 0.0.6（Windows） |
| 标签和封面 | `audio_metadata_reader` 1.8.1（纯 Dart，放进 isolate 读） |

P2-3 在 `core/services/media` 里把它们包一层，模块只用自己的接口，不直接 import 这些包。音乐先用 `media_kit_libs_audio`，到视频模块（Phase 4）再换成 `media_kit_libs_video`。

## 理由

- **media_kit**：两个平台上每种格式都能放，拖进度准，后台播放正常，中文路径没问题。音乐和视频可以用同一个引擎。
- **audio_service**：安卓上通知栏、锁屏都有歌名、封面、上一首/播放暂停/下一首，按钮都能用。它是 Flutter 里做这件事最常用的包。
- **audio_service_win**：它是 audio_service 在 Windows 上的实现，代码不用分平台写。Windows 媒体卡片上有歌名和封面，键盘媒体键也能用。
- **audio_metadata_reader**：纯 Dart，不用编译原生代码，两个平台都一样。中文标签、封面、时长都能正确读出来。

## 代价与风险

- **体积**：libmpv 让 Windows 正式版文件夹从约 30 MB 涨到 45.8 MB（`libmpv-2.dll` 14.8 MB），让安卓 APK（arm64）从 18.5 MB 涨到 25.5 MB（`libmpv.so` 5.9 MB）。冷启动和空闲内存基本没变（见 PROGRESS「性能基线」）。视频模块也用它，所以这份体积由两个模块分摊。
- **media_kit 发版慢**：pub 上最新版是 2025-12 发的，仓库到 2026-08 还有提交。有一个还没合并的 PR 是「适配 Flutter 3.44+」，以后升级 Flutter 时可能踩坑。万一它停止维护，就换别的引擎；因为有 `core/services/media` 这一层，换引擎只用改这一层。
- **Windows 编译要加两个开关**：`audio_service_win` 用了 C++/WinRT，在 C++17 下会引入 `<experimental/coroutine>`。VS 2026（MSVC 14.52）把这个弃用写法直接当成错误（STL1011）。P2-3 加这个包时，要同时在 `windows/CMakeLists.txt` 里、`include(flutter/generated_plugins.cmake)` 之前加上：
  ```cmake
  add_compile_definitions(_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS)
  add_compile_options(/utf-8)
  ```
  微软说以后会彻底删掉这个写法。到时候如果 `audio_service_win` 还没更新，就要自己 fork 修，或者换成别的 SMTC 方案。
- 安卓要在 manifest 里登记 AudioService 服务、MediaButtonReceiver 和前台服务权限，`MainActivity` 要改成继承 `AudioServiceActivity`。具体写法照 spike 分支上的提交 eb8f398（分支已删，留在 tag `archive/spike-p2-1`）。

## 考虑过的其他方案

- **just_audio**（+ just_audio_windows）：体积很小（用系统自带的解码，插件不到 1 MB）。但在 Windows 上，**路径里有中文的文件打不开**（报「系统找不到指定的路径」），所以一直放不出声音。它还会自己往 Windows 媒体卡片里登记一条只显示路径的记录，和 audio_service_win 的那条重复。另外它也要靠上面那两个编译开关才能编译过。所以没选。
- **smtc_windows**：最近一次更新是 2025-08，而且编译要装 Rust。所以没选。
- **metadata_god**：要编译 Rust 原生代码。纯 Dart 的 audio_metadata_reader 已经够用。
