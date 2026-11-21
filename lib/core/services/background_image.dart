import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Rect;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/services/app_paths.dart';

/// 用户自己选的背景图（ARCHITECTURE.md 第 7 节：`<应用数据目录>/shell/background.png`）。
///
/// 选好的图片先缩小到最长边不超过 [maxSide]，存一份 PNG 副本；原图不动。
class BackgroundImageStore {
  BackgroundImageStore(this._paths, {this.maxSide = 1600});

  final AppPaths _paths;

  /// 最长边（DESIGN.md 7.2：1600）
  final int maxSide;

  File get file => File.fromUri(_paths.shellDir.uri.resolve('background.png'));

  bool get exists => file.existsSync();

  /// 读出保存的图片，没有时返回 null
  Future<Uint8List?> read() async => exists ? file.readAsBytes() : null;

  /// 把用户选的图片（任意常见格式）裁剪、缩小后保存。
  ///
  /// [crop] 是要保留的区域，用相对图片的比例表示（0–1），不给时保留整张。
  /// 图片打不开时抛出 [FormatException]，原来的背景不受影响。
  Future<void> save(Uint8List bytes, {Rect? crop}) async {
    final png = await shrinkToPng(bytes, maxSide: maxSide, crop: crop);
    await _paths.shellDir.create(recursive: true);
    // 先写临时文件再改名：写到一半出错（比如磁盘满了）也不会留下坏图
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(png, flush: true);
    await temp.rename(file.path);
  }

  Future<void> delete() async {
    if (exists) await file.delete();
  }

  /// 解码图片，按比例缩小到最长边不超过 [maxSide]（不放大）。用来在裁剪框里预览。
  /// 图片打不开时抛出 [FormatException]。
  static Future<ui.Image> decode(Uint8List bytes, {required int maxSide}) =>
      _decode(bytes, (w, h) {
        final scale = maxSide / math.max(w, h);
        return scale < 1 ? scale : 1;
      });

  /// 裁剪出 [crop] 区域（相对比例，不给时整张），再按比例缩小到最长边不超过 [maxSide]（不放大），
  /// 编码成 PNG。
  ///
  /// 解码时就直接缩小（只解码需要的分辨率），几千万像素的照片也不会一下子占满内存。
  static Future<Uint8List> shrinkToPng(
    Uint8List bytes, {
    required int maxSide,
    Rect? crop,
  }) async {
    final region = (crop ?? const Rect.fromLTWH(0, 0, 1, 1)).intersect(
      const Rect.fromLTWH(0, 0, 1, 1),
    );
    if (region.isEmpty) throw const FormatException('裁剪区域是空的');
    final image = await _decode(bytes, (w, h) {
      // 裁出来的那一块最长边不超过 maxSide
      final scale = maxSide / math.max(w * region.width, h * region.height);
      return scale < 1 ? scale : 1;
    });
    ui.Image? cropped;
    try {
      final iw = image.width.toDouble();
      final ih = image.height.toDouble();
      final src = Rect.fromLTRB(
        region.left * iw,
        region.top * ih,
        region.right * iw,
        region.bottom * ih,
      );
      final w = math.max(1, src.width.round());
      final h = math.max(1, src.height.round());
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        image,
        src,
        Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      cropped = await picture.toImage(w, h);
      picture.dispose();
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException('图片编码失败');
      return data.buffer.asUint8List();
    } finally {
      cropped?.dispose();
      image.dispose();
    }
  }

  /// 解码图片，[scaleFor] 根据原图宽高决定缩放比例
  static Future<ui.Image> _decode(
    Uint8List bytes,
    double Function(int width, int height) scaleFor,
  ) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final w = descriptor.width;
      final h = descriptor.height;
      if (w <= 0 || h <= 0) throw const FormatException('图片尺寸不对');
      final scale = scaleFor(w, h);
      codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (w * scale).round()),
        targetHeight: math.max(1, (h * scale).round()),
      );
      return (await codec.getNextFrame()).image;
    } on FormatException {
      rethrow;
    } on Exception catch (e) {
      throw FormatException('图片打不开：$e');
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }
}

final backgroundImageStoreProvider = Provider<BackgroundImageStore>(
  (ref) => BackgroundImageStore(ref.watch(appPathsProvider)),
);

/// 自己的背景图现在的状态：有没有、第几版（每次换图 +1，显示的地方据此重新读取）。
final backgroundImageProvider =
    NotifierProvider<BackgroundImageController, BackgroundImageState>(
      BackgroundImageController.new,
    );

class BackgroundImageState {
  const BackgroundImageState({required this.exists, required this.version});

  final bool exists;
  final int version;

  @override
  bool operator ==(Object other) =>
      other is BackgroundImageState &&
      other.exists == exists &&
      other.version == version;

  @override
  int get hashCode => Object.hash(exists, version);
}

class BackgroundImageController extends Notifier<BackgroundImageState> {
  BackgroundImageStore get _store => ref.read(backgroundImageStoreProvider);

  @override
  BackgroundImageState build() => BackgroundImageState(
    exists: ref.watch(backgroundImageStoreProvider).exists,
    version: 0,
  );

  /// 换一张图，只保留 [crop] 区域（相对比例）。图片打不开时抛出 [FormatException]，状态不变
  Future<void> replace(Uint8List bytes, {Rect? crop}) async {
    await _store.save(bytes, crop: crop);
    state = BackgroundImageState(exists: true, version: state.version + 1);
  }

  Future<void> remove() async {
    await _store.delete();
    state = BackgroundImageState(exists: false, version: state.version + 1);
  }
}
