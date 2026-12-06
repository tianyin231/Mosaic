# ADR-0023 安全的复制：自己写一点原生代码（不加包）；安卓上回到 Mosaic 时再清

- 状态：已采纳（2026-12-05；安卓上怎么清是用户选的）
- 日期：2026-12-05

## 背景

P6-5：密码模块（ADR-0021）复制密码、验证码时

1. **不进剪贴板历史和云剪贴板**：Windows 的 Win+V 历史、「跨设备同步剪贴板」，安卓的剪贴板预览、输入法自带的剪贴板
2. **到时间自动清空**（默认 30 秒，设置里可以改成 1 分钟或不清空），而且**只清自己复制的那条**：用户后来复制的别的东西不能被清掉

Flutter 自带的 `Clipboard.setData` 只能放纯文字，加不了标记。pub.dev 上的剪贴板包（`super_clipboard` 等）为了支持图片、富文本，要编一大块原生代码（`super_clipboard` 还要 Rust 工具链），我们只要加几个标记。

两个系统各自的做法：

- **Windows**（Windows 10 1809 起）：复制时在同一次 `OpenClipboard` 里多放几种「注册格式」：`ExcludeClipboardContentFromMonitorProcessing`（有了它，剪贴板历史、云剪贴板、守规矩的剪贴板管理软件都跳过整条），再加 `CanIncludeInClipboardHistory = 0`、`CanUploadToCloudClipboard = 0`（微软文档「Cloud Clipboard and Clipboard History Formats」）。剪贴板有个「改动编号」（`GetClipboardSequenceNumber`），每复制一次加一：到时间编号没变，就说明中间没人复制过别的，不用读内容就能判断
- **安卓**：`ClipDescription` 的附加信息里放 `android.content.extra.IS_SENSITIVE = true`：安卓 13 起系统的「已复制」预览不显示内容，Gboard 等输入法不记进自己的剪贴板。**安卓 10 起，App 不在前台（没有窗口焦点）时读不到剪贴板**，连「剪贴板里还是不是我放的那条」都判断不了。用户复制密码后最常见的就是切到浏览器去粘贴，到 30 秒时 Mosaic 多半在后台

## 决定

1. **不加包，自己写**：Windows `windows/runner/secure_clipboard.cpp`（和 `window_effect.cpp` 一样挂在 runner 上），安卓 `android/app/src/main/kotlin/com/mosaic/mosaic/SecureClipboard.kt`（`MainActivity` 里接上）。Dart 这边只经过 `core/platform/secure_clipboard.dart` 的 `SecureClipboard`（通道 `mosaic/secure_clipboard`：`copy` 返回一个记号，`clearIfUnchanged` 交回记号，对得上才清）
2. **到时间只清自己的那条**：Windows 比改动编号；安卓在附加信息里放一个随机记号，比剪贴板的「描述」（不读内容，也就不会弹「Mosaic 读取了剪贴板」的提示）
3. **安卓上到时间时 Mosaic 在后台：记下来，回到 Mosaic（拿到窗口焦点）时再查、再清**（用户选的，另一个选项是「到时间不管是不是自己的都清掉」，像 Bitwarden 那样，代价是可能清掉用户在别的 App 里刚复制的东西）。记号放在整个进程共用的对象里，界面重建（音乐在放、引擎还在）也不丢
4. Windows 上 App 关掉时还没到点的，窗口销毁时也按同样的规则清
5. 其他系统（AI 端的 Linux；苹果到 Phase 7）用普通剪贴板，到时间读一下内容、还是它才清
6. 计时器在 Dart 里（`NativeSecureClipboard`），原生那边不计时：逻辑在一处，测试用假时钟就能测

## 理由

- 两段原生代码加起来两百多行，不用新依赖，不增加编译负担（没有 Rust、没有额外的 C++ 库）
- 「只清自己的」比「到时间就清」更不打扰人：密码管理器清掉用户刚复制的别的东西，是常见的抱怨
- 比描述不比内容：不用把密码读回来，也没有读剪贴板的系统提示

## 后果

- **安卓上一直待在别的 App 里，密码会留在剪贴板里**，直到回到 Mosaic；进程被系统杀掉（或用户划掉 App）就不清了。安卓 13 起系统一小时后会自己清。设置里的说明写了「手机上要回到 Mosaic 时才清」
- 安卓 12 及以下没有系统的敏感标记，只有认这个键的输入法会跳过
- Windows 上不守规矩、不认这几个格式的剪贴板软件还是看得到
- 原生代码 AI 端编译不了（没有 Windows 编译器、没有安卓 SDK），只能在 Windows、手机上试；C++ 借 Windows 那边留下的 Flutter 头文件做过语法检查
- 苹果（Phase 7）：macOS 用 `org.nspasteboard.ConcealedType` 标记，iOS 用 `UIPasteboard` 的 `localOnly` + `expirationDate`，到时候照这个接口补
