# 写一个 Mosaic 插件（验证版）

> 插件验证分支 `spike/plugins` 上的说明。接口还会变，正式定下来以后再整理成正式文档。

一个插件就是一个文件夹，里面三个文件：

```
我的插件/
  plugin.json   说明：名字、图标、要什么权限、放在哪里（页面 / 首页小组件 / 命令）
  ui.rfwtxt     界面：用 rfw 文本格式描述，组件是 Mosaic 自己的，样子和 App 一致
  main.js       逻辑：普通的 JavaScript
```

导入：设置 →「关于」→ 开发页面「插件实验室」→「从文件夹导入…」→ **重启 App**。例子见 `examples/notes/`（便签），App 里打包的三个示例在 `assets/plugins/`。

## plugin.json

```json
{
  "id": "notes",                 // 小写字母和数字，字母开头；不能和内置模块重名
  "name": "便签",
  "version": "0.1.0",
  "description": "一句话介绍",
  "icon": "pencil",              // 图标名，见下面的图标表
  "permissions": ["storage"],    // storage：本地存储；network：联网
  "page": true,                  // 有没有自己的页面（侧栏里出现）
  "homeWidget": { "title": "便签", "size": "wide" },   // 首页小组件，size 是 small 或 wide；不要就删掉
  "commands": [ { "id": "clear", "title": "清空便签", "keywords": ["notes"] } ]   // 命令面板里的命令
}
```

## ui.rfwtxt

```
import core;     // 排版：Column、Row、Expanded、Padding、SizedBox、Wrap、Center、Stack……
import mosaic;   // Mosaic 组件（下表）

widget HomeWidget = Label(text: data.count);          // 首页小组件画这个
widget Page = PageFrame(title: "标题", child: ...);    // 页面画这个
```

- `data.xxx`：main.js 里 `mosaic.setState({xxx: ...})` 给的数据
- `event "名字" { 参数: 值 }`：点了以后交给 main.js 的 `mosaic.on("名字", fn)`
- 列表：`...for item in data.items: ListTile(title: item.name)`

| 组件 | 参数 |
|---|---|
| `PageFrame` | `title`、`child` —— 页面外框（标题、边距、滚动） |
| `Card` | `child` |
| `Label` | `text`（文字 / 数字 / 列表会拼起来）、`style`（largeTitle / title / headline / body / callout / caption）、`tone`（primary / secondary / tertiary / accent）、`maxLines`、`align`（center / end） |
| `Button` | `label`、`icon`、`primary`（true 是强调色）、`onPressed` |
| `IconButton` | `icon`、`tooltip`、`onPressed` |
| `ListTile` | `title`、`subtitle`、`icon`、`selected`、`onTap` |
| `Switch` | `value`、`onChanged`（参数里有 `value`） |
| `TextField` | `value`、`placeholder`、`onChanged` / `onSubmitted`（参数里有 `value`） |
| `Icon` | `name`、`size`、`tone`（accent / secondary） |
| `Gap` | `size`（xs / sm / md / lg / xl）—— 间距 |
| `Divider` | —— 分割线 |

图标名：plus minus check x star heart house sun moon bell gear trash copy pencil quotes musicNotes folder file image play pause arrowClockwise magnifyingGlass info warning clock squaresFour list user lock

## main.js

```js
mosaic.setState({ count: 1 });          // 更新界面数据
mosaic.on("add", (args) => { ... });    // 界面事件
mosaic.onCommand("clear", () => { ... });   // 命令面板里的命令
mosaic.storage.get("key") / .set("key", value)   // 本插件自己的存储（要 storage 权限），值可以是任何 JSON
await mosaic.fetch("https://...")       // 拿网页 / 接口的文字（要 network 权限）
mosaic.toast("文字")                     // 轻提示
mosaic.log("调试信息")                   // 打到 flutter run 的终端里
```

出错时，错误会显示在插件界面下面（红字）。
