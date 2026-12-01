# ADR-0015 脚本插件宿主：引擎换成 jsf，装好不用重启

- 状态：已采纳（取代 ADR-0014 决定 3 里的 flutter_js，其余不变）
- 日期：2026-12-01

## 背景
P4-2 把验证分支（tag `archive/spike-plugins`）整理成正式版，多了两个要求：脚本卡死的保护、装好插件不用重启。

**flutter_js 拦不住死循环。** 脚本在主线程上跑，死循环 = 整个 App 卡死。QuickJS 本身有打断接口（`JS_SetInterruptHandler`），
但 flutter_js 0.8.7 各平台的原生库不是同一份（2026-12-01 逐个查了导出符号，Linux 的还反汇编、实测过）：

| 平台 | 库 | 打断 | 内存上限 |
|---|---|---|---|
| Windows | 包里预编译的 `quickjs_c_bridge.dll` | **没有**（65 个导出函数里没有任何打断接口） | **没有** |
| Linux（跑测试） | 包里预编译的 `.so` | `timeout` 参数被忽略，实测卡死；但导出了 `JS_SetInterruptHandler` | 同左 |
| 安卓 | JitPack 上的预编译包（ADR-0014 写成了「从源码编译」，不对） | 有 | 同 Linux |

## 决定
1. **引擎换成 jsf 1.2.1**（用户 2026-12-01 同意），版本写死不用 `^`。MIT，自带 QuickJS 2026-06-04 的完整 C 源码；
   有超时打断、内存上限、栈上限；自带的 fetch 默认不开（`JsRuntimeOptions.fetch` 为 null）；Promise 每轮最多跑 64 个，不会一直占着主线程
2. **引擎包在 `JsEngine` 小接口后面**（`lib/app/plugins/engine/`），只有 `jsf_engine.dart` import jsf，以后换引擎只改一个文件
3. 上限（`JsLimits`）：一次运行最多 1 秒、内存 64 MB、栈 512 KB（比 Windows 主线程的 1 MB 小，无限递归由引擎报错而不是 App 崩）。
   超时或内存超限：**插件停下来**，界面上说明，用户可以「重新启动」；普通脚本错误只显示出来，插件继续跑
4. **装好不用重启**：
   - 模块注册表 = 原生插件 + 装好的脚本插件，后一半会变（`installedPluginsProvider`）；模块运行时按需取注册表，不重建（不然音乐会停）
   - **所有脚本插件的页面共用一个外壳分支**（路由 `/:pluginId`，排在最后）：go_router 的分支数量在运行中不能变，变了要重建整个路由，所有页面的状态都会丢。
     分支里自己管「每个打开过的插件一页，切走保留」（`PluginPages`）

## 理由
- 卡死保护在用户天天用的 Windows 上必须有效；jsf 的 `jsf.dll` 查过导出表，打断、内存、栈三个上限都有
- 同一批用例（死循环、`finally` 里死循环、爆炸正则、内存暴涨、无限递归、Promise 里死循环）在 Linux 上实测全部拦住，之后引擎还能用；写成了测试
- 有完整源码：真的没人维护了，可以自己编

## 代价与风险
- **只有一个人维护、用的人少**（GitHub 22 星）。所以包在小接口后面、版本写死
- Windows 用它预编译的 DLL（1.5 MB，比 flutter_js 的大约 0.8 MB），不是我们自己编的
- 安卓用 NDK + CMake 现场编译，第一次编译要下载
- 打断之前最多卡 1 秒（脚本在主线程上跑）。放到后台 isolate 可以不卡，但 `mosaic.storage.get` 这种马上返回的接口会变复杂，先不做
- 没完没了的 Promise（每个都很短）不会卡住，但会一直占 CPU，现在不检测
- AI 端跑测试要 Linux 的库：`tools/dev/check.sh` 从包里的源码编一次（`tools/dev/_jsf.sh`），用环境变量 `JSF_LIBRARY_PATH` 告诉 jsf。在 Windows 上直接 `flutter test` 时没有库，这些测试自动跳过

## 考虑过的其他方案
- **继续用 flutter_js**：Windows 上卡死没有办法，只能任务管理器结束
- **自己编译 QuickJS**：完全可控，但要维护 C 代码和各平台的编译配置，Windows 的 AI 端验证不了
- **quickjs_engine**（flutter_js 的分支）、**dart_qjs**：太新，dart_qjs 编译时还要联网 clone；**fjs**：要装 Rust 工具链
- **在代码里插检查（改写循环）**：要一个完整的 JS 解析器，正则和内置函数也拦不住
- **放到后台 isolate，卡了就扔掉**：原生代码打不断，线程会一直空转到 App 退出
- **热安装时重建整个路由**：实现简单，但装一个插件所有页面都回到初始状态，打开着的弹窗也会关掉
