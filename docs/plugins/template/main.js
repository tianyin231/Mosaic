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
