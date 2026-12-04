<!-- 合成的文件，不要手改。改了 docs/plugins/ 下的文档或模板以后运行：python3 tools/dev/plugin_docs/gen_all_in_one.py -->

---

# 给 AI：怎么写一个 Mosaic 插件

> **给用户：** 想让 AI 帮你写插件时，把 [`all-in-one.md`](all-in-one.md)（这份说明 + 全部接口文档 + 模板，合在一个文件里）发给它，再说你想要什么。
> AI 在这个项目里（比如 Claude Code）的话，直接说「照 docs/plugins/for-ai.md 写一个 xx 插件」就行。
>
> **给 AI：** 下面是写 Mosaic 脚本插件的规则。**只用文档里写了的东西**：没写的组件、接口、图标都不存在，不要凭印象猜（这不是网页，也不是 React / Flutter）。

## 你要交出来的

一个文件夹，**文件夹名就是插件的 `id`**，里面三个 UTF-8 文件：

| 文件 | 是什么 | 文档 |
|---|---|---|
| `plugin.json` | 说明：名字、图标、权限、有没有页面 / 首页小组件 / 命令 | `manifest.md` |
| `ui.rfwtxt` | 界面，rfw 的文本格式，只能用 Mosaic 给的组件 | `ui.md` |
| `main.js` | 逻辑，普通的 JavaScript，全局只有 `mosaic` 和 `console` | `api.md` |

**从模板改起**（`template/`，all-in-one 的最后一节）：它是一个能用的小清单，页面、首页小组件、命令、存储都有，注释说明了每一块。

交给用户时说清楚：

1. 怎么装：电脑上「设置 → 管理插件 → 导入文件夹」；手机上把三个文件压成 zip，「导入压缩包」。要接着改的话，电脑上在插件详情里「连接文件夹」，以后文件一保存就自动重新装上
2. 要了哪些权限、为什么要（用户装之前会看到）
3. 有问题时：插件下面会出现红字和「看日志」，请用户在调试日志里点「复制全部」，把日志贴回来

## 一定要遵守

**plugin.json**

- 标准 JSON，**不能写注释**，不能有多余的逗号
- `id`：小写字母和数字、字母开头（`^[a-z][a-z0-9]*$`），定下来不改；`version` 写成 `0.1.0`
- `api`：写**用到的东西里最高的那个版本**（README「接口版本」那张表；文档里标了「第 N 版」）。写高了用户的 App 装不上，写低了导入时报错
- `permissions`：用到什么能力就声明什么（`permissions.md`），**没用到的不要写**
- `page: true` 就要有 `Page`；写了 `homeWidget` 就要有 `HomeWidget`
- `icon` 和所有图标名只能用 `ui.md` 图标表里的

**ui.rfwtxt**

- 开头 `import core;` 和 `import mosaic;`，不能 import 别的
- 两个名字固定的组件：`widget Page = …;`、`widget HomeWidget = …;`；可以自己定义别的小组件，参数用 `args.xxx`
- **要小数的参数一定带小数点**（`8.0`，写 `8` 不认）；文字用双引号
- 数据从 `data.xxx` 来；列表用 `...for item in data.items: 组件(…)`，**放在 `children` 列表里**
- 分情况用 `switch 值 { true: …, default: … }`
- 优先用 mosaic 组件（`PageFrame`、`Label`、`Button`、`ListTile`、`TextField`……），**不要自己写颜色、字号**，深浅色、手机电脑都是自动的
- `PageFrame` 自己会滚动，里面不要再放竖着撑满的 `ListView` / `Expanded`
- 没有 `Container`、`Image`、core 的 `Icon`（用 mosaic 的 `Icon(name: …)`），没有 HTML / CSS

**main.js**

- 没有 `window`、`document`、`fetch`、`XMLHttpRequest`、`localStorage`、`require`、`import`。联网用 `mosaic.fetch`，存东西用 `mosaic.storage`
- **一开始就调一次 `setState`**（模板里的 `render()`），不然界面上的 `data.xxx` 是空的
- `setState` 的值**不能有 `null` / `undefined`**（嵌套的也不行），没有就用 `""`、`0`、`[]`
- 界面上每个 `event "名字"` 都要有 `mosaic.on("名字", …)`；每个命令都要有 `mosaic.onCommand`
- 变量在插件关掉、App 退出后就没了，要留的存进 `mosaic.storage`
- 一次运行最多 1 秒：不要写长循环、不要一次处理特别多的数据
- `mosaic.fetch` 一定 `try / catch`；返回的是文字，JSON 要自己 `JSON.parse`
- 用户点了之后 5 秒内才能做的：`mosaic.copy`、`mosaic.pickFile`、`mosaic.images.pick`、`mosaic.audio.pick`、`mosaic.audio.play`
- 定时器（`setTimeout` / `setInterval`，要 `timer` 权限）只在 Mosaic 开着时走；到点提醒用 `mosaic.notify` 的 `at`
- 显示给人看的文字直接写中文就行（插件不用翻译文件）；日志里不要写隐私内容

## 调试

- `console.log`（也有 `console.warn`、`console.error`）写的东西、插件出的错、被停下的原因，都在「设置 → 管理插件 → 这个插件 → 调试日志」里，正式版也有；对象会显示成 JSON
- 插件出错时，界面下面有红字和「看日志」按钮
- 日志只在内存里，App 关掉就没了
- 电脑上连接了文件夹的插件，文件一保存就自动重新装上，调试日志里有「装上了」；没装上的原因（写错了、要了新权限）也在调试日志里

## 写完检查一遍

- [ ] 文件夹名 = `id`；`plugin.json` 是合法 JSON，没有注释
- [ ] `api` 是用到的最高版本；用到的权限都声明了，没用到的没写
- [ ] `ui.rfwtxt` 只用了 `ui.md` 里的组件和图标；小数带小数点；`Page` / `HomeWidget` 和 `plugin.json` 对得上
- [ ] 每个 `event` 有 `mosaic.on`，每个命令有 `mosaic.onCommand`
- [ ] 一开始调了 `setState`，里面没有 `null` / `undefined`
- [ ] 联网有 `try / catch`；没有长循环

## 常见的报错

| 看到的 | 原因 / 改法 |
|---|---|
| 这个插件要用第 N 版接口，需要更新 Mosaic | `api` 写高了，或者用户的 App 太旧 |
| 「xx」要用第 N 版接口，把 plugin.json 的 api 改成 N | `api` 写低了 |
| ui.rfwtxt 第 N 行写得不对 | 语法：少了逗号、括号，小数没带小数点，文字没用双引号 |
| ui.rfwtxt 的「A」用了没有的组件「B」 | B 不在 `ui.md` 的组件表里 |
| 界面触发了「xx」，但 main.js 里没有对应的 mosaic.on | 漏了 `mosaic.on("xx", …)`，或者名字拼错了 |
| xx 要先在 plugin.json 的 permissions 里声明「yy」 | 漏了权限 |
| mosaic.setState 的「xx」里有 null 或 undefined | 换成 `""`、`0`、`[]` |
| 插件卡住了，已经停下来 | 一次运行超过 1 秒：有死循环，或者一次做太多 |
| 界面是空的、没反应 | 忘了一开始 `setState`；或者 `main.js` 一开始就出错（看调试日志） |

---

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

---

# plugin.json：插件说明

标准的 JSON（不能写注释）。例子见 [README.md](README.md)。

| 字段 | 类型 | 必填 | 说明 |
|---|---|---|---|
| `api` | 整数 | ✅ | 需要的接口版本，`1` 到 `5`（规则见 README「接口版本」） |
| `id` | 文字 | ✅ | 全局唯一，只能用小写字母和数字、字母开头（`^[a-z][a-z0-9]*$`）。**定下来就不改**：存的数据、路由都靠它 |
| `name` | 文字 | ✅ | 显示的名字 |
| `version` | 文字 | ✅ | 插件自己的版本，`主.次.修订`，比如 `0.1.0` |
| `author` | 文字 | | 作者，显示在插件详情里 |
| `description` | 文字 | | 一句话说明，显示在插件管理页里 |
| `icon` | 文字 | | 图标名（[ui.md 的图标表](ui.md#图标)），默认 `squaresFour` |
| `permissions` | 文字列表 | | 要用的权限（[permissions.md](permissions.md)），默认没有 |
| `page` | 真 / 假 | | 有没有自己的页面。`true` 时出现在导航里，画 `ui.rfwtxt` 的 `Page` |
| `homeWidget` | 对象 | | 首页小组件，画 `ui.rfwtxt` 的 `HomeWidget`。没有就不写 |
| `homeWidget.title` | 文字 | | 小组件标题，默认用 `name` |
| `homeWidget.size` | 文字 | | `small`（占 1 列，默认）或 `wide`（占 2 列） |
| `commands` | 列表 | | 命令面板里的命令 |
| `commands[].id` | 文字 | ✅ | 插件里唯一，对应 `mosaic.onCommand(id, …)` |
| `commands[].title` | 文字 | ✅ | 显示的名字 |
| `commands[].keywords` | 文字列表 | | 额外能搜到它的词（英文、拼音……） |

## 导入时的检查

下面这些情况**不能导入**，并说清楚哪里不对：

- 不是合法的 JSON；必填的字段没有，或者类型不对
- `id` 格式不对、和原生插件重名，或者是保留字（`shell`、`app`、`core`、`design`、`common`、`l10n`）
- `api` 比 App 支持的高
- `permissions` 里有不认识的权限
- 写的 `api` 低，却用了更高版本才有的权限、组件
- `page` 是 `true` 但 `ui.rfwtxt` 里没有 `Page`；写了 `homeWidget` 但没有 `HomeWidget`；这两样都要有 `ui.rfwtxt`
- `ui.rfwtxt` 语法不对（带上行号）、用了没有的组件、组件自己套自己、import 了 `core` 和 `mosaic` 以外的
- `version` 不是 `数字.数字.数字`；命令 `id` 重复；`homeWidget.size` 不是 `small` / `wide`

不认识的字段直接忽略。同一个 `id` 已经装了：当作更新，数据保留。

App 自动给有页面的插件加一条「打开 xx」命令，不用自己写。

## 放在哪

- 插件文件：`<应用数据目录>/plugins/<id>/`
- `mosaic.storage` 存的数据：设置里的 `<id>.data.<键>`。选的图片在 `<应用数据目录>/modules/<id>/images/`。卸载时默认留着，用户也可以选连数据一起删

---

# ui.rfwtxt：界面

用 rfw（Flutter 官方的 Remote Flutter Widgets）的文本格式描述界面。App 会画两个名字固定的组件：

- `Page`：插件的页面（`plugin.json` 里 `page: true`）
- `HomeWidget`：首页小组件的内容（外面的卡片和标题由 App 画）

```
import core;      // 排版
import mosaic;    // Mosaic 组件

widget HomeWidget = Label(text: data.summary);
widget Page = PageFrame(title: "标题", child: Header());
widget Header = Row(children: [ Label(text: "可以拆成自己的小组件") ]);
```

## 语法

- 参数写 `名字: 值`；文字用双引号；**小数要带小数点**（`8.0`，写 `8` 是整数，要小数的参数不认）；`//` 是注释
- `data.xxx`：`main.js` 里 `setState` 给的数据；列表里取一项用 `data.items.0`
- 重复：`...for item in data.items: ListTile(title: item.name)`，放在列表里
- 分情况：`switch data.done { true: Icon(name: "check"), default: Gap(size: "md") }`
- 事件：`onPressed: event "名字" { id: item.id }`，交给 `main.js` 的 `mosaic.on("名字", …)`
- 自己的小组件：`widget 名字 = …;`，参数用 `args.xxx` 取

## mosaic 组件

样子全部来自设计 token，深浅色、强调色、密度、手机和电脑的差别都不用管。**优先用这些**，不要自己写颜色和字号。

| 组件 | 参数 |
|---|---|
| `PageFrame` | `title`、`child`。页面的外框：标题、边距、滚动、避开 Dock |
| `Card` | `child`。卡片 |
| `Label` | `text`（文字、数字、真假，或者它们的列表，会拼起来）、`style`（`largeTitle` / `title` / `headline` / `body` / `callout` / `caption`，默认 `body`）、`tone`（`primary` / `secondary` / `tertiary` / `accent`，默认 `primary`）、`maxLines`（整数）、`align`（`center` / `end`）、`tabular`（`true` 时数字等宽，倒计时不会左右晃） |
| `Button` | `label`、`icon`、`primary`（`true` 是强调色，一个界面最多一个）、`onPressed`。没有 `onPressed` 是禁用状态 |
| `IconButton` | `icon`、`tooltip`（必填，读屏要用）、`onPressed` |
| `ListTile` | `title`、`subtitle`、`icon`、`selected`、`onTap` |
| `Switch` | `value`、`onChanged`（事件参数里多一个 `value`：新的状态） |
| `TextField` | `value`、`placeholder`、`onChanged`、`onSubmitted`（事件参数里多一个 `value`：输入的文字） |
| `Icon` | `name`、`size`（小数）、`tone`（`primary` / `accent` / `secondary`） |
| `Gap` | `size`（`xs` / `sm` / `md` / `lg` / `xl`，默认 `md`）。间距，横竖都撑开 |
| `Divider` | 分割线 |
| `ProgressBar` | **第 2 版。** `value`（0–1）、`label`（读屏读的名字）。横着占满，放在 `Row` 里要包 `Expanded` |
| `ProgressRing` | **第 2 版。** `value`（0–1）、`size`（外圈直径，默认 160）、`label`、`child`（放在中间） |
| `Grid` | **第 2 版。** `minItemWidth`（每格至少多宽，默认 140）、`gap`（同 `Gap` 的 `size`）、`children`。自动分列、一行等高；不滚动，适合几十个以内 |
| `LocalImage` | **第 3 版。** 用户选给这个插件的图片。`image`（`mosaic.images.pick()` 给的 id）、`fit`（`cover` 铺满，默认 / `contain` 完整显示）、`width`、`height`、`label`（读屏读的名字，没有就不读）。圆角；没有这张图时显示图标。要能点，外面包 `GestureDetector` |

`TextField` 自己记着正在输入的文字，`value` 变了才会换掉。要在提交后清空：`onChanged` 时记下文字并 `setState`，提交后设成 `""`。

## core 组件

rfw 2.0.0 自带的排版组件，参数名和 Flutter 的一样，枚举写成文字（`crossAxisAlignment: "start"`）：

`Align` `AnimationDefaults` `AspectRatio` `Center` `ClipRRect` `ColoredBox` `Column` `DefaultTextStyle` `Directionality` `Expanded` `Flexible`
`FittedBox` `FractionallySizedBox` `GestureDetector` `GridView` `IconTheme` `IntrinsicHeight` `IntrinsicWidth` `ListBody` `ListView`
`Opacity` `Padding` `Placeholder` `Positioned` `Rotation` `Row` `SafeArea` `Scale` `SingleChildScrollView` `SizedBox`
`SizedBoxExpand` `SizedBoxShrink` `Spacer` `Stack` `Text` `Wrap`

**去掉的三个：**

- `Image`、`Container`：能自己去网上拿图片，会绕过联网权限。本地图片用 `LocalImage`
- `Icon`：和 mosaic 的 `Icon` 重名。rfw 按 import 的先后找组件，不去掉的话 `import core;` 写在前面时用到的是 core 的那个，`name` 参数不起作用

注意：`PageFrame` 已经能滚动，里面不要再放会撑满的 `ListView` / `Expanded`（竖直方向），列表用 `...for` 展开。

## 图标

`plus` `minus` `check` `x` `star` `heart` `house` `sun` `moon` `bell` `gear` `trash` `copy` `pencil` `quotes` `musicNotes`
`folder` `file` `image` `play` `pause` `arrowClockwise` `magnifyingGlass` `info` `warning` `clock` `squaresFour` `list` `user` `lock`

`plugin.json` 的 `icon`、`Button` / `IconButton` / `ListTile` 的 `icon`、`Icon` 的 `name` 都用这张表里的名字。名字不认识时不报错：`IconButton` 和 `Icon` 显示问号，`plugin.json` 的 `icon` 用 `squaresFour`，其他的不显示图标。

---

# main.js：JavaScript 接口

全局只有一个对象 `mosaic`，加上调试用的 `console`（`log` / `info` / `debug` 和 `mosaic.log` 一样；`warn`、`error` 在调试日志里标成「注意」「错误」）。语法可以用现代 JavaScript（箭头函数、`async` / `await`、模板字符串、`??`）。

| 接口 | 权限 | 说明 |
|---|---|---|
| `mosaic.setState(对象)` | — | 更新界面数据 |
| `mosaic.on(名字, fn)` | — | 处理界面事件 |
| `mosaic.onCommand(id, fn)` | — | 处理命令面板里的命令 |
| `mosaic.storage.get(键)` / `.set(键, 值)` | `storage` | 本插件自己的存储 |
| `mosaic.fetch(地址)` | `network` | 读取网上的内容 |
| `mosaic.toast(文字)` | — | 轻提示 |
| `mosaic.log(…)` | — | 写调试日志 |
| `setTimeout` / `setInterval` / `clearTimeout` / `clearInterval` | `timer` | **第 2 版。** 定时器 |
| `mosaic.copy(文字)` | `clipboardWrite` | **第 2 版。** 复制 |
| `mosaic.pickFile(选项)` | `pickFile` | **第 3 版。** 让用户选一个文本文件 |
| `mosaic.images.pick()` / `.list()` / `.remove(id)` | `pickFile` | **第 3 版。** 让用户选图片，存起来显示 |
| `mosaic.notify(选项)` / `mosaic.notify.cancel(id)` | `notification` | **第 4 版。** 系统通知，可以排到以后 |
| `mosaic.audio.play(选项)` 等 | `audio` | **第 5 版。** 放声音：网址或用户选的音频 |

## mosaic.setState(对象)

把对象里的每一项交给界面，界面用 `data.<名字>` 读。**按最外层的名字覆盖**：没提到的名字保持原样，提到的整个换掉（不会深入合并）。

```js
mosaic.setState({ count: 3, items: [{ name: "牛奶", done: false }] });
```

值可以是文字、数字、真假、列表、对象，可以嵌套。**不能是 `null` / `undefined`**（里面嵌套的也不行），没有的就用 `""`、`0`、`[]`。

## mosaic.on(名字, fn)

界面触发 `event "名字" { … }` 时调用 `fn(args)`，`args` 就是花括号里的参数。组件自己带的参数（比如 `TextField` 的 `value`）也在里面。
同一个名字再 `on` 一次会换掉前一个。界面触发了没有人处理的事件算错误。

## mosaic.onCommand(id, fn)

用户在命令面板里执行 `plugin.json` 里声明的命令时调用，没有参数。这时插件的页面不一定打开着，要让用户知道做了什么就 `toast`。

## mosaic.storage

```js
const list = mosaic.storage.get("list") ?? [];   // 没存过是 undefined
mosaic.storage.set("list", list);                // 值可以是任何能变成 JSON 的东西
```

马上返回，不用 `await`。适合设置和少量数据，不要拿来存大文件。

## mosaic.fetch(地址)

```js
try {
  const data = JSON.parse(await mosaic.fetch("https://example.com/data.json"));
} catch (e) {
  mosaic.toast(`获取失败：${e.message}`);
}
```

- 只有 GET，返回内容的文字（UTF-8）。和浏览器的 `fetch` 不一样，**没有 Response 对象**，`await` 出来就是文字
- 没有权限、地址不是 http / https、连不上（连接超过 10 秒，整个超过 30 秒）、内容超过 5 MB、状态码 ≥ 400：抛出 `Error`，一定要 `catch`

## mosaic.toast(文字) / mosaic.log(…)

`toast` 在屏幕下方显示一句话，过一会儿自己消失。

`log`（和 `console.log` 一样）写进这个插件的**调试日志**：「设置 → 管理插件 → 这个插件 → 调试日志」，正式版也有，可以「复制全部」。参数用空格连起来，对象、列表显示成 JSON，`Error` 带上堆栈。

- 每个插件留最近 300 条，一条最长 2000 字；**只在内存里**，App 关掉就没了
- 插件出的错、被停下的原因、联网失败也会记在里面；出错时插件界面下面有「看日志」
- 日志里不要写隐私内容（密码、验证码……）

## 定时器（第 2 版）

和浏览器里一样：`setTimeout(fn, 毫秒, …参数)`、`setInterval(fn, 毫秒, …参数)`，返回编号，用 `clearTimeout` / `clearInterval` 取消。第一个参数要是函数，不能是文字。

- 同时最多 32 个；`setInterval` 最短 100 毫秒，`setTimeout` 最短 10 毫秒，最长 24 小时
- **只在 Mosaic 开着时走**：手机切到后台、电脑睡眠时会停。要准的话存「什么时候到」，用 `Date.now()` 算还剩多少（看番茄钟的例子），不要数次数
- 插件被关掉、停下来以后全部取消。插件没加载时（App 刚启动、还没打开过它）也不会走
- 10 秒里定时任务一共跑了 5 秒以上：插件停下来（界面会被拖得一顿一顿的）

## mosaic.copy(文字)（第 2 版）

把文字放进剪贴板，成功返回 `true`。**要在用户点了之后 5 秒以内**（点按钮、执行命令都算），所以可以先 `await mosaic.fetch(…)` 再复制；在后台、定时器里自己复制不行。最多 10 万字。不会自动提示，要的话自己 `toast`。

## mosaic.pickFile(选项)（第 3 版）

```js
mosaic.on("open", async () => {
  try {
    const file = await mosaic.pickFile({ types: ["txt", "md"] });   // types 可以不写
    if (!file) return;                  // 用户取消了
    const text = await file.text();     // file.name 名字、file.size 字节数
  } catch (e) {
    mosaic.toast(e.message);
  }
});
```

弹系统的选择框，用户选了才给。要在用户点了之后 5 秒内调用，一次只能有一个选择框。`text()` 最大 5 MB，自动认 UTF-8 / UTF-16 / GBK，二进制文件抛 `Error`。
`file` 只在插件这次运行时有效，**要留的内容自己存进 `storage`**；最多记着最近选的 20 个。

## mosaic.images（第 3 版）

```js
const id = await mosaic.images.pick();      // 用户选一张；取消是 null
const ids = await mosaic.images.list();     // 存着的全部 id，先选的在前
await mosaic.images.remove(id);
```

选的图片缩小（最长边 1200）存一份副本，原图不动、以后删了也还能显示。界面里用 `LocalImage(image: id)`。
脚本**只有 id，拿不到图片内容**。最多 60 张，一张最大 30 MB。插件卸载时选「连数据一起删」会一起删掉。

## mosaic.notify(选项)（第 4 版）

```js
// 马上弹
await mosaic.notify({ title: "下载好了", body: "3 个文件" });

// 排到以后：到点由系统弹出来，Mosaic 在后台、关掉了也会弹
await mosaic.notify({ id: "end", title: "专注结束", body: "休息 5 分钟吧", at: Date.now() + 25 * 60 * 1000 });
await mosaic.notify.cancel("end");   // 不弹了（已经弹出来的也收回）
```

- `title` 标题（不写就用插件的名字，最多 100 字）、`body` 正文（最多 500 字）
- `at` 什么时候弹：毫秒数（和 `Date.now()` 一样）或者 `Date`。不写、或者已经过了，就是马上弹。最多排到 366 天以后
- `id` 自己起的名字（最多 64 字），**同一个 `id` 只有一条**：再发一次会换掉前一条，还没到点的前一条就不弹了。不写 `id` 的都算同一条
- 返回 `true`；返回 `false` 是用户在系统里关掉了 Mosaic 的通知（安卓 13 及以上装插件时会问一次）。可以 `toast` 提醒一下
- 用错了（没有权限、太长、太频繁）抛出 `Error`
- 用户点了通知：打开 Mosaic，跳到这个插件的页面
- 通知上一定带插件的名字（安卓在顶上、Windows 在正文下面）。插件被关掉、卸载时，它排着的通知全部取消
- 排着的最多 8 条；马上弹的每分钟最多 5 条；排的每分钟最多 30 次
- 定时器只在 Mosaic 开着时走，**到点提醒要用 `at`**，不要用 `setTimeout` 再 `notify`

平台的差别：

- **安卓**：到点准时弹。小米、华为等手机要在系统设置里给 Mosaic「自启动」、省电策略选「无限制」，不然 App 被划掉以后可能不弹。手机重启后会自动重新排上
- **Windows**：已经弹出来的收不回（`cancel` 只能取消还没到点的）；Mosaic 关着时点通知不会打开它，只起提醒作用
- 别的平台（以后的 macOS、iOS）还不能发，返回 `false`

## mosaic.audio（第 5 版）

```js
// 放网上的（还要 network 权限）
await mosaic.audio.play({ url: "https://example.com/episode1.mp3", title: "第 1 集", artist: "某播客" });

// 放用户选的：先让用户选一个，存起来以后都能放
const sound = await mosaic.audio.pick();          // { id, name }；取消是 null
await mosaic.audio.play({ sound: sound.id, loop: true });   // loop：单曲循环，中间不停顿（白噪音）
const all = await mosaic.audio.sounds();          // [{ id, name }]，先选的在前
await mosaic.audio.remove(sound.id);

await mosaic.audio.pause();
await mosaic.audio.resume();
await mosaic.audio.seek(30000);                   // 毫秒
await mosaic.audio.setVolume(0.5);                // 0–1
await mosaic.audio.stop();                        // 停下，通知栏上的播放控制也去掉
const s = mosaic.audio.state();                   // { loaded, playing, position, duration }（毫秒），马上返回

mosaic.audio.on("state", (s) => mosaic.setState({ playing: s.playing }));   // 同上
mosaic.audio.on("ended", () => { /* 放完了（不循环时）：可以接着放下一集 */ });
mosaic.audio.on("next", () => { /* 通知栏、耳机键按了下一首 */ });
mosaic.audio.on("previous", () => {});
mosaic.audio.on("error", () => mosaic.toast("放不了"));
```

- `play` 的选项：`url`（http / https）或 `sound`（`pick` 给的 id）二选一；`title`、`artist`（最多 100 字；不写标题用选的文件名或插件名）；`cover`（`mosaic.images` 的图片 id，显示在通知栏、锁屏上）；`loop`；`from`（从第几毫秒开始）
- `play`、`resume` 返回 `true`；返回 `false` 是系统现在不让出声（比如正在打电话）
- **和音乐一次只放一个**：插件开始放时音乐暂停；用户回去放音乐时插件暂停（收到 `state`，`playing: false`），不会自己接着放
- **不能自己突然出声**：`play`、`resume` 要在用户点了之后 5 秒内，或者插件本来就在放（`ended`、`next` 里接着放下一个可以）。暂停、停下、跳转、调音量随时都行
- 通知栏、锁屏、耳机键、Windows 媒体卡片上显示插件给的标题，「歌手」后面一定带插件的名字；按暂停、下一首等交给插件（暂停、继续、拖进度 App 自己处理，下一首、上一首发 `next`、`previous` 给插件）
- 来电、别的 App 出声时暂停，结束后接着放；拔耳机暂停；导航播报时压低音量（和音乐一样）
- Mosaic 在后台、锁屏时照常放；插件被关掉、卸载、卡住停下来时马上停
- `state` 事件：开始、暂停、知道时长、跳转时各一次，放的时候每秒一次
- 选的音频：单个最大 100 MB，最多 20 个；存的是副本，原文件删了也能放；插件**读不到内容、拿不到路径**；卸载时选「连数据一起删」会一起删
- 一个插件一个播放器：再 `play` 就换掉正在放的

## 出错

- `on` / `onCommand` 的函数抛出的错误、`async` 函数里没接住的错误，都会显示在插件界面下面，也记进调试日志（带堆栈：哪个文件、第几行）
- `main.js` 一开始就出错：后面的代码不会执行，界面还会画，但数据是空的
- JS 在界面线程上跑，**不要写长时间的循环**：跑的时候界面是停住的

## 上限

| | 上限 | 超了 |
|---|---|---|
| 一次运行（脚本启动、一个事件、一段 `await` 之后的代码） | 1 秒 | 插件停下来 |
| 内存 | 64 MB | 没接住的话插件停下来 |
| 递归 | 几百层 | 普通错误（`stack overflow`） |

「停下来」= 脚本不再跑，界面留着最后的样子，下面说明原因，用户可以点「重新启动」。变量没了，`storage` 里的还在。

## 还没有的

写文件暂时不做。插件包里还不能自带音频（要放声音只能用网址或用户选的）；不能和音乐「混着放」。通知不能带按钮、图片、进度条，不能每天重复（要的话每次弹完自己再排下一次）。

---

# 权限

要用 App 的能力，先在 `plugin.json` 的 `permissions` 里声明。没声明就调用：**调用不成功，错误显示在插件界面下面**，App 不会崩。
导入时把声明的权限列给用户看，确认了才装；更新时标出**新要的**。装好以后在插件详情里随时能看到。

| 权限 | 可以用什么 | 范围 |
|---|---|---|
| `storage` | `mosaic.storage` | 只能读写**这个插件自己**的数据，看不到别的插件、别的模块的 |
| `network` | `mosaic.fetch` | 读取任意 http / https 地址的内容（只有 GET） |
| `timer` | `setTimeout`、`setInterval` | **第 2 版。** Mosaic 开着的时候到时间自动运行 |
| `pickFile` | `mosaic.pickFile`、`mosaic.images` | **第 3 版。** 读用户在选择框里**亲手选的**文件、图片。拿不到路径，不能自己翻文件夹，不能写 |
| `clipboardWrite` | `mosaic.copy` | **第 2 版。** 用户点了之后 5 秒内能写剪贴板。**只能写** |
| `audio` | `mosaic.audio` | **第 5 版。** 放网上的音频（**还要 `network`**）或用户选的音频文件。和音乐一次只放一个：开始放时音乐暂停。插件只拿到选的音频的 id 和名字，读不到内容 |
| `notification` | `mosaic.notify` | **第 4 版。** 弹系统通知；也能排到以后，由系统按时弹出来，**Mosaic 关着也会弹**。通知上一定带插件的名字；排着的最多 8 条，马上弹的每分钟最多 5 条 |

不用声明就能用的：`setState`、`on`、`onCommand`、`toast`、`log`。

代码里是 `PluginPermission`（`lib/core/module/plugin_info.dart`），名字一样；**名字定下来就不改**。
加新权限时：枚举、这张表、`app_zh.arb` 里的说明、接口版本一起改（`test/core/module/plugin_info_test.dart` 会检查这张表）。

## 永远不开放的

- 密码和 2FA（「密码」模块）的任何数据和操作，连条目名称都拿不到，声明什么权限都不行（AGENTS 铁律 2、7）
- 别的插件、别的模块的数据和设置
- **文件的路径、列文件夹、写文件**：只给用户选的那一个文件的名字、大小和文字内容；选择框也只能在用户点了之后弹
- **图片的内容**：插件只拿到 id，能显示，读不到像素，也就没法传出去；存的是缩小重新编码的副本，没有拍摄位置
- **读剪贴板**：用户可能刚复制过密码、验证码。写也只能在用户点了之后，不然插件可以在后台偷偷换掉复制的内容（比如换成别人的收款地址）
- **自己突然出声**：开始放（`play`、`resume`）要用户 5 秒内在插件里点过，或者它本来就在放（放完接下一个）
- **冒充别的 App 发通知**：通知上一定显示是哪个插件发的；插件只能管自己的通知，碰不到别的插件、音乐的通知
- 绕过权限联网：rfw 自带的 `Image`、`Container`（能自己去网上拿图片）不给插件用；QuickJS 自带的 fetch / XMLHttpRequest 不打开

## 怎么实现的（给改 App 的人看）

JS 只能通过一个通道（`sendMessage('mosaic', JSON)`）和 App 说话，**权限在 Dart 这边、在这一个地方检查**。
JS 里的 `mosaic` 对象只是个壳，改它绕不过权限。新接口一律在同一个地方检查。

原生插件不声明权限：它们跟着 App 一起编译、一起更新，和 App 本身一样可信。

---

# 模板：template/

## plugin.json

```json
{
  "api": 1,
  "id": "myplugin",
  "name": "我的插件",
  "version": "0.1.0",
  "author": "你的名字",
  "description": "一个小清单：写一条、点一下打勾。照着改成你自己的",
  "icon": "check",
  "permissions": ["storage"],
  "page": true,
  "homeWidget": { "title": "我的插件", "size": "small" },
  "commands": [
    { "id": "clearDone", "title": "我的插件：清掉做完的", "keywords": ["todo", "清单"] }
  ]
}
```

## ui.rfwtxt

```
// 界面（docs/plugins/ui.md）。App 会画两个名字固定的组件：
//   Page        插件的页面（plugin.json 里 "page": true）
//   HomeWidget  首页小组件的内容（外面的卡片和标题由 App 画）
// data.xxx 是 main.js 里 mosaic.setState 给的数据；event "名字" 交给 main.js 的 mosaic.on("名字", …)
import core;
import mosaic;

widget HomeWidget = Column(
  crossAxisAlignment: "start",
  children: [
    Label(text: data.left, style: "largeTitle"),
    Label(text: "件没做完", tone: "secondary"),
  ],
);

widget Page = PageFrame(
  title: "我的插件",
  child: Column(
    crossAxisAlignment: "stretch",
    children: [
      Row(
        children: [
          Expanded(
            child: TextField(
              placeholder: "写一条，回车添加",
              value: data.draft,
              onChanged: event "type" {},
              onSubmitted: event "add" {},
            ),
          ),
          Gap(size: "sm"),
          Button(label: "添加", icon: "plus", primary: true, onPressed: event "add" {}),
        ],
      ),
      Gap(size: "md"),
      Label(text: data.summary, style: "caption", tone: "secondary"),
      Gap(size: "sm"),
      // 列表：一项一个 Item（自己定义的小组件，在下面）
      ...for item in data.items:
        Item(item: item),
    ],
  ),
);

// 自己的小组件：参数用 args.xxx 取
widget Item = ListTile(
  title: args.item.text,
  // 分情况：做完的打勾
  icon: switch args.item.done { true: "check", default: "minus" },
  selected: args.item.done,
  onTap: event "toggle" { id: args.item.id },
);
```

## main.js

```js
// 逻辑（docs/plugins/api.md）。普通的 JavaScript，全局只有 mosaic 和 console。
// console.log 写的东西在「设置 → 管理插件 → 这个插件 → 调试日志」里看。

// 存的数据：mosaic.storage 要在 plugin.json 里声明 "storage" 权限
let items = mosaic.storage.get("items") ?? [];
let draft = "";

// 把数据交给界面。值不能是 null / undefined，没有就用 ""、0、[]
function render() {
  const left = items.filter((i) => !i.done).length;
  mosaic.setState({
    draft: draft,
    items: items,
    left: left,
    summary: items.length === 0 ? "还没有，写一条试试" : `共 ${items.length} 条，点一下打勾`,
  });
}

function save() {
  mosaic.storage.set("items", items);
  render();
}

// 输入框每次变化：记下来，按钮「添加」时要用
mosaic.on("type", (args) => { draft = args.value; });

// 回车（args.value 是输入的文字）或者点「添加」（没有 args.value，用记下来的）
mosaic.on("add", (args) => {
  const text = (args.value ?? draft).trim();
  if (!text) return;
  items.unshift({ id: String(Date.now()), text: text, done: false });
  draft = "";
  console.log("添加了", text);
  save();
});

mosaic.on("toggle", (args) => {
  const item = items.find((i) => i.id === args.id);
  if (!item) return;
  item.done = !item.done;
  save();
});

// 命令面板里的命令（plugin.json 的 commands）。这时页面不一定开着，用 toast 告诉用户做了什么
mosaic.onCommand("clearDone", () => {
  const before = items.length;
  items = items.filter((i) => !i.done);
  save();
  mosaic.toast(`清掉了 ${before - items.length} 条`);
});

// 第一次要自己画一遍，不然界面里的 data.xxx 是空的
render();
```
