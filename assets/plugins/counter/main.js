// 逻辑：普通的 JavaScript。mosaic 是 App 提供的接口：
//   mosaic.setState({...})      更新界面数据（界面里用 data.xxx 读）
//   mosaic.on("事件", fn)       界面上按钮触发的事件
//   mosaic.onCommand("id", fn)  命令面板里的命令（在 plugin.json 里声明）
//   mosaic.storage.get/set      本插件自己的存储（要 "storage" 权限）
//   mosaic.toast("文字")        轻提示
let count = mosaic.storage.get("count") ?? 0;

function render() {
  mosaic.setState({
    count: count,
    hint: count === 0 ? "还没开始" : `已经点了 ${count} 下`,
  });
}

function save() {
  mosaic.storage.set("count", count);
  render();
}

mosaic.on("add", (args) => {
  count += args.by;
  save();
});

mosaic.on("reset", () => {
  count = 0;
  save();
  mosaic.toast("已清零");
});

mosaic.onCommand("reset", () => {
  count = 0;
  save();
  mosaic.toast("计数器已清零");
});

render();
