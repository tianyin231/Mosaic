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
