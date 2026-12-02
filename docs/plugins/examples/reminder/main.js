// 一次只排一条（id 都是 "next"）：再排一次会换掉前一条
let text = "";
let at = mosaic.storage.get("at") ?? 0;   // 排到什么时候；0 是没有

const pad = (n) => String(n).padStart(2, "0");
const clock = (ms) => {
  const d = new Date(ms);
  return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
};

function render() {
  mosaic.setState({
    text: text,
    status: at > Date.now() ? `${clock(at)} 提醒你` : "现在没有排着的提醒",
  });
}

async function remind(when) {
  const ok = await mosaic.notify({
    id: "next",
    title: text.trim() || "时间到了",
    body: when ? `${clock(when)} 的提醒` : "",
    at: when,
  });
  if (!ok) {
    mosaic.toast("系统里关掉了 Mosaic 的通知");
    return;
  }
  at = when ?? 0;
  mosaic.storage.set("at", at);
  render();
  if (when) mosaic.toast(`排好了：${clock(when)}`);
}

mosaic.on("type", (args) => { text = args.value; });
mosaic.on("later", (args) => remind(Date.now() + args.seconds * 1000));
mosaic.on("now", () => remind());
mosaic.on("cancel", async () => {
  await mosaic.notify.cancel("next");
  at = 0;
  mosaic.storage.set("at", at);
  render();
  mosaic.toast("取消了");
});

render();
