const CITIES = {
  "上海": [31.23, 121.47],
  "北京": [39.90, 116.40],
  "广州": [23.13, 113.26],
  "成都": [30.67, 104.06],
};
const CODES = { 0: "晴", 1: "大致晴", 2: "多云", 3: "阴", 45: "雾", 51: "毛毛雨", 61: "小雨", 63: "中雨", 65: "大雨", 71: "小雪", 80: "阵雨", 95: "雷雨" };

let city = mosaic.storage.get("city") ?? "上海";

function show(temp, summary) {
  mosaic.setState({
    temp: temp,
    summary: summary,
    cities: Object.keys(CITIES).map((name) => ({ name: name, selected: name === city })),
  });
}

async function load() {
  show("…", `${city} · 正在获取`);
  const [lat, lon] = CITIES[city];
  const url = `https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&current=temperature_2m,weather_code`;
  try {
    const data = JSON.parse(await mosaic.fetch(url));
    const c = data.current;
    show(`${Math.round(c.temperature_2m)}°`, `${city} · ${CODES[c.weather_code] ?? "天气代码 " + c.weather_code}`);
  } catch (e) {
    show("--", `${city} · 获取失败：${e.message}`);
  }
}

mosaic.on("refresh", load);
mosaic.onCommand("refresh", load);
mosaic.on("city", (args) => {
  city = args.name;
  mosaic.storage.set("city", city);
  load();
});

load();
