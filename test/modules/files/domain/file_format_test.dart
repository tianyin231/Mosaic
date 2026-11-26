import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/file_format.dart';

void main() {
  test('文件大小', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(1023), '1023 B');
    expect(formatBytes(1024), '1 KB');
    expect(formatBytes(1536), '1.5 KB');
    expect(formatBytes(150 * 1024), '150 KB');
    expect(formatBytes(5 * 1024 * 1024 + 300 * 1024), '5.3 MB');
    expect(formatBytes(3 * 1024 * 1024 * 1024), '3 GB');
  });

  test('日期离现在多远', () {
    final now = DateTime(2026, 3, 1, 10);
    expect(dateDistance(DateTime(2026, 3, 1, 0, 1), now), DateDistance.today);
    expect(
      dateDistance(DateTime(2026, 2, 28, 23), now),
      DateDistance.yesterday,
    );
    expect(dateDistance(DateTime(2026, 1, 5), now), DateDistance.thisYear);
    expect(dateDistance(DateTime(2025, 12, 31), now), DateDistance.older);
    expect(formatClock(DateTime(2026, 1, 1, 9, 5)), '09:05');
  });
}
