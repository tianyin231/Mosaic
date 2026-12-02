// 选的声音存在 App 里，插件只有 id 和名字；网址要联网权限
let sounds = [];
let current = mosaic.storage.get("current") ?? "";   // 选的声音的 id，或者 "url:网址"
let url = mosaic.storage.get("url") ?? "";
let loop = mosaic.storage.get("loop") ?? true;
let volume = mosaic.storage.get("volume") ?? 0.8;
let state = mosaic.audio.state();                    // { loaded, playing, position, duration }

const isUrl = () => current.startsWith("url:");

function currentName() {
  if (isUrl()) return current.slice(4);
  const s = sounds.find((x) => x.id === current);
  return s ? s.name : "";
}

function save() {
  mosaic.storage.set("current", current);
  mosaic.storage.set("url", url);
  mosaic.storage.set("loop", loop);
  mosaic.storage.set("volume", volume);
}

function render() {
  const percent = `音量 ${Math.round(volume * 100)}%`;
  mosaic.setState({
    title: currentName() || "还没选声音",
    status: state.playing ? `正在放 · ${percent}` : state.loaded ? `暂停了 · ${percent}` : percent,
    action: state.playing ? "暂停" : "放",
    actionIcon: state.playing ? "pause" : "play",
    loop: loop,
    url: url,
    hint: sounds.length === 0 ? "点「添加声音…」选一个本地音频（雨声、风扇声……）" : "点一个开始放",
    sounds: sounds.map((s) => ({ id: s.id, name: s.name, selected: s.id === current })),
  });
}

async function playCurrent() {
  if (!currentName()) {
    mosaic.toast("先选一个声音");
    return;
  }
  try {
    const source = isUrl() ? { url: current.slice(4) } : { sound: current };
    const ok = await mosaic.audio.play({ ...source, title: currentName(), loop: loop });
    if (!ok) mosaic.toast("现在不能出声（可能在通话）");
  } catch (e) {
    mosaic.toast(e.message);
  }
}

async function toggle() {
  if (state.playing) return mosaic.audio.pause();
  if (state.loaded && (await mosaic.audio.resume())) return;
  return playCurrent();
}

mosaic.on("toggle", toggle);
mosaic.onCommand("toggle", toggle);
mosaic.on("stop", () => mosaic.audio.stop());
mosaic.on("choose", (a) => {
  current = a.id;
  save();
  return playCurrent();
});
mosaic.on("pick", async () => {
  try {
    const s = await mosaic.audio.pick();
    if (!s) return;
    sounds = await mosaic.audio.sounds();
    current = s.id;
    save();
    await playCurrent();
  } catch (e) {
    mosaic.toast(e.message);
  }
});
mosaic.on("remove", async () => {
  if (!current || isUrl()) return mosaic.toast("先在「我的声音」里选一个");
  await mosaic.audio.remove(current);
  sounds = await mosaic.audio.sounds();
  current = "";
  save();
  render();
});
mosaic.on("volume", async (a) => {
  volume = Math.min(1, Math.max(0, Math.round((volume + a.by) * 10) / 10));
  save();
  render();
  await mosaic.audio.setVolume(volume);
});
mosaic.on("loop", (a) => {
  loop = a.value;
  save();
  render();
});
mosaic.on("url", (a) => { url = a.value; });
mosaic.on("playUrl", () => {
  const u = url.trim();
  if (!u) return mosaic.toast("先填一个网址");
  current = "url:" + u;
  save();
  return playCurrent();
});

mosaic.audio.on("state", (s) => {
  state = s;
  render();
});
mosaic.audio.on("error", () => mosaic.toast("放不了这个声音"));

render();
mosaic.audio.setVolume(volume);
mosaic.audio.sounds().then((list) => {
  sounds = list;
  render();
});
