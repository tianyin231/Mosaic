let photos = [];                                   // 图片的 id；图片本身在 Mosaic 那边
let current = mosaic.storage.get("current") ?? "";

function show() {
  if (!photos.includes(current)) current = photos[0] ?? "";
  mosaic.storage.set("current", current);
  mosaic.setState({
    empty: photos.length === 0,
    current: current,
    hint: photos.length === 0 ? "还没有照片" : `${photos.length} 张，点一张放到首页`,
    photos: photos.map((id) => ({ id: id, mark: id === current ? "在首页" : " " })),
    removable: photos.length === 0 ? [] : [1],
  });
}

async function reload() {
  photos = await mosaic.images.list();
  show();
}

mosaic.on("add", async () => {
  try {
    const id = await mosaic.images.pick();
    if (!id) return;                               // 用户取消了
    current = id;
    await reload();
  } catch (e) {
    mosaic.toast(e.message);
  }
});

mosaic.on("select", (args) => { current = args.id; show(); });

mosaic.on("next", () => {
  current = photos[(photos.indexOf(current) + 1) % photos.length];
  show();
});

mosaic.on("remove", async () => {
  await mosaic.images.remove(current);
  await reload();
});

show();
reload();
