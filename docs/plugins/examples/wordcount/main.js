let result = "";

function show(name, stats) {
  mosaic.setState({ name: name, stats: stats });
}

mosaic.on("open", async () => {
  try {
    const file = await mosaic.pickFile({ types: ["txt", "md", "srt", "lrc", "csv", "json"] });
    if (!file) return;                             // 用户取消了
    const text = await file.text();
    const stats = [
      { label: "汉字", value: (text.match(/[一-鿿]/g) ?? []).length },
      { label: "英文单词", value: (text.match(/[A-Za-z]+/g) ?? []).length },
      { label: "全部字符", value: [...text].length },
      { label: "行", value: text.split("\n").length },
    ];
    result = `${file.name}：` + stats.map((s) => `${s.label} ${s.value}`).join("，");
    show(file.name, stats);
  } catch (e) {
    show(e.message, []);
  }
});

mosaic.on("copy", () => {
  if (result && mosaic.copy(result)) mosaic.toast("已复制");
});

show("还没选文件", []);
