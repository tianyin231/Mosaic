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
