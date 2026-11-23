import 'dart:math' as math;
import 'dart:typed_data';

/// 从封面里取出来的颜色（正在播放页的背景用，docs/modules/music.md 第 3 节）。
///
/// 颜色都是 0xAARRGGBB 的整数（domain 不依赖 Flutter）。
class CoverPalette {
  const CoverPalette(this.colors);

  /// 3 个主色，最重要的在前
  final List<int> colors;

  /// 盖在背景上的黑色遮罩要多不透明，白字才够清楚（见 [scrimOpacityFor]）
  double get scrimOpacity => scrimOpacityFor(colors);
}

/// 取主色：把颜色分进 4096 个格子（每个通道 16 级），按「出现得多 + 鲜艳」打分，
/// 挑出 [count] 个彼此差得够远的。颜色不够时，用第一个颜色调深调浅补上。
///
/// [rgba] 是 RGBA 排列的像素（缩小后的封面，比如 32×32）。几乎透明的像素不算。
/// 一个像素都没有时返回空列表。
List<int> dominantColors(Uint8List rgba, {int count = 3}) {
  final n = List<int>.filled(4096, 0);
  final sr = List<int>.filled(4096, 0);
  final sg = List<int>.filled(4096, 0);
  final sb = List<int>.filled(4096, 0);
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
    final k = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
    n[k]++;
    sr[k] += r;
    sg[k] += g;
    sb[k] += b;
  }

  final buckets = <({int color, double score})>[];
  for (var k = 0; k < 4096; k++) {
    if (n[k] == 0) continue;
    final r = sr[k] ~/ n[k], g = sg[k] ~/ n[k], b = sb[k] ~/ n[k];
    final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
    final saturation = mx == 0 ? 0.0 : (mx - mn) / mx;
    // 鲜艳的颜色更适合做背景；接近纯黑纯白的分低一点（压暗后都一样，看不出颜色）
    final lightness = (mx + mn) / 510;
    final extreme = lightness < 0.08 || lightness > 0.94 ? 0.4 : 1.0;
    buckets.add((
      color: _argb(r, g, b),
      score: n[k] * (0.35 + saturation) * extreme,
    ));
  }
  if (buckets.isEmpty) return const [];
  buckets.sort((a, b) => b.score.compareTo(a.score));

  final picked = <int>[];
  for (final b in buckets) {
    if (picked.every((p) => _distance(p, b.color) > _minDistance)) {
      picked.add(b.color);
      if (picked.length == count) return picked;
    }
  }
  // 封面颜色很单一：用第一个颜色的深浅变化补齐
  final base = picked.first;
  var step = 1;
  while (picked.length < count) {
    picked.add(_shade(base, step.isOdd ? 0.6 : 1.35));
    step++;
  }
  return picked;
}

/// 两个颜色要差这么远（RGB 空间的距离）才算「不同的颜色」
const double _minDistance = 56;

int _argb(int r, int g, int b) => 0xFF000000 | r << 16 | g << 8 | b;
int _r(int c) => c >> 16 & 0xFF;
int _g(int c) => c >> 8 & 0xFF;
int _b(int c) => c & 0xFF;

double _distance(int a, int b) {
  final dr = _r(a) - _r(b), dg = _g(a) - _g(b), db = _b(a) - _b(b);
  return math.sqrt(dr * dr + dg * dg + db * db).toDouble();
}

int _shade(int c, double f) => _argb(
  (_r(c) * f).round().clamp(0, 255),
  (_g(c) * f).round().clamp(0, 255),
  (_b(c) * f).round().clamp(0, 255),
);

/// 相对亮度（WCAG 的算法），0 = 黑，1 = 白
double relativeLuminance(int c) {
  double ch(int v) {
    final s = v / 255;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * ch(_r(c)) + 0.7152 * ch(_g(c)) + 0.0722 * ch(_b(c));
}

/// 白字放在颜色 [c] 上的对比度
double contrastWithWhite(int c) => 1.05 / (relativeLuminance(c) + 0.05);

/// 背景上盖的黑色遮罩的不透明度：保证白字和背景的对比度至少 [minContrast]（WCAG AA 是 4.5）。
///
/// 背景是这几个颜色混在一起的渐变，任何位置的每个通道都不会超过这几个颜色里那个通道的最大值，
/// 所以拿「每个通道都取最大」的颜色算，最亮的地方也够。至少 [floor]，免得背景太跳。
double scrimOpacityFor(
  List<int> colors, {
  double minContrast = 4.5,
  double floor = 0.25,
}) {
  if (colors.isEmpty) return floor;
  var worst = 0xFF000000;
  for (final c in colors) {
    worst = _argb(
      math.max(_r(worst), _r(c)),
      math.max(_g(worst), _g(c)),
      math.max(_b(worst), _b(c)),
    );
  }
  bool ok(double a) => contrastWithWhite(_shade(worst, 1 - a)) >= minContrast;
  if (ok(floor)) return floor;
  var lo = floor, hi = 1.0;
  for (var i = 0; i < 20; i++) {
    final mid = (lo + hi) / 2;
    if (ok(mid)) {
      hi = mid;
    } else {
      lo = mid;
    }
  }
  return hi;
}
