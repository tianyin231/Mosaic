# ADR-0012 打包：Windows 安装包、安卓签名，开发版和日常版分开

- 状态：已采纳
- 日期：2026-11-25

## 背景

P2-13 要把 Mosaic 做成能长期日常用的版本：Windows 上 Flutter 编译出来的是一个文件夹（exe + 一堆 dll + data），不是单个程序；安卓的正式版要用自己的签名。

用户平时还会继续用 `flutter run` 开发、测试，所以要想清楚「开发时跑的」和「日常装着用的」会不会互相影响。

## 决定

1. **Windows 安装包用 Inno Setup 6**（`windows/installer/mosaic.iss`，由 `tools/release/build-windows.ps1` 调用）
   - 只给当前用户装（`PrivilegesRequired=lowest`，装在 `%LOCALAPPDATA%\Programs\Mosaic`），不弹管理员权限
   - `AppId` 固定，新安装包直接覆盖升级；升级前删掉旧的 `{app}\data`（App 自带的资源，不是用户数据）
   - 把 VC++ 运行库的 3 个 dll（msvcp140、vcruntime140、vcruntime140_1）放进安装包，别的电脑没装运行库也能打开
   - Inno Setup 自带简体中文时安装界面用中文，否则英文
2. **安卓正式版用自己的签名**：签名信息放在 `android/key.properties`（UTF-8、不带 BOM，路径里可以有中文）（不提交，`tools/dev/_mirror.sh` 也不同步到 AI 的镜像目录），签名文件放在项目外面，由 `tools/release/android-key.ps1` 生成。没有 `key.properties` 时调试版照常编译，只有正式版会报错
3. **开发版和日常版是两个 App，数据分开**：
   - 安卓：debug 和 profile 版的 ID 是 `com.mosaic.mosaic.dev`，名字是「Mosaic Dev」。用 `androidComponents.onVariants` 设，不用 `buildTypes` 里的 `applicationIdSuffix`：Flutter 会把 App 的 profile 构建类型抄给每个插件库，库不允许有这个属性（2026-11-25 第一次打包时编译失败才发现）
   - Windows：调试版的 `ProductName` 是 `mosaic-dev`（`Runner.rc` 里按 `_DEBUG` 区分），数据在 `%APPDATA%\com.mosaic\mosaic-dev`；窗口标题「Mosaic Dev」。正式版和 profile 版还是 `mosaic`，所以以前积累的数据归日常版
4. **APK 只编 arm64、不拆分**（`--target-platform android-arm64`，再加 `defaultConfig.ndk.abiFilters = arm64-v8a`）。测性能的脚本也这样编，保证版本编号一致。只写 `--target-platform` 不够：它只管 Flutter 自己的库，插件的原生库（media_kit 的 libmpv）还是三种 CPU 各一份，APK 是 42 MB；加上 abiFilters 后应该回到 25 MB 左右
5. **正式版的代码压缩（R8）**：Flutter 只在 release 打开，调试版和 profile 版测不出它的问题。`android/app/proguard-rules.pro` 保留 media_kit 的 Java 辅助类（原生代码按名字调用它）和 audio_service
6. **版本号**：`pubspec.yaml` 的 `x.y.z+n`，x.y 跟着阶段走（Phase 2 = 0.2），`n` 每次给手机打包都要变大

## 理由

- **Inno Setup**：免费、成熟，Flutter 社区做 Windows 安装包最常用；生成普通的 `setup.exe`，双击安装、开始菜单有图标、能卸载。只是 Windows 上的打包工具，不进 App 的依赖
- **只给当前用户装**：个人工具，不需要所有账户共用；省掉管理员确认，升级也更顺
- **开发版和日常版分开**：
  - 安卓上两种签名不一样，用同一个 ID 的话，`flutter run` 会先把正式版卸载掉（数据跟着没了）。测性能的脚本以前也是这样悄悄换来换去
  - Windows 上数据目录由 exe 里的 `CompanyName` + `ProductName` 决定（path_provider_windows、shared_preferences 都用它）。共用一份数据时，开发版先升级了数据库（比如以后的 v3），日常版（还是 v2）再打开就会出错；开发时的试验设置也会带到日常版里
- **只编 arm64**：用户的手机是 arm64，近几年的安卓手机都是；体积比全架构的 APK 小一半多。拆分的 APK 会自动给版本编号加 2000，和不拆分的混着装会变成「降级」装不上，所以统一不拆分

## 代价与风险

- **签名文件和密码丢了，手机上的正式版就没法升级**，只能卸载重装（数据清空）。`docs/RELEASE.md` 和生成脚本里都反复提醒备份
- **第一次在手机上装正式版**要先卸载以前 `flutter run` 装的调试版（签名不同），手机上的测试数据会清空。只有这一次
- 开发版第一次打开是空的，要重新添加音乐文件夹（两个平台都是）
- **`Runner.rc` 里的 `CompanyName`、`ProductName` 以后不能改**，改了日常版就找不到原来的数据（已在文件里写了注释、记进 AGENTS）
- Windows 调试版靠 `_DEBUG` 宏区分数据目录：如果 Windows 的资源编译器拿不到这个宏，调试版会和日常版共用数据（和以前一样，不会更糟），用户检查 `%APPDATA%\com.mosaic` 下有没有 `mosaic-dev` 就知道
- 安装包没有代码签名，别的电脑第一次运行时 SmartScreen 会提示，要点「仍要运行」。买代码签名证书以后再说
- R8 的保留规则是按现在的插件写的，以后加了用 JNI / 反射的安卓插件，要在正式版上实测

## 考虑过的其他方案

- **MSIX**（微软商店那种格式）：自己装要先信任证书，麻烦；对桌面程序的文件访问也有限制
- **直接打包成 zip（绿色版）**：没有开始菜单图标、没有卸载，升级要手动覆盖
- **全架构 APK 或按架构拆分**：见上面「只编 arm64」
- **开发版和日常版共用数据**：省得重新添加文件夹，但有上面说的数据库版本冲突和安卓被卸载的问题
