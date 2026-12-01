let notes = mosaic.storage.get("notes") ?? [];
let draft = "";

function render() {
  mosaic.setState({
    draft: draft,
    notes: notes,
    latest: notes.slice(0, 3),
    summary: notes.length === 0 ? "还没有便签" : `共 ${notes.length} 条（点一条删除）`,
  });
}

function save() {
  mosaic.storage.set("notes", notes);
  render();
}

mosaic.on("type", (args) => { draft = args.value; });

mosaic.on("add", (args) => {
  const text = args.value.trim();
  if (!text) return;
  const now = new Date();
  notes.unshift({
    id: String(now.getTime()),
    text: text,
    time: `${now.getMonth() + 1}月${now.getDate()}日 ${String(now.getHours()).padStart(2, "0")}:${String(now.getMinutes()).padStart(2, "0")}`,
  });
  draft = "";
  save();
});

mosaic.on("remove", (args) => {
  notes = notes.filter((n) => n.id !== args.id);
  save();
  mosaic.toast("删掉了");
});

mosaic.onCommand("clear", () => {
  notes = [];
  save();
  mosaic.toast("便签已清空");
});

render();
