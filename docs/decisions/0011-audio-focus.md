# ADR-0011 音频焦点：直接使用 audio_session

- 状态：已采纳
- 日期：2026-11-23

## 背景
P2-10 要做「后台播放、系统媒体控制、耳机线控」。安卓上还有一件事必须处理：**音频焦点**。
- 来电话、别的 App 开始放声音时，我们应该暂停（电话挂了自动接着放）
- 导航语音播报这类短声音：临时把音量压低（ducking），播完恢复
- 拔掉有线耳机、断开蓝牙耳机（系统的 becoming noisy 广播）：马上暂停，免得外放出来

播放引擎 media_kit（libmpv）在安卓上不处理音频焦点；audio_service 只管通知栏和媒体按键，也不处理。

## 决定
把 `audio_session`（0.2.4）从「audio_service 带进来的附带依赖」改成**直接依赖**，只在安卓上用。
包在 `core/services/media/audio_focus.dart` 里（接口 `AudioFocus`），音乐模块只看到「暂停 / 恢复 / 压低音量 / 拔耳机」这几种事件。
其他平台用什么都不做的实现。

2026-11-23 用户同意（「可以，加上」）。

## 理由
- 是 audio_service 的同一个作者（ryanheise）写的，两者本来就配合使用；MIT 许可证；还在维护
- 本来就已经编进了 App（audio_service 依赖它），改成直接依赖**不增加安装包体积**，`pubspec.lock` 里版本没变
- 自己写要在 Kotlin 里处理 AudioFocusRequest、不同安卓版本的差异和 becoming noisy 广播，没必要

## 代价与风险
- 它没有 Windows 实现（Windows 也没有音频焦点这个概念），所以只能在安卓上调用，判断放在 `MediaBackend.start()` 里（用 `core/platform`）
- 版本跟着 audio_service 的要求走（`>=0.1.25 <0.3.0`），升级 audio_service 时一起看

## 考虑过的其他方案
- 自己写平台代码：工作量大、容易漏掉不同安卓版本的细节
- 不处理：来电话、拔耳机时音乐照放，不能「完全替代现在用的播放器」（Phase 2 完成标准）
