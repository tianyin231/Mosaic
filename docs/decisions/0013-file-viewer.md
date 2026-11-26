# ADR-0013 文件查看器：安卓访问方式、PDF、代码高亮、Markdown、图片

- 状态：已采纳
- 日期：2026-11-26

## 背景
Phase 3 做文件查看器（ROADMAP P3-1）：要能浏览磁盘、预览 PDF / 图片 / 文本和代码 / Markdown。
要决定的事：安卓上怎么访问文件；用哪个库画 PDF、给代码上色、显示 Markdown。
限制：Flutter 3.50（Material 拆成了 material_ui）、AI 端在 Linux 上跑测试、Windows 用 VS 2026 编译。

验证页在分支 `spike/p3-1`（没合并，留在 tag `archive/spike-p3-1`）。2026-11-26 用户在 Windows 和手机上试过：
编译、浏览文件夹、PDF、Markdown、代码高亮、图片都正常。

## 决定
用户 2026-11-26 同意：

1. **安卓：申请「所有文件访问权限」**（`MANAGE_EXTERNAL_STORAGE`，`permission_handler` 的 `Permission.manageExternalStorage`），然后按 `/storage/...` 路径直接读，和音乐模块一样。桌面端直接按路径浏览磁盘
2. **PDF：pdfrx ^3.1.0**（`PdfViewer.file(path, params: PdfViewerParams(...))`）
3. **代码高亮：val_highlight ^0.1.1**（纯 Dart、零依赖、55 种语言）。`allLanguagesRegistry().resolveFileName(路径)` 按文件名找语言，`Highlighter().highlight(...)` 得到片段，再用主题给片段上色
4. **Markdown：flutter_markdown_plus ^1.0.12**，样式（`MarkdownStyleSheet`）全部由我们的设计 token 生成后传进去；代码块的高亮也交给 val_highlight（`syntaxHighlighter`）
5. **图片：Flutter 自带的 `Image.file` + `InteractiveViewer`**，不加库（gif 动图、手机上的 HEIC 实测都能显示，HEIC 靠系统解码）

依赖到真正用的时候（P3-3 / P3-4）再加进 pubspec，同时更新 ARCHITECTURE.md 的依赖清单。

## 理由
- **所有文件访问**：文件查看器要像「文件管理器」那样随便浏览；系统文件夹选择器（SAF）只能拿到用户选的那一个文件夹，得到的是 `content://` 地址，读写都慢、代码也要另写一套。我们不上 Google Play，不受它对这个权限的审核限制
- **pdfrx**：用 Google 的 PDFium 渲染（和 Chrome 同一个引擎），中文、缩放、选字都好；2026-11 还在更新，已经要求 Flutter ≥ 3.50、改用 material_ui，和我们的环境一致；四个目标平台都支持
- **val_highlight**：Linux 上实测 1 万行（300 KB）的 Dart，**val_highlight 90–210 ms，re_highlight 要 20 秒**；2026-10 还在更新；常用语言都有
- **flutter_markdown_plus**：flutter_markdown（官方）已经停更，这是社区接手的版本，功能全（表格、图片、可选中文字）；验证中渲染、选字都没问题

## 代价与风险
- **PDFium 的二进制文件在第一次编译时下载**（pdfium_dart 的构建钩子从 GitHub 的 bblanchon/pdfium-binaries 下载，校验 sha256），下载失败会编译不过；还要编译一小段 C 代码：**Linux 上只认 clang**（AI 环境已 `apt-get install clang`），Windows 用 MSVC（VS 2026 实测能用）
- pdfrx 会带进 url_launcher（PDF 里点链接用），插件登记文件会多一项
- **flutter_markdown_plus 还在用旧的 `package:flutter/material.dart`**，它里面的 Material 和我们用的 material_ui 是两份不同的类型，所以**取不到我们的主题和文案**：样式必须由我们显式传 `MarkdownStyleSheet`。以后哪个 Flutter 版本真的删了旧 Material，它就编译不过 → 到时改成用 `markdown` 解析包 + 自己的组件来画（它本来就是这样实现的，工作量可控）
- val_highlight 只有 55 种语言（re_highlight 有 197 种），没有的语言按纯文本显示；它是新包（0.1.x），API 可能变，升级时看 changelog
- 大文本一次性交给一个 Text 排版会很慢：正式版要按行虚拟滚动，或者限制显示大小
- 所有文件访问权限：用户要到系统设置里手动打开；`Android/data`、`Android/obb` 仍然进不去（安卓 11 起的系统限制）

## 考虑过的其他方案
- **SAF（系统文件夹选择器）**：只能访问选过的文件夹，`content://` 地址要另写一套读取逻辑，用户 2026-11-26 选了所有文件访问
- **re_highlight**：语言多，但大文件慢 100 倍以上，2024 年后没更新
- **flutter_highlight / highlight**：只支持 Dart 2，装不上
- **syntax_highlight**：只有 15 种语言，还依赖原生的 super_clipboard
- **flutter_markdown**（官方）：停更
- **markdown_widget**：依赖只支持 Dart 2 的高亮包，装不上
- **gpt_markdown**：给 AI 聊天用的（带 LaTeX、SVG、网络），太重
- **自己画 Markdown**：样子最统一，但现在多花工夫不值得；作为上面说的退路
