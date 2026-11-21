import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/services/background_image.dart';
import 'package:mosaic/design/theme/appearance.dart';
import 'package:mosaic/design/tokens/backgrounds.dart';

/// 现在有没有背景图：选了预设，或者选了「自己的图片」并且图片还在。
bool hasBackground(AppearanceSettings a, BackgroundImageState image) =>
    switch (a.background) {
      AppBackground.none => false,
      AppBackground.aurora || AppBackground.dusk => true,
      AppBackground.custom => image.exists,
    };

/// 窗口最底下的背景图（DESIGN.md 7.1 第 2 层），铺满、居中裁剪，可以模糊。
///
/// **模糊结果会缓存**（DESIGN.md 7.4）：换图、改模糊值、窗口大小变了才重新算一次，平时直接画缓存。
/// 连续变化时（拖滑块、拖窗口边缘）先用 1/4 分辨率的预览，停下 [settleDelay] 之后再算完整的。
class BackgroundLayer extends ConsumerStatefulWidget {
  const BackgroundLayer({super.key});

  /// 停下多久之后算完整分辨率的结果
  static const Duration settleDelay = Duration(milliseconds: 150);

  /// 预览时的分辨率比例
  static const double previewScale = 0.25;

  @override
  ConsumerState<BackgroundLayer> createState() => _BackgroundLayerState();
}

class _BackgroundLayerState extends ConsumerState<BackgroundLayer> {
  final _log = appLogger('background');

  // 原图（预设画出来的，或者用户的图片）
  ui.Image? _source;
  Object? _sourceKey;
  Object? _loadingKey;

  // 缩放、模糊之后的结果
  ui.Image? _blurred;
  _BlurKey? _blurredKey;
  bool _blurredIsPreview = false;
  _BlurKey? _settledKey;
  Timer? _settle;

  @override
  void dispose() {
    _settle?.cancel();
    _source?.dispose();
    _blurred?.dispose();
    super.dispose();
  }

  void _setSource(ui.Image? image, Object key) {
    _source?.dispose();
    _source = image;
    _sourceKey = key;
  }

  /// 准备原图：预设直接画；用户的图片异步读，读好后重建
  void _ensureSource(AppBackground background, bool dark, int version) {
    final key = background == AppBackground.custom
        ? ('custom', version)
        : (background, dark);
    if (key == _sourceKey || key == _loadingKey) return;
    if (background == AppBackground.custom) {
      _loadingKey = key;
      unawaited(_loadCustom(key));
      return;
    }
    if (background == AppBackground.none) {
      _setSource(null, key);
      return;
    }
    const size = AppBackgrounds.presetSize;
    final recorder = ui.PictureRecorder();
    AppBackgrounds.paintPreset(Canvas(recorder), size, background, dark: dark);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.round(), size.height.round());
    picture.dispose();
    _setSource(image, key);
  }

  Future<void> _loadCustom(Object key) async {
    ui.Image? image;
    try {
      final bytes = await ref.read(backgroundImageStoreProvider).read();
      if (bytes != null) {
        final codec = await ui.instantiateImageCodec(bytes);
        image = (await codec.getNextFrame()).image;
        codec.dispose();
      }
    } on Exception catch (e, s) {
      _log.warning('背景图读不出来', e, s);
    }
    if (!mounted || _loadingKey != key) {
      image?.dispose();
      return;
    }
    setState(() {
      _loadingKey = null;
      _setSource(image, key);
    });
  }

  /// 拿到当前尺寸和模糊值对应的结果；需要时重新算
  ui.Image? _blurredFor(Size size, double sigma, double pixelRatio) {
    final source = _source;
    if (source == null || size.isEmpty) return null;
    final key = _BlurKey(_sourceKey, size, sigma);
    final settled = _settledKey == key;
    final upToDate = _blurredKey == key && (!_blurredIsPreview || !settled);
    if (upToDate) return _blurred;

    // 第一次、或者已经停下来了：算完整的；连续变化中：先算预览，停下后再算完整的
    final preview = _blurred != null && !settled;
    final scale = preview
        ? BackgroundLayer.previewScale
        // 不模糊时按屏幕像素算，免得高分屏上发虚；要模糊的话逻辑像素就够了
        : (sigma < 1 ? math.min(pixelRatio, 2.0) : 1.0);
    final image = renderBackground(source, size, sigma: sigma, scale: scale);
    _blurred?.dispose();
    _blurred = image;
    _blurredKey = key;
    _blurredIsPreview = preview;
    if (preview) {
      _settle?.cancel();
      _settle = Timer(BackgroundLayer.settleDelay, () {
        if (mounted) setState(() => _settledKey = key);
      });
    } else {
      _settledKey = key;
    }
    return image;
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(appearanceProvider);
    final imageState = ref.watch(backgroundImageProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    _ensureSource(a.background, dark, imageState.version);

    return LayoutBuilder(
      builder: (context, constraints) {
        final image = _blurredFor(
          constraints.biggest,
          a.backgroundBlur.clamp(
            AppBackgrounds.minBlur,
            AppBackgrounds.maxBlur,
          ),
          pixelRatio,
        );
        if (image == null) return const SizedBox.expand();
        return RawImage(
          image: image,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.medium,
        );
      },
    );
  }
}

@immutable
class _BlurKey {
  const _BlurKey(this.source, this.size, this.sigma);
  final Object? source;
  final Size size;
  final double sigma;

  @override
  bool operator ==(Object other) =>
      other is _BlurKey &&
      other.source == source &&
      other.size == size &&
      other.sigma == sigma;

  @override
  int get hashCode => Object.hash(source, size, sigma);
}

/// 把 [source] 居中裁剪铺满 [size]，再按 [sigma] 模糊（边缘用最外圈的颜色延伸，不会出现黑边）。
///
/// [scale] 是结果的分辨率比例：1 = 每个逻辑像素一个像素，0.25 = 预览用的低分辨率。
/// 用 `toImageSync`，在 GPU 上算，不阻塞界面线程。
ui.Image renderBackground(
  ui.Image source,
  Size size, {
  required double sigma,
  double scale = 1,
}) {
  final w = math.max(1, (size.width * scale).round());
  final h = math.max(1, (size.height * scale).round());
  final dst = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  final srcSize = Size(source.width.toDouble(), source.height.toDouble());
  final fitted = applyBoxFit(BoxFit.cover, srcSize, dst.size);
  final src = Alignment.center.inscribe(fitted.source, Offset.zero & srcSize);

  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (sigma > 0) {
    paint.imageFilter = ui.ImageFilter.blur(
      sigmaX: sigma * scale,
      sigmaY: sigma * scale,
      tileMode: TileMode.clamp,
    );
  }
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImageRect(source, src, dst, paint);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(w, h);
  picture.dispose();
  return image;
}
