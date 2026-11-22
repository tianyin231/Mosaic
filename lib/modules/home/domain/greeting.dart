/// 首页顶部的问候语用到的时段（纯逻辑）。文字在文案文件里（home_greeting*），见 ui/home_texts.dart。
library;

/// 一天里的时段：0–5 点深夜、5–11 点早上、11–13 点中午、13–18 点下午、之后晚上
enum DayPeriod { lateNight, morning, noon, afternoon, evening }

DayPeriod dayPeriodOf(DateTime time) {
  final h = time.hour;
  if (h < 5) return DayPeriod.lateNight;
  if (h < 11) return DayPeriod.morning;
  if (h < 13) return DayPeriod.noon;
  if (h < 18) return DayPeriod.afternoon;
  return DayPeriod.evening;
}

/// 下一次问候语可能变的时间（下一个整点）
DateTime nextHour(DateTime time) =>
    DateTime(time.year, time.month, time.day, time.hour + 1);
