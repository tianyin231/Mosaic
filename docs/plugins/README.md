# 写一个 Mosaic 插件

> **接口版本 5。** 这里是脚本插件的正式接口说明。标了「第 2 版」到「第 5 版」的，要在 `plugin.json` 里把 `api` 写成那个数。
> 装插件：设置 →「管理插件」→「导入压缩包」，电脑上还可以「导入文件夹」。
> **写插件：** 从 [`template/`](template/) 改起（一个小清单，注释说明了每一块）；`console.log` 和出的错在插件详情的「调试日志」里看。
> 电脑上可以直接在插件管理页「新建插件」（从模板生成），或者在插件详情里「连接文件夹」：**文件一保存就自动重新装上**，不用每次重新导入。
> **让 AI 写：** 给它 [`for-ai.md`](for-ai.md)（规则和检查清单），不能读项目文件的 AI 给它 [`all-in-one.md`](all-in-one.md)（全部文档合在一个文件里）。
> 背景和取舍见 [ADR-0014](../decisions/0014-plugins.md)、[ADR-0015](../decisions/0015-plugin-host.md)。

Mosaic 里一切皆插件，分两种，在 App 里是同一个体系（同样的挂载点、同一个插件管理页）：

| | 原生插件 | 脚本插件 |
|---|---|---|
| 怎么写 | Flutter，`lib/modules/<id>/`，跟着 App 编译 | 一个文件夹：`plugin.json` + `ui.rfwtxt` + `main.js` |
| 适合 | 软件的基底和重活：音乐、文件、视频、2FA | 小工具：便签、番茄钟、天气…… |
| 协议 | `AppModule`（ARCHITECTURE.md 第 4 节） | 这个目录里的文档 |
| 卸载 | 隐藏（删不掉，数据保留，可以恢复） | 真的删掉，存的数据可以留着 |

下面讲的都是**脚本插件**。

## 文件

```
counter/
  plugin.json   说明：名字、图标、权限、放在哪里（页面 / 首页小组件 / 命令）—— 见 manifest.md
  ui.rfwtxt     界面：用 rfw 文本格式描述，组件是 Mosaic 自己的，样子和 App 一致 —— 见 ui.md（只有命令、没有界面的插件可以没有）
  main.js       逻辑：普通的 JavaScript（QuickJS 运行），可以没有 —— 见 api.md
```

三个文件都是 UTF-8，每个最多 1 MB。

**打包：** 把这几个文件（或者装着它们的文件夹）压缩成 zip，最多 2 MB，不要密码。从 GitHub 下载的 zip 可以直接导入；压缩包里只认这三个文件，别的忽略。

**更新：** 改大 `version`，再导入一次。`id` 一样就是更新，存的数据保留。

**边写边试（电脑上）：** 插件详情 →「调试」→「连接文件夹」，选插件所在的文件夹。以后里面的文件一保存，Mosaic 就重新装上（不用改 `version`），调试日志里记一条「装上了」。写错了不装，原因在调试日志里；**改成要新的权限时不会自动装**，要在详情里点「重新导入」看过再装。

要用到 App 的能力（存储、联网……）先声明权限，见 [permissions.md](permissions.md)。

## 一个完整的例子：计数器

`plugin.json`

```json
{
  "api": 1,
  "id": "counter",
  "name": "计数器",
  "version": "0.1.0",
  "author": "你的名字",
  "description": "点一下加一，数字会保存下来",
  "icon": "plus",
  "permissions": ["storage"],
  "page": true,
  "homeWidget": { "title": "计数器", "size": "small" },
  "commands": [
    { "id": "reset", "title": "计数器清零", "keywords": ["counter", "清零"] }
  ]
}
```

`ui.rfwtxt`

```
import core;
import mosaic;

widget HomeWidget = Column(
  crossAxisAlignment: "start",
  children: [
    Label(text: data.count, style: "largeTitle"),
    Gap(size: "md"),
    Button(label: "加一", icon: "plus", primary: true, onPressed: event "add" { by: 1 }),
  ],
);

widget Page = PageFrame(
  title: "计数器",
  child: Column(
    crossAxisAlignment: "start",
    children: [
      Label(text: data.count, style: "largeTitle"),
      Gap(size: "lg"),
      Wrap(spacing: 8.0, runSpacing: 8.0, children: [
        Button(label: "加一", icon: "plus", primary: true, onPressed: event "add" { by: 1 }),
        Button(label: "清零", icon: "arrowClockwise", onPressed: event "reset" {}),
      ]),
    ],
  ),
);
```

`main.js`

```js
let count = mosaic.storage.get("count") ?? 0;

function save() {
  mosaic.storage.set("count", count);
  render();
}

function render() {
  mosaic.setState({ count: count });
}

mosaic.on("add", (args) => { count += args.by; save(); });
mosaic.on("reset", () => { count = 0; save(); });
mosaic.onCommand("reset", () => { count = 0; save(); mosaic.toast("计数器已清零"); });

render();   // 第一次要自己画一遍，不然界面里的 data.count 是空的
```

更多例子在 `examples/`：`notes`（便签：输入框、列表、存储）、`pomodoro`（番茄钟：定时器、环形进度、网格、复制）、`wordcount`（字数统计：选文件、读文件）、`photos`（相框：选图片、本地图片）、`reminder`（提醒：系统通知，过 10 秒、1 分钟提醒）、`noise`（白噪音：放声音，选本地音频循环放、放网址）。番茄钟到点也会发通知。

数据怎么流动：`main.js` 用 `setState` 给数据 → 界面用 `data.xxx` 显示 → 点按钮触发 `event` → `main.js` 的 `mosaic.on` 处理，再 `setState`。

## 什么时候运行

- 插件**第一次真正用到时**才加载（打开它的页面、首页要显示它的小组件、执行它的命令），和原生插件一样
- 加载后一直在，切走再回来变量还在；**插件被关掉、App 退出后变量就没了**，要留的东西存进 `mosaic.storage`
- 一个插件一个独立的 JS 环境，插件之间互相看不到
- 没有 `window`、`document`、`fetch`、`XMLHttpRequest`、`URL`、`require`（定时器要 `"api": 2`），也不能 `import` 别的文件；能用的就是 JavaScript 语言本身加 [api.md](api.md) 里的 `mosaic` 和 `console.log`
- 装、换新版本、卸载都**马上生效，不用重启**；换新版本时脚本重新跑，存的数据保留
- 脚本或界面出错时，错误显示在插件界面下面（红字），App 和别的插件不受影响；完整的记录在「调试日志」（插件下面的「看日志」）

## 接口版本

`plugin.json` 的 `api` 写**这个插件需要的接口版本**（现在是 `1` 到 `5`）。

- **只加不改**：以后加新组件、新接口、新权限时，接口版本加 1；已经有的名字、参数、含义不变，老插件不用改就能继续用
- 插件要的版本比 App 支持的高：不能导入，提示「需要更新 Mosaic」
- 用到了新版本才有的东西，`api` 就要写成那个版本，否则装到老 App 上会运行到一半才出错
- 实在要改掉老接口（比如有安全问题）：写 ADR，并在这里列出来

| 版本 | 变化 |
|---|---|
| 1 | 第一版（P4-1） |
| 2 | 定时器（`timer`）、复制（`clipboardWrite`）；组件 `ProgressBar`、`ProgressRing`、`Grid`，`Label` 的 `tabular`（P4-4a） |
| 3 | 选文件、读文本、存图片（`pickFile`）；组件 `LocalImage`（P4-4b） |
| 4 | 系统通知（`notification`），可以排到以后由系统按时弹（P4-4c-1） |
| 5 | 放声音（`audio`）：网址或用户选的音频，和音乐一次只放一个（P4-4c-2） |
