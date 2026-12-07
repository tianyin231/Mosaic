# ADR-0024 认二维码：纯 Dart 的 zxing2（不用谷歌 ML Kit），手机相机用官方 camera 包；Windows 截图自己读剪贴板

- 状态：已采纳（2026-12-07，包和「粘贴截图」都是用户选的）
- 日期：2026-12-07

## 背景

P6-7：密码模块（ADR-0021）加验证码时，除了粘贴密钥、验证链接，还要能认二维码：

- 手机：用相机扫网站上的二维码
- 电脑：从图片、截图里认（电脑没有相机扫码的习惯，二维码就在屏幕上）

二维码里一般是 `otpauth://totp/…` 验证链接，**里面就是密钥**。模块的原则是**不联网**（模块说明第 10 节、铁律 7）。

查过的候选（2026-12-07，pub.dev 和各自的源码、文档）：

| 包 | 怎么认 | 平台 | 问题 |
|---|---|---|---|
| mobile_scanner 7.5.0 | 安卓用谷歌 ML Kit（默认打包进 App），苹果用 Vision | 安卓、iOS、macOS、Web，**没有 Windows** | **ML Kit 的条款写明「会把 API 的性能和使用数据发给谷歌」，还会不时连谷歌的服务器取更新**（<https://developers.google.com/ml-kit/terms>）；APK 大 3–10 MB；电脑上还得另找一个包 |
| flutter_zxing 4.0.1 | zxing-cpp（C++），FFI | 全平台，自带扫码界面 | 4.0 是查的当天刚发的大版本、发布者没认证；编译时用新的 build hook 现编 C++；硬依赖 camera、image_picker、intl、web 等一串；自带界面的风格不是我们的 |
| zxing2 0.2.4 | 纯 Dart（Java ZXing 的移植），只认二维码 | 全平台 | 最近一次发布是 18 个月前；扫码界面要自己写；**有一个毛病**（见下面「后果」） |

## 决定

1. **解码用 zxing2**（纯 Dart，不联网，不带任何谷歌组件）。都包在 `core/utils/qr_reader.dart` 里：图片先变成灰度（`GrayImage`），再 `readQrCode`（局部二值化 → 整体二值化 → 反色，认深色模式截图里的浅色二维码）。**别的地方不直接用 zxing2**
2. **图片文件**用引擎自己的解码器（`dart:ui` 的 `ImageDescriptor`，和界面显示图片是同一套：PNG、JPEG、WebP、BMP、GIF），不加 `image` 包。透明底的当白底。灰度换算和认码放进 `Isolate.run`（4K 截图在调试版里约 60 毫秒）
3. **Windows 上「粘贴截图」：不加包，自己写一小段原生代码**（`windows/runner/clipboard_image.cpp`，通道 `mosaic/clipboard_image`）：把剪贴板里的位图（`CF_DIB`，系统会从截图工具放的 `CF_DIBV5`、`CF_BITMAP` 自动转出来）原样交给 Dart，Dart 自己解析像素（24 位、32 位，`BI_RGB` / `BI_BITFIELDS`），这样解析部分 AI 端也能测。只读，不往剪贴板里写。安卓上截图会进相册，用「从图片识别」；苹果到 Phase 7 再看
4. **手机相机扫码（P6-7b）用 Flutter 官方的 camera 包**（flutter.dev 维护，安卓是 CameraX），取景画面的亮度（Y 平面）直接交给同一个 `readQrCode`。要到 7b 才加
5. 认出来的内容可能是密钥：**不记日志**（只记「没找到」「是链接」这种结果的种类）

### P6-7b 实现时定的（2026-12-07）

- camera 0.12.2（安卓 camera_android_camerax 0.7.6+4，CameraX 1.6.2）：`ResolutionPreset.high`（720p）、`enableAudio: false`、`ImageFormatGroup.yuv420`，取每帧的第一个平面（亮度，按 `bytesPerRow` 去掉每行的补位）交给 `readQrFromLuminance`。一次只认一帧，认完再拿下一帧。二维码转多少度都认得，不用管画面方向
- 权限用 permission_handler 先问（和读音频一样，能知道「不再询问」，好让用户去设置）；camera 包自己也会再查一次
- camera 插件的清单里声明了 `RECORD_AUDIO`（录像）、`WRITE_EXTERNAL_STORAGE`（存照片，安卓 9 及以下）：我们不用，在 `android/app/src/main/AndroidManifest.xml` 里 `tools:node="remove"` 去掉，App 的权限列表里不出现「麦克风」。以后真要录音、录像的功能，要把这两行拿掉
- camera 包不替 App 管前后台：扫码页切到后台（hidden / paused）就关相机，回来再开
- 界面不直接用 camera 包：经过 `QrCamera` / `QrCameraSession` 接口，测试里换成假的

## 理由

- 不联网是这个模块最硬的原则，ML Kit 的使用数据上报和它冲突；而且 mobile_scanner 不支持 Windows，电脑上本来就要另找办法
- zxing2 是纯 Dart：电脑、手机同一套代码；AI 端能用 zxing2 自带的**编码器**现场生成二维码做完整测试（不用二维码图片文件）；包很小，不用编原生代码
- 二维码标准是固定的，库很久不更新问题不大；速度够用（见上）
- 读剪贴板图片的现成包（pasteboard）要多一个依赖，安卓上还要配 FileProvider；我们只要 Windows 上读一张位图，几十行 C++

## 后果

- **zxing2 0.2.4 的毛病**：二维码里「字节模式」的内容，它拿有符号的字节去解码，0x80 以上的每个字节都变成一个 `�`（中文全坏了，带不带 UTF-8 标记都一样）。`qr_reader.dart` 的 `_repairText` 拿结果里的原始字节段把 `�` 换回去，再按 UTF-8（不行就 Latin-1）解，有测试。以后升级 zxing2 时看看修了没有，修了就把这段删掉
- 纯 Dart 解码比原生慢，模糊、反光、歪得厉害的照片认得没有 ML Kit 准；手机相机扫码要在真机上看效果，不行再议（比如先缩小一半再认、只认取景框里那一块）
- APK 多了 CameraX（约 1–2 MB）
- 安卓正式版有 R8 代码压缩，相机在正式版上要单独试一次（CameraX 自带保留规则，应该没问题）
- Windows 原生代码 AI 端编译不了，只用 Windows 那边留下的 Flutter 头文件和自己写的系统函数替身做过语法检查
- 谷歌身份验证器「转移账号」的二维码（`otpauth-migration://`）认得出来但不支持导入，提示一句（想法池）
- 苹果（Phase 7）：macOS 读剪贴板图片用 `NSPasteboard`；iOS 相机扫码 camera 包支持（camera_avfoundation），**要先在 `ios/Runner/Info.plist` 里写 `NSCameraUsageDescription`**（不写一开相机就闪退），再让 `qrCameraProvider` 在 iOS 上也选 `CameraQrCamera`；camera 包没有 macOS 实现，Mac 上用截图
