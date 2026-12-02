# main.js：JavaScript 接口

全局只有一个对象 `mosaic`（加上调试用的 `console.log`，和 `mosaic.log` 一样）。语法可以用现代 JavaScript（箭头函数、`async` / `await`、模板字符串、`??`）。

| 接口 | 权限 | 说明 |
|---|---|---|
| `mosaic.setState(对象)` | — | 更新界面数据 |
| `mosaic.on(名字, fn)` | — | 处理界面事件 |
| `mosaic.onCommand(id, fn)` | — | 处理命令面板里的命令 |
| `mosaic.storage.get(键)` / `.set(键, 值)` | `storage` | 本插件自己的存储 |
| `mosaic.fetch(地址)` | `network` | 读取网上的内容 |
| `mosaic.toast(文字)` | — | 轻提示 |
| `mosaic.log(…)` | — | 写日志 |
| `setTimeout` / `setInterval` / `clearTimeout` / `clearInterval` | `timer` | **第 2 版。** 定时器 |
| `mosaic.copy(文字)` | `clipboardWrite` | **第 2 版。** 复制 |
| `mosaic.pickFile(选项)` | `pickFile` | **第 3 版。** 让用户选一个文本文件 |
| `mosaic.images.pick()` / `.list()` / `.remove(id)` | `pickFile` | **第 3 版。** 让用户选图片，存起来显示 |
| `mosaic.notify(选项)` / `mosaic.notify.cancel(id)` | `notification` | **第 4 版。** 系统通知，可以排到以后 |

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

`toast` 在屏幕下方显示一句话，过一会儿自己消失。`log` 写进 App 日志（名字是 `plugin.<id>`），参数用空格连起来。日志里不要写隐私内容。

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

## 出错

- `on` / `onCommand` 的函数抛出的错误、`async` 函数里没接住的错误，都会显示在插件界面下面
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

播放控制（P4-4c-2）以后开放，那时接口版本再加 1。写文件暂时不做。通知不能带按钮、图片、进度条，不能每天重复（要的话每次弹完自己再排下一次）。
