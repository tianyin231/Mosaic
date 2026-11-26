/// 文件大小显示成「1.2 MB」（单位是通用符号，不进文案）。1024 进位，最多保留一位小数。
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  final text = v >= 100 || v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(1);
  return '$text ${units[i]}';
}

/// 修改时间离现在多远（界面按它选文案）
enum DateDistance { today, yesterday, thisYear, older }

DateDistance dateDistance(DateTime time, DateTime now) {
  final day = DateTime(time.year, time.month, time.day);
  final today = DateTime(now.year, now.month, now.day);
  if (day == today) return DateDistance.today;
  if (day == DateTime(now.year, now.month, now.day - 1)) {
    return DateDistance.yesterday;
  }
  if (time.year == now.year) return DateDistance.thisYear;
  return DateDistance.older;
}

/// 「09:05」
String formatClock(DateTime time) =>
    '${time.hour.toString().padLeft(2, '0')}:'
    '${time.minute.toString().padLeft(2, '0')}';
