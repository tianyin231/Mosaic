# 开发环境搭建

> **统一版本：Flutter 3.50.0（stable）/ Dart 3.14.0**
> Windows、Linux（AI 环境）、Mac 三边必须装同一个版本。
> 升级 Flutter 要作为一个单独的任务来做：三边一起升级，并记进 PROGRESS.md。

## 一、Windows（P0-2，需要你自己操作）

按顺序做，一步做完再做下一步。遇到报错，把报错截图或复制给 AI。

### 1. 打开「开发者模式」

Flutter 的插件需要创建符号链接，Windows 必须打开开发者模式，否则之后会报错。

- 按 `Win + R`，输入 `ms-settings:developers`，回车
- 打开「开发人员模式」，弹窗点「是」

### 2. 安装 Git（已经装过就跳过）

- 在 PowerShell 里运行 `git --version`，能显示版本号就说明装过了
- 没装的话，从 https://git-scm.com/download/win 下载，安装时一路默认「下一步」

### 3. 安装 Windows 的 C++ 编译工具（必需）

Flutter 的 Windows 版有一层 C++ 外壳（`windows/runner/`），必须用微软的 C++ 编译器（MSVC）、Windows SDK 和 CMake 编译成 exe。
Android Studio 只能编译安卓版，**代替不了这一步**。App 的界面和流畅度由 Flutter 决定，跟这里装哪个版本无关。

三种情况选一种：

- **已经装过 Visual Studio**（开始菜单里搜得到「Visual Studio Installer」）：打开它 → 点已安装版本的「修改」→ 确认勾选了 **「使用 C++ 的桌面开发」** → 修改
- **没装过，推荐装「生成工具」**：只有编译器，没有编辑器，更轻。到 https://visualstudio.microsoft.com/zh-hans/downloads/ 页面下方找 **「Visual Studio 生成工具」（Build Tools for Visual Studio）**，安装时勾选 **「使用 C++ 的桌面开发」**
- 也可以装完整的 **Visual Studio Community**，效果一样，只是多了一个我们用不上的编辑器

右侧的默认组件保留，**再加一个 ATL**：切到「单个组件」页，搜索 `ATL`，勾选名字里有「**最新 MSVC**」（Latest MSVC）、**没有版本号**的那个，
VS 2026 里英文叫「C++ ATL for x64/x86 (Latest MSVC)」（组件 ID `Microsoft.VisualStudio.Component.VC.ATL`）。
**不要选带「v143」「14.44」这类版本号的**：那是给旧编译器的，装进另一个文件夹，编译时用不上（2026-12-01 踩过）。也不要选 ARM64、带「Spectre」的。
名字看不准时，用 ID 直接打开安装器（会弹出安装器，已经勾好，点「修改」）：
`& "C:\Program Files (x86)\Microsoft Visual Studio\Installer\setup.exe" modify --installPath "<VS 安装目录>" --add Microsoft.VisualStudio.Component.VC.ATL`
系统通知用的 flutter_local_notifications 要它，没有的话编译报「无法打开包括文件 atlbase.h」（ADR-0019）。
装好后可以在 PowerShell 里查：`Get-ChildItem "<VS 安装目录>\VC\Tools\MSVC\*\atlmfc\include\atlbase.h"`，
要有一个在**最新的**那个版本号文件夹里（比如 `14.52.…`）。
大约需要 6–10 GB 硬盘空间。

### 4. 安装 Flutter SDK 3.50.0

> **推荐用一键脚本。** 它会自动下载、校验、解压、配置 Path，顺便检查第 1 步的开发者模式、同意安卓许可，最后运行 flutter doctor。
> 在 PowerShell 里运行：
> ```powershell
> powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\setup\install-flutter-windows.ps1
> ```
> 默认装到 `E:\dev\flutter`，运行时可以改成别的位置；中途失败了就重新运行，已经完成的部分会跳过。
> 用了脚本，就可以跳过下面的手动步骤，以及第 5 步的第 4 小步。

**手动安装：**

1. 下载（约 1.9 GB）：
   https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.0-stable.zip
   国内网络慢的话用镜像（同一个文件）：
   https://storage.flutter-io.cn/flutter_infra_release/releases/stable/windows/flutter_windows_3.50.0-stable.zip
2. 解压到任意一个**路径里没有空格和中文**的文件夹，不一定要 C 盘，比如 `E:\dev\` 或 `C:\dev\`。解压完应该能看到 `<那个文件夹>\flutter\bin\flutter.bat`
   - 不要放在 `Program Files`（路径有空格，还需要管理员权限）、OneDrive（会去同步几万个文件）或者项目文件夹里
   - 文件很多，用 7-Zip 或 Bandizip 解压会比系统自带的快很多
3. 把 Flutter 加进 PATH：
   - 开始菜单搜索「**编辑账户的环境变量**」并打开
   - 在上半部分「用户变量」里选中 `Path` → 编辑 → 新建 → 填 `<那个文件夹>\flutter\bin`（比如 `E:\dev\flutter\bin`）→ 一路点确定
4. **关掉所有 PowerShell 窗口**，重新打开一个，运行：
   ```powershell
   flutter --version
   ```
   应该显示 `Flutter 3.50.0`
5. 关闭使用统计（可选）：`flutter config --no-analytics`

### 5. 安装 Android Studio

> 已经装过 Android Studio 的话，跳过 1、2 步，**3、4 步还是要做**。

1. 从 https://developer.android.com/studio 下载并安装
2. 第一次启动时按向导选 **Standard**，让它自动下载 Android SDK
3. 打开 Android Studio → 欢迎页的 **More Actions** → **SDK Manager** → 切到 **SDK Tools** 标签页 → 勾选 **Android SDK Command-line Tools (latest)** → Apply
4. 在 PowerShell 里运行下面这条命令，看到提问就一路输入 `y` 回车：
   ```powershell
   flutter doctor --android-licenses
   ```

### 6. 检查环境

```powershell
flutter doctor
```

把输出完整复制给 AI。需要这三项打勾 ✓：**Flutter**、**Windows Version / Visual Studio**、**Android toolchain**。
**Chrome** 那一项打叉没关系（我们不做网页版）。

### 7. 安卓手机打开 USB 调试

1. 设置 → 关于手机 → 连续点 7 次「版本号」，直到提示「已进入开发者模式」
   （小米/红米点「OS 版本」或「MIUI 版本」）
2. 设置 → 搜索「开发者选项」→ 打开 **USB 调试**
   - 小米/红米：还要打开 **USB 安装** 和 **USB 调试（安全设置）**（需要登录小米账号）
   - 其他品牌如果 App 装不上，在开发者选项里找带「USB 安装」字样的开关
3. 用数据线连上电脑，手机上弹出「允许 USB 调试吗？」→ 勾选「始终允许」→ 点允许
4. PowerShell 运行 `flutter devices`，列表里能看到你的手机就成功了

### 下载太慢或失败时

在国内网络下可以设置镜像：按第 4 步里改 Path 的方法打开环境变量窗口，在「用户变量」里**新建**两个变量：

| 变量名 | 值 |
|---|---|
| `PUB_HOSTED_URL` | `https://pub.flutter-io.cn` |
| `FLUTTER_STORAGE_BASE_URL` | `https://storage.flutter-io.cn` |

安卓构建（Gradle）下载慢的问题，等第一次构建时 AI 再帮你配置。

## 二、AI 会话环境（Linux，P0-3）

- Flutter 装在 `~/development/flutter`，PATH 写在 `~/.zshrc` 里
- 安装方式：`git clone --depth 1 --branch 3.50.0 https://github.com/flutter/flutter.git ~/development/flutter`，然后运行一次 `flutter --version`，它会自动下载 Dart SDK。
  不用 1.5 GB 的完整安装包：太慢，第一次下载时就超时失败过。`flutter --version` 显示 `channel [user-branch]` 是正常的，因为是按版本标签拉取的
- 升级到新版本（三边一起升级）：`cd ~/development/flutter && git fetch --depth 1 origin tag <新版本> && git checkout <新版本>`
- 这个环境只用来做检查和测试，不用来构建或运行 App
- 装了 clang（2026-11-26，`sudo apt-get install clang`，Debian clang 19）：pdfrx 的构建钩子要编译一小段 C 代码，Linux 上只认 clang，没有它连 `flutter test` 都跑不起来（P3-1）。`sudo` 不用密码
- **不要直接在项目文件夹里运行 `flutter` 命令。** 项目文件夹和 Windows 共用，`.dart_tool/` 里记录的是 Windows 的路径（比如 `flutterRoot: file:///E:/flutter/flutter`）。在 Linux 上一跑 flutter，就会被改成 Linux 路径，Windows 那边再运行时就可能出问题。所以：
  - `bash tools/dev/check.sh`：把项目同步到 `~/.cache/mosaic-mirror`（不包括 `.dart_tool/`、`build/` 这些生成文件），在那里跑格式检查、analyze 和 test
  - `bash tools/dev/pub.sh add <包名>`：在镜像目录里改依赖，再把 `pubspec.yaml` 和 `pubspec.lock` 拷回项目
  - `dart format lib test` 不会碰 `.dart_tool/`，可以直接在项目文件夹里跑
  - 镜像目录在 Linux 磁盘上，支持符号链接，所以也绕开了下面说的符号链接问题
- 项目文件夹在 Windows 磁盘上，Linux 这边**不能设置可执行权限，也不能创建符号链接**（git 已自动设置 `core.symlinks=false`）
- 所以提交检查钩子在 Linux 下走一个包装脚本：`.git/config` 里用 `includeIf "gitdir:/e/codexwork/new/"` 引入 `~/.config/git/mosaic-linux.gitconfig`，把 `core.hooksPath` 指向 `~/.config/git/mosaic-hooks/`（那里的 `commit-msg` 会转调项目里的 `tools/git-hooks/commit-msg`）。Windows 不匹配这个条件，直接使用 `tools/git-hooks`

## 三、Mac（Phase 7 时再补充）

- Xcode、CocoaPods、Flutter（同一个版本）

## 四、在 Windows 上第一次运行项目（P0-8）

新电脑先在存放项目的父目录执行 `git clone https://github.com/tianyin231/Mosaic.git`，默认目录名为 `Mosaic`。已有仓库可直接进入项目根目录，后续文档中的 `E:\codexwork\new` 均为原工作区示例路径。

```powershell
cd Mosaic                    # 已在项目根目录时跳过
git config core.hooksPath tools/git-hooks
flutter pub get
flutter run -d windows        # 调试版窗口显示「Mosaic Dev」，在终端按 q 退出
flutter devices               # 找到安卓手机的设备 id
flutter run -d <设备id>       # 第一次构建安卓版要下载 Gradle，会比较慢
```

- 如果 git 提示 `detected dubious ownership in repository`（因为这个仓库是在 Linux 那边创建的），运行一次：
  `git config --global --add safe.directory E:/codexwork/new`
- 安卓构建卡在下载 Gradle 或依赖上时，把卡住的那一段输出发给 AI，让它帮你配置镜像

### 安卓构建常见问题（P0-8 时遇到过）

| 现象 | 原因 | 解决 |
|---|---|---|
| `Using Android SDK: C:\`，一大堆 `package.xml` 警告，提示 NDK 许可没同意 | 没设置 `ANDROID_HOME`，Flutter 在 Path 里找到 `C:\platform-tools\adb.exe`，就把它的上一级 `C:\` 当成了 SDK，并写进 `android/local.properties` 的 `sdk.dir` | `flutter config --android-sdk E:\Android_Studio_sdk`（已经执行过） |
| `Package ndk not found` / `sdkmanager did not install NDK 28.2.13676358` | Gradle 自动下载 NDK 时调用的是新版 Android 命令行工具，它不认 `ndk;版本号` 这种写法 | 在 Android Studio 里手动安装：SDK Manager → SDK Tools → 勾选右下角 Show Package Details → NDK (Side by side) 选 28.2.13676358，再装上 CMake → Apply（P0-8 时就是这样解决的） |
| `flutter doctor` 提示 `Multiple adb binaries found` | 电脑上有两个不同版本的 adb，会互相抢着连手机，表现为手机突然断开、找不到设备 | 把 `C:\platform-tools` 从 Path 里去掉，换成 `E:\Android_Studio_sdk\platform-tools`（只是改 Path，不用删文件夹） |

为什么一定要 NDK：Flutter 官方的 `path_provider_android` 和 `shared_preferences_android` 都依赖 `jni` 包，它在安卓上要编译一小段 C++ 代码。

## 五、检查仓库配置

在项目根目录确认 `origin` 指向 `https://github.com/tianyin231/Mosaic.git`，主分支为 `main`，提交钩子目录为 `tools/git-hooks`。

```bash
git remote -v
git branch --show-current
git config --get core.hooksPath
```

### 在 Windows 上运行测试

在项目根目录执行过 `flutter pub get` 后，用 PowerShell 从实际解析的依赖中找到 JS 引擎。下面的路径设置只影响当前终端和它启动的进程。

```powershell
$jsf = (Get-Content .dart_tool/package_config.json -Raw | ConvertFrom-Json).packages | Where-Object name -eq jsf
$jsfDir = Join-Path ([uri]$jsf.rootUri).LocalPath 'windows'
if (!(Test-Path "$jsfDir\jsf.dll")) { throw '找不到 jsf.dll，请检查依赖缓存' }
$env:Path = "$jsfDir;$env:Path"
flutter analyze --no-pub
flutter test --no-pub
```

## 六、打包和安装正式版（P2-13）

要给自己日常用（或者发给别人）时，在 Windows 上做安装包和安卓 APK。需要额外装的 Inno Setup、一次性的安卓签名文件，以及每次打包的步骤，都在 `docs/RELEASE.md`。
