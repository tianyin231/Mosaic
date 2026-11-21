import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/home/domain/greeting.dart';

void main() {
  test('按时间打招呼', () {
    String at(int hour) => greetingFor(DateTime(2026, 11, 20, hour, 30));
    expect(at(2), '夜深了');
    expect(at(5), '早上好');
    expect(at(10), '早上好');
    expect(at(11), '中午好');
    expect(at(13), '下午好');
    expect(at(17), '下午好');
    expect(at(18), '晚上好');
    expect(at(23), '晚上好');
  });

  test('日期', () {
    expect(dateLabel(DateTime(2026, 11, 20)), '11 月 20 日 · 星期五');
    expect(dateLabel(DateTime(2026, 11, 22)), '11 月 22 日 · 星期日');
  });

  test('下一个整点（跨天也对）', () {
    expect(nextHour(DateTime(2026, 11, 20, 9, 15)), DateTime(2026, 11, 20, 10));
    expect(nextHour(DateTime(2026, 11, 20, 23, 59)), DateTime(2026, 11, 21));
  });
}
