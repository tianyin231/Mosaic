import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/home/domain/greeting.dart';
import 'package:mosaic/modules/home/ui/home_texts.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('zh'));

  test('按时间分时段', () {
    DayPeriod at(int hour) => dayPeriodOf(DateTime(2026, 11, 20, hour, 30));
    expect(at(2), DayPeriod.lateNight);
    expect(at(5), DayPeriod.morning);
    expect(at(10), DayPeriod.morning);
    expect(at(11), DayPeriod.noon);
    expect(at(13), DayPeriod.afternoon);
    expect(at(17), DayPeriod.afternoon);
    expect(at(18), DayPeriod.evening);
    expect(at(23), DayPeriod.evening);
  });

  test('问候语的文字', () {
    String at(int hour) => greetingText(l10n, DateTime(2026, 11, 20, hour));
    expect(at(2), '夜深了');
    expect(at(8), '早上好');
    expect(at(12), '中午好');
    expect(at(15), '下午好');
    expect(at(20), '晚上好');
  });

  test('日期（星期一到星期日都对）', () {
    expect(dateText(l10n, DateTime(2026, 11, 20)), '11 月 20 日 · 星期五');
    expect(dateText(l10n, DateTime(2026, 11, 22)), '11 月 22 日 · 星期日');
    expect(dateText(l10n, DateTime(2026, 11, 16)), '11 月 16 日 · 星期一');
  });

  test('下一个整点（跨天也对）', () {
    expect(nextHour(DateTime(2026, 11, 20, 9, 15)), DateTime(2026, 11, 20, 10));
    expect(nextHour(DateTime(2026, 11, 20, 23, 59)), DateTime(2026, 11, 21));
  });
}
