import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/design/tokens/motion.dart';

/// 由弹簧参数反推阻尼比：damping / (2√(mass × stiffness))
double dampingRatioOf(SpringDescription s) =>
    s.damping / (2 * math.sqrt(s.mass * s.stiffness));

void main() {
  test('响应时间和阻尼比按 DESIGN.md 第 8 节的公式换算', () {
    final s = AppMotion.spring(response: 0.30, dampingRatio: 0.90);
    expect(s.mass, 1);
    expect(s.stiffness, closeTo(math.pow(2 * math.pi / 0.30, 2), 1e-9));
    expect(s.damping, closeTo(4 * math.pi * 0.90 / 0.30, 1e-9));
  });

  test('三种弹簧的阻尼比和设计一致', () {
    expect(dampingRatioOf(AppMotion.snappy), closeTo(0.90, 1e-9));
    expect(dampingRatioOf(AppMotion.smooth), closeTo(1.00, 1e-9));
    expect(dampingRatioOf(AppMotion.bouncy), closeTo(0.75, 1e-9));
  });

  test('smooth 弹簧不回弹，bouncy 会稍微冲过头', () {
    double peak(SpringDescription spring) {
      final sim = SpringSimulation(spring, 0, 1, 0);
      var max = 0.0;
      for (var t = 0.0; t < 2; t += 0.005) {
        max = math.max(max, sim.x(t));
      }
      return max;
    }

    expect(peak(AppMotion.smooth), lessThanOrEqualTo(1 + 1e-6));
    expect(peak(AppMotion.bouncy), greaterThan(1.01));
  });
}
