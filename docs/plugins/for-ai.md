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
