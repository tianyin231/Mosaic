# 打包和安装（P2-13）

> 怎么把 Mosaic 做成能长期日常用的 Windows 安装包和安卓 APK。为什么这么做见 ADR-0012。
> 所有命令都在 **Windows 的 PowerShell** 里运行。

## 1. 开发版和日常版是两个 App

| | 开发版（`flutter run` 跑出来的） | 日常版（安装包 / APK 装的） |
|---|---|---|
| Windows | 任务栏上叫「Mosaic Dev」；数据在 `%APPDATA%\com.mosaic\mosaic-dev` | 叫「Mosaic」；数据在 `%APPDATA%\com.mosaic\mosaic` |
| 安卓 | 桌面上叫「Mosaic Dev」（ID `com.mosaic.mosaic.dev`） | 叫「Mosaic」（ID `com.mosaic.mosaic`） |

两个可以同时装着，**数据完全分开**：开发时怎么折腾都不会弄乱日常用的曲库、设置和歌单。

- Windows：以前用 `flutter run` 积累的数据（曲库、歌单……）**归日常版**，装好就能直接用。开发版第一次打开是空的，要重新添加一次音乐文件夹
- 安卓：以前 `flutter run` 装的那个「mosaic」签名不一样，正式版装不上去，要先卸载它（见第 4 节）。开发版、正式版都要重新添加一次音乐文件夹
- profile 版（测性能用）：Windows 上和日常版共用数据；安卓上是开发版那个 App

## 2. 第一次：准备工作（只做一次）

### 2.1 Windows：装 Inno Setup（做安装包的工具）

在 PowerShell 里运行：

```powershell
winget install --id JRSoftware.InnoSetup -e
```

（或者从 https://jrsoftware.org/isdl.php 下载安装，一路默认就行。）

### 2.2 安卓：生成签名文件，并且**马上备份**

安卓要求每个 App 都有签名，以后的新版本必须用**同一个签名**才能覆盖升级。

```powershell
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\android-key.ps1
```

脚本会问两件事：

1. 签名文件放哪：直接回车，用默认的 `你的用户文件夹\mosaic-keys\mosaic-release.jks`（放在项目外面，不会被提交）
2. 密码：至少 6 位，只用英文字母、数字和常见符号。输入时屏幕上不显示，正常

生成后脚本会打开签名文件所在的文件夹。**现在就把下面两样复制到至少两个地方**（比如网盘 + U 盘）：

- 签名文件 `mosaic-release.jks`
- 密码（写在一个文本文件里，和签名文件放一起）

> ⚠️ 签名文件或密码丢了：手机上装好的 Mosaic 就再也没法升级，只能卸载后重装新签名的版本，**手机上的曲库、设置、歌单会清空**。
> 脚本还会写一个 `android\key.properties`（编译时用的签名信息，里面有密码）。它不会提交到 git，也不会同步给 AI。

## 3. 每次打包

### 3.1 版本号

`pubspec.yaml` 里的 `version: 0.3.0+3`：

- `0.3.0` 是给人看的版本号（0.2.0 是 Phase 2 结束时发的；0.3.0 带上了文件、插件、密码和界面精修）
- `+3` 是编号，**每次打包给手机装都要比上次大**（安卓靠它判断新旧，编号小了装不上）

AI 在每次打包前会改好（`lib/core/app_info.dart` 里的版本号要一起改，有测试检查），你不用管。

### 3.2 Windows 安装包

```powershell
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-windows.ps1
```

几分钟后得到 `build\release\Mosaic-Setup-0.3.0.exe`，脚本会在资源管理器里选中它。**双击安装**：

- 装在 `%LOCALAPPDATA%\Programs\Mosaic`，只给你自己这个账户装，不用管理员权限
- 开始菜单里有「Mosaic」；桌面图标是可选的（安装时勾选）
- 以后有新版本，直接运行新的安装包就会覆盖升级，数据都在
- 卸载：Windows 设置 → 应用 → Mosaic → 卸载。**卸载不会删数据**（在 `%APPDATA%\com.mosaic\mosaic`），想彻底清掉就手动删这个文件夹
- 「密码」里的内容：卸载后也还在，但只有同一个 Windows 账户能打开（钥匙跟着账户走）。**重装系统、换电脑之前，先在「密码」→ 导入导出里导出加密备份**

### 3.3 安卓 APK

```powershell
powershell -ExecutionPolicy Bypass -File E:\codexwork\new\tools\release\build-android.ps1
```

得到 `build\release\Mosaic-0.3.0-arm64.apk`。手机用 USB 连着时，脚本会问要不要直接装上（输入 `y`）。也可以把 APK 拷到手机上点开安装。

> ⚠️ 手机上**卸载 Mosaic 会把数据一起删掉**，「密码」里的内容也找不回来。要卸载、清除 App 数据、换手机之前，先在「密码」→ 导入导出里导出加密备份，存到手机以外的地方。覆盖升级（直接装新版本）不会丢数据。

## 4. 第一次在手机上装正式版

手机上现在那个「mosaic」是以前 `flutter run` 装的调试版，签名不同，正式版不能覆盖它：

1. 运行 3.3 的脚本，装的时候会提示签名不一致，并问你要不要卸载旧的：输入 `yes`，它会卸载「mosaic」再装正式版「Mosaic」（旧的里面的曲库、设置、歌单会清空，以后不会再有这一步）。也可以先自己在手机上卸载「mosaic」再运行脚本
2. 打开 Mosaic，重新添加音乐文件夹
3. 以后开发时 `flutter run` 会装上另一个「Mosaic Dev」，两个互不影响

## 5. 给别人用

- Windows：把安装包发给对方就行（64 位 Windows 10 / 11）。运行库已经带在里面。安装包没有数字签名，第一次运行时 Windows 可能提示「Windows 已保护你的电脑」，点「更多信息」→「仍要运行」
- 安卓：把 APK 发给对方，对方要在手机上允许「安装未知来源的应用」。只支持 64 位手机（近几年的手机都是）

## 6. 常见问题

- **编译安卓正式版报 signing / keystore 相关的错**：还没做 2.2；或者签名文件挪了位置，打开 `android\key.properties` 把 `storeFile=` 那行改成新路径（用 `/` 分隔）。**不要重新生成签名文件**
- **手机提示「与已安装的应用签名不一致」**：见第 4 节
- **手机提示版本更低、装不上**：`pubspec.yaml` 里 `+` 后面的编号没有变大
- **Windows 安装时提示 Mosaic 正在运行**：让安装程序关掉它就行
