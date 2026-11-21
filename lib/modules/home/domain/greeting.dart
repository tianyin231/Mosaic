/// 首页顶部的问候语和日期（纯逻辑）。P1-11 做国际化时把文字移进文案文件。
library;

/// 按时间打招呼：0–5 点「夜深了」、5–11 点「早上好」、11–13 点「中午好」、13–18 点「下午好」、之后「晚上好」
String greetingFor(DateTime time) {
  final h = time.hour;
  if (h < 5) return '夜深了';
  if (h < 11) return '早上好';
  if (h < 13) return '中午好';
  if (h < 18) return '下午好';
  return '晚上好';
}

/// 「11 月 20 日 · 星期四」
String dateLabel(DateTime time) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '${time.month} 月 ${time.day} 日 · 星期${weekdays[time.weekday - 1]}';
}

/// 下一次问候语可能变的时间（下一个整点）
DateTime nextHour(DateTime time) =>
    DateTime(time.year, time.month, time.day, time.hour + 1);
