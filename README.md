# Mosaic

**一款可以自己组合的 Windows 和 Android 工具箱。**

打开 Mosaic，在首页切一首歌，接着看昨天的文档。想随手记点东西？装上便签插件，它就能和播放器、最近文件一起出现在首页。

<p align="center">
  <img src="docs/images/home-windows.png" width="77%" alt="Windows 浅色首页，左侧为工具导航，右侧并排显示播放器和最近文件">
  <img src="docs/images/home-android.png" width="20%" alt="Android 深色首页，播放器和最近文件上下排列，底部为导航栏">
</p>

## 从一个搜索框开始

在 Windows 上按 <kbd>Ctrl</kbd> + <kbd>K</kbd>，或在手机首页点放大镜，打开命令面板。输入歌名可以直接播放，输入文件名可以找回最近打开的文档，也可以搜索「生成一个密码」来执行命令。

| 内置工具 | 你可以这样用 |
| --- | --- |
| [音乐](docs/modules/music.md) | 选几个本地文件夹建立曲库，按专辑或艺人浏览，建歌单、看歌词。 |
| [文件](docs/modules/files.md) | 收藏常用目录，预览图片、PDF、Markdown 和代码。打开音频时，由音乐播放器直接播放。 |
| [密码与验证码](docs/modules/authenticator.md) | 生成并保存密码，扫描二维码添加动态验证码，导出加密备份以便换机。 |

密码和验证码密钥在本地加密保存。密码模块不联网，脚本插件也无法读取保险库。

## 给首页加一张便签

在「设置 → 管理插件」里，可以关闭不用的工具、调整顺序，也可以导入自己的插件。仓库里有一个能直接运行的[便签示例](docs/plugins/examples/notes/)。

1. 在 Windows 上点「导入文件夹」，选择仓库中的 `docs/plugins/examples/notes`。在 Android 上，把这个文件夹压缩成 ZIP，传到手机后点「导入压缩包」。
2. 查看插件请求的本地存储权限，确认安装。
3. 打开「便签」页面，输入内容后按回车保存。回到首页，就能在小组件里看到刚写的便签。

想动手改一改？`plugin.json` 声明权限和入口，`ui.rfwtxt` 描述界面，`main.js` 处理交互。在电脑上打开插件详情，选择「调试 → 连接文件夹」，保存修改后就能看到效果。

[插件开发指南](docs/plugins/README.md) · [从模板开始](docs/plugins/template/) · [更多示例](docs/plugins/examples/) · [给 AI 的完整接口说明](docs/plugins/all-in-one.md)

## 从源码运行

当前版本为 [v0.3.0](https://github.com/tianyin231/Mosaic/tree/v0.3.0)。GitHub 暂未提供预编译安装包。先按[环境搭建指南](docs/SETUP.md)安装 Flutter 3.50.0（含 Dart 3.14.0）和目标平台的开发工具，然后在 PowerShell 中执行以下命令。

```powershell
git clone https://github.com/tianyin231/Mosaic.git
cd Mosaic
flutter pub get
flutter run -d windows
```

要在 Android 上运行，请在手机上开启 USB 调试，连接电脑并允许调试。用 `flutter devices` 查看设备 ID，再运行 `flutter run -d <设备ID>`。

调试版 **Mosaic Dev** 和正式版 **Mosaic** 分开存储数据。需要制作 Windows 安装包或 Android APK，请参阅[打包与安装](docs/RELEASE.md)。

## 参与开发

准备提交代码时，在仓库根目录运行一次 `git config core.hooksPath tools/git-hooks`，启用提交信息检查。

[路线图](docs/ROADMAP.md) · [开发进度](docs/PROGRESS.md) · [架构](docs/ARCHITECTURE.md) · [设计系统](docs/DESIGN.md) · [代码与提交规范](docs/CONVENTIONS.md)
