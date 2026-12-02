const FOCUS = 25 * 60 * 1000;
const REST = 5 * 60 * 1000;

const today = () => new Date().toDateString();
const saved = mosaic.storage.get("state") ?? {};

let mode = saved.mode === "rest" ? "rest" : "focus";
let left = saved.left ?? FOCUS;       // 暂停时还剩多少
let end = saved.end ?? 0;             // 正在走：什么时候到；0 是暂停
let total = saved.total ?? 0;
let day = saved.day === today() ? saved.day : today();
let done = saved.day === today() ? saved.done ?? 0 : 0;
let ticker = 0;

const length = () => (mode === "focus" ? FOCUS : REST);
const running = () => end > 0;

// 用「什么时候到」算，不靠数次数：手机切到后台、电脑睡眠时定时器会停，回来还是准的
const remaining = () => (running() ? Math.max(0, end - Date.now()) : left);

function save() {
  mosaic.storage.set("state", { mode, left, end, total, day, done });
}

function show() {
  const seconds = Math.ceil(remaining() / 1000);
  const pad = (n) => String(n).padStart(2, "0");
  mosaic.setState({
    time: `${pad(Math.floor(seconds / 60))}:${pad(seconds % 60)}`,
    mode: mode === "focus" ? "专注" : "休息",
    progress: 1 - remaining() / length(),
    action: running() ? "暂停" : "开始",
    done: done,
    minutes: (done * FOCUS) / 60000,
    total: total,
  });
}

function tick() {
  if (day !== today()) { day = today(); done = 0; }
  if (running() && remaining() === 0) finish();
  show();
}

function watch() {
  clearInterval(ticker);
  ticker = running() ? setInterval(tick, 500) : 0;
}

function change(nextMode) {
  mode = nextMode;
  left = length();
  end = 0;
}

function finish() {
  if (mode === "focus") {
    done++;
    total++;
    change("rest");
    mosaic.toast("专注完成，休息一下");
  } else {
    change("focus");
    mosaic.toast("休息好了，开始下一个");
  }
  update();
}

function update() {
  watch();
  save();
  show();
}

// 到点提醒交给系统：Mosaic 在后台、关掉了也会响（定时器那时候不走）。
// 只在用户操作时改；到点时不动它，不然刚弹出来的通知会被收回去
async function remind() {
  if (!running()) {
    await mosaic.notify.cancel("end");
    return;
  }
  const focus = mode === "focus";
  const ok = await mosaic.notify({
    id: "end",
    title: focus ? "专注结束" : "休息结束",
    body: focus ? "休息 5 分钟吧" : "开始下一个番茄",
    at: end,
  });
  if (!ok) mosaic.toast("系统里关掉了 Mosaic 的通知，到点不会提醒");
}

function toggle() {
  if (running()) {
    left = remaining();
    end = 0;
  } else {
    end = Date.now() + left;
  }
  update();
  return remind();
}

mosaic.on("toggle", toggle);
mosaic.onCommand("toggle", async () => {
  await toggle();
  mosaic.toast(running() ? "番茄钟开始" : "番茄钟暂停");
});
mosaic.on("reset", () => { change(mode); update(); return remind(); });
mosaic.on("skip", () => { change(mode === "focus" ? "rest" : "focus"); update(); return remind(); });
mosaic.on("copy", () => {
  if (mosaic.copy(`今天完成 ${done} 个番茄，专注 ${(done * FOCUS) / 60000} 分钟`)) mosaic.toast("已复制");
});

watch();
tick();
