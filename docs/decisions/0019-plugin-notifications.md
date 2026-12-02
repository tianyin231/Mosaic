# ADR-0019 系统通知：flutter_local_notifications，插件接口第 4 版

- 状态：已采纳
- 日期：2026-12-01

## 背景
P4-4c-1：脚本插件要能发系统通知，最要紧的是番茄钟到点能响。P4-4a 的定时器只在 App 开着时走（ADR-0017），
手机切到后台、App 被关掉就不响了，所以**到点这件事要交给系统**：提前把「几点几分弹什么」排给系统，到点由系统弹。

要求：Windows + 安卓；App 在后台、关掉了也能弹；插件不能拿它骚扰用户、冒充别的 App。

## 决定
1. **用 flutter_local_notifications 23**（用户 2026-12-01 同意）。安卓走系统闹钟（AlarmManager），Windows 走系统的定时通知（ScheduledToastNotification），App 关着都会弹
2. **安卓用 `USE_EXACT_ALARM` 精确闹钟**（用户同意）：装上就有，不用用户去设置里开。只有上架 Google Play 才受限制，我们不上架。安卓 12 用 `SCHEDULE_EXACT_ALARM`（那时默认就给）。万一没有权限，退回不精确的（可能晚几分钟）
3. **插件接口第 4 版**：权限 `notification`；`mosaic.notify({ id, title, body, at })`、`mosaic.notify.cancel(id)`（docs/plugins/api.md）
4. **插件只用自己起的名字称呼通知**，系统的数字编号由 App 分（从 100000 开始，避开音乐的媒体通知），记在设置 `shell.pluginNotifications` 里：
   插件碰不到别的插件的通知；App 重启后还能替换、取消；插件关掉、卸载、新版本不再要这个权限时全部取消；启动时清掉不该有的
5. **防骚扰**：通知上一定带插件的名字（安卓的 subText、Windows 正文下面一行），标题不能冒充别的 App；
   每个插件排着的最多 8 条、马上弹的每分钟最多 5 条、排的每分钟最多 30 次；标题 100 字、正文 500 字；最多排到 366 天以后
6. **安卓 13 的通知权限在装插件时申请**（用户刚同意了 `notification` 权限），不在插件发通知时申请：那时用户不一定在看
7. 点通知：打开 Mosaic，跳到那个插件的页面（Windows 上窗口拿到最前面）。安卓上 App 没开时点通知，启动后也会跳过去
8. **用到时才初始化**：Windows 上初始化要加载 DLL、写注册表。还有通知记录时启动后（第一帧之后）初始化一次，不然收不到点击
9. 只用 UTC 时间排（`tz.UTC`），不打包时区数据库（几百 KB）；不做「每天重复」

## 理由
- 候选里只有它同时支持 Windows 和安卓、而且能定时（awesome_notifications 的 Windows 是空壳；local_notifier、windows_notification 只有电脑）；BSD-3 许可，2026-11 刚更新，Flutter 里用得最多
- 自己写也行（Kotlin + C++ 各约 150 行），但开机后重新排、Windows 的 App 身份登记都是坑，不划算

## 代价与风险
- 安卓要打开 core library desugaring，加 `desugar_jdk_libs`（`android/app/build.gradle.kts`）；manifest 里加两个接收器和三个权限
- 通知栏小图标 `res/drawable/ic_stat_mosaic.xml` 是 Dart 里按名字找的，**正式版的资源压缩看不到**，靠 `res/raw/keep.xml` 留住。改名要两处一起改
- **Windows 编译要 Visual Studio 的 C++ ATL 组件**：`plugin.cpp` 里 `#include <atlbase.h>`（只用来转字符串），「使用 C++ 的桌面开发」默认不带。
  用户第一次编译时报 C1083 找不到 `atlbase.h`，补装组件解决（docs/SETUP.md 第 3 步）。选包时没看出来，以后查带 C++ 的包要看它 include 了什么
- Windows：`LocalSystemNotifications` 里的 App 身份（AUMID）和 GUID **定下来不能改**：改了以后旧身份排好的通知取消不了。
  第一次用时在注册表 `HKCU\Software\Classes\AppUserModelId\<AUMID>` 写 App 名字，卸载 App 时不会删（以后在安装包里处理）
- Windows：不是 MSIX 安装的 App 收不回已经弹出来的通知（只能取消还没到点的）；App 关着时点通知不会打开 App（包没有登记启动程序）
- Windows：同一个编号排两次，两条都会弹，所以换掉之前先取消（`PluginNotifications.send`）
- **Windows：初始化（同步的 FFI 调用，会卡住界面线程）之后，窗口的系统材质会丢掉**，透明的地方露出黑底，浅色界面像蒙了一层深色（2026-12-01 用户发现：有插件通知记录时启动就会初始化）。
  原因没查清；用户切一次深色再切回来就好，所以 `app/app.dart` 在 `SystemNotifications.initialized` 之后把材质按相反的深浅色设一次再设回来（`_refreshMaterial`）
- 小米、华为等手机的省电策略会杀掉后台、清掉闹钟：用户要给「自启动」、省电「无限制」，不然 App 被划掉后可能不弹。三星限制一个 App 最多 500 个闹钟（我们每个插件最多 8 条）
- 包 23 版要求 AGP ≥ 9.1.1、compileSdk 37、minSdk 24（我们都满足）；以后升级先看它的 CHANGELOG
- 体积：估计安卓、Windows 各增加不到 1 MB，还没实测

## 考虑过的其他方案
- **awesome_notifications**：Windows 没实现（源码里直接回「没实现」）；体积大（带 room、guava）
- **local_notifier / windows_notification**：只有 Windows，local_notifier 还不能定时，2024 年后没更新
- **自己写**：见「理由」
- **用定时器到点再 `notify`**：App 在后台、关着时定时器不走，等于没解决
- **`SCHEDULE_EXACT_ALARM`**：安卓 14 起默认关着，要用户去系统设置「闹钟和提醒」手动打开（日常版、开发版各一次）
- **不精确的闹钟**：手机锁屏久了可能晚好几分钟，番茄钟不能接受
- **通知编号用插件 id + 名字算哈希**：省掉记录，但插件可以故意凑出和别的插件一样的编号，去取消、替换别人的通知
