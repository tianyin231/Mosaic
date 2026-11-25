# ADR-0010 曲库用到的包：数据库、读标签、安卓权限、GBK 解码

- 状态：已采纳（2026-11-22 用户同意：「可以」）
- 日期：2026-11-22

## 背景

P2-4 要做曲库：选文件夹、在后台扫描、读标签和封面、存进数据库，安卓上还要申请读音频的权限。另外 P2-8 的歌词要能读 GBK 编码的老 `.lrc` 文件。

## 决定

| 包 | 版本 | 用途 |
|---|---|---|
| drift、drift_flutter | 2.35.4 / 0.3.1 | 数据库（ADR-0004 早就选定），每个模块一个数据库文件 |
| drift_dev、build_runner | 2.35.3 / 2.17.1 | 只在开发时用：根据表结构生成代码，不进安装包 |
| audio_metadata_reader | 1.8.1 | 读标签、封面、内嵌歌词（ADR-0009 已选定），纯 Dart |
| permission_handler | 13.0.2 | 安卓上申请「读取音频」权限、打开系统设置页 |
| charset | 2.0.1 | GBK 解码（读老歌词）。audio_metadata_reader 本来就依赖它，所以不会额外增加体积 |

**生成的代码（`*.g.dart`）提交进仓库。** Windows 上 `flutter run` 前不用自己跑 build_runner。改了表结构，AI 端运行 `bash tools/dev/gen.sh` 重新生成，并跟代码一起提交。

## 理由

- **permission_handler**：Flutter 里申请权限最常用的包，维护勤快。「不再询问」、安卓 12 和 13 权限名称不同这些情况它都处理好了。自己写大约 50 行安卓代码，但这些边角情况都要自己踩一遍
- **charset**：本来就会跟着 audio_metadata_reader 装进来，直接用比自己生成 GBK 解码表省事，也更可靠（P2-2 原来打算自己生成，这里改了）
- **生成的代码提交进仓库**：用户在 Windows 上不用多跑一步命令；从提交记录也能看出表结构改了什么

## 代价与风险

- **sqlite3 3.x 在第一次编译时从 GitHub 下载预编译好的 SQLite**（通过 Dart 的 hooks 机制）。下载时会核对 sha256，被篡改的文件用不了。GitHub 访问不了时编译会失败（解决办法：配置 `hooks.user_defines.sqlite3.source` 用系统的 SQLite，或者换镜像，见 sqlite3 包的 `doc/hook.md`）
- sqlite3_flutter_libs 0.6.0 被一起装进来，但它现在只是一个空壳（sqlite3 3.x 不再需要它），没有影响
- audio_metadata_reader 读 MP3 时，`readMetadata` 会把「专辑艺人」（TPE2）当成艺人。我们读 MP3 时改用 `readAllMetadata` 自己取 TPE1 和 TPE2（`modules/music/data/tag_reader.dart`）
- permission_handler_android 14 要求用 **Android SDK 37 编译**：`android/app/build.gradle.kts` 里 `compileSdk = 37`（Flutter 默认是 36）。只是编译用的 SDK，minSdk、targetSdk 不变。第一次编译时 Gradle 会自动下载 SDK 37
- permission_handler_windows（Windows 上自动带进来的那一半）编译时用 nuget.exe 装 C++/WinRT。电脑上没装 nuget 时它会自己下载一份，但每次编译都打一行红字「Nuget.exe not found, trying to download or use cached version.」（没坏处）。2026-11-25 在 `windows/CMakeLists.txt` 里、插件之前先替它找好或下载好 nuget.exe（网址和校验值和插件里一样），这行字就不出了。插件升级换了 nuget 版本也没关系，只要它还是用 `find_program(NUGET nuget)` 找
- 改了表结构必须写迁移，并加迁移测试（铁律 6）。表结构的快照放在 `drift_schemas/`，用来做迁移测试

## 考虑过的其他方案

- **自己写安卓权限代码**：少一个依赖，但边角情况多，不值得
- **自己生成 GBK 解码表**：见上面的理由
- **不提交生成的代码**：每次切换分支、拉代码都要先跑 build_runner，容易忘，还会编译失败
