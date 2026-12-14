# Mosaic

Mosaic 是一款 macOS 风格的模块化工具箱。你可以按需启用、关闭和排序工具，也可以导入脚本插件。

目前支持 **Windows 和 Android**。macOS 和 iOS 在[路线图](docs/ROADMAP.md)的 Phase 7 中规划。

## 功能

- **音乐** · 播放本地音乐，管理曲库和播放列表。
- **文件** · 浏览目录，预览文件。
- **密码** · 在本地加密保存密码和双重验证密钥，生成动态验证码。
- **脚本插件** · 用 JavaScript 和声明式界面扩展工具箱，参见[插件开发指南](docs/plugins/all-in-one.md)。

## 在 Windows 上运行

先按[环境搭建指南](docs/SETUP.md)安装 Flutter 3.50.0（含 Dart 3.14.0）和 Windows 桌面开发工具。在 PowerShell 中运行以下命令。

```powershell
git clone https://github.com/tianyin231/Mosaic.git
cd Mosaic
git config core.hooksPath tools/git-hooks
flutter pub get
flutter run -d windows
```

已有本地仓库时，从项目根目录执行最后三行即可。调试版显示为 **Mosaic Dev**，数据与正式版分开存放。

## 项目标识

| 用途 | 名称 |
|---|---|
| 应用名 | Mosaic |
| GitHub 仓库 | [tianyin231/Mosaic](https://github.com/tianyin231/Mosaic) |
| 主分支 | `main` |
| Dart 包名 | `mosaic` |
| Android 正式版应用 ID | `com.mosaic.mosaic` |

## 开发与协作

- [开发进度](docs/PROGRESS.md) · [路线图](docs/ROADMAP.md) · [打包与安装](docs/RELEASE.md)
- [架构](docs/ARCHITECTURE.md) · [设计系统](docs/DESIGN.md) · [技术决策](docs/decisions/)
- [代码与提交规范](docs/CONVENTIONS.md) · [AI 协作说明](AGENTS.md)
