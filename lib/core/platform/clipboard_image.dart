import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';

/// 读剪贴板里的图片（截图）。Flutter 自己只能读文字（ADR-0024）。
///
/// - Windows：`windows/runner/clipboard_image.cpp` 把剪贴板里的位图（`CF_DIB`）原样交过来，
///   截图（Win+Shift+S、PrtScn）、浏览器里「复制图片」都是它
/// - 其他系统：不支持（[supported] 是 false，界面不显示「粘贴截图」）。安卓上截图会存进相册，
///   用「选择图片」；苹果到 Phase 7 再看
abstract interface class ClipboardImage {
  /// 这个系统能不能读剪贴板里的图片
  bool get supported;

  /// 剪贴板里的位图（Windows 的 DIB：`BITMAPINFOHEADER` + 像素，没有文件头）。
  /// 剪贴板里没有图片返回 null；打不开剪贴板（被别的程序占着）抛 [ClipboardImageException]
  Future<Uint8List?> readDib();
}

class ClipboardImageException implements Exception {
  const ClipboardImageException();

  @override
  String toString() => 'ClipboardImageException';
}

/// 平时按系统选；测试里换成假的
final clipboardImageProvider = Provider<ClipboardImage>(
  (ref) => PlatformInfo.isWindows
      ? NativeClipboardImage()
      : const UnsupportedClipboardImage(),
);

/// Windows：通过 `mosaic/clipboard_image` 通道交给原生代码
class NativeClipboardImage implements ClipboardImage {
  NativeClipboardImage({
    this._channel = const MethodChannel('mosaic/clipboard_image'),
  });

  final MethodChannel _channel;
  final _log = appLogger('clipboard_image');

  @override
  bool get supported => true;

  @override
  Future<Uint8List?> readDib() async {
    try {
      return await _channel.invokeMethod<Uint8List>('readDib');
    } on MissingPluginException {
      // 原生代码没编进来（不该发生）：当成没有图片
      _log.warning('没有读剪贴板图片的原生代码');
      return null;
    } on PlatformException catch (e) {
      _log.warning('读剪贴板图片失败：${e.code}');
      throw const ClipboardImageException();
    }
  }
}

class UnsupportedClipboardImage implements ClipboardImage {
  const UnsupportedClipboardImage();

  @override
  bool get supported => false;

  @override
  Future<Uint8List?> readDib() async => null;
}
