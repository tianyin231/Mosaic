import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/core/utils/qr_reader.dart';

/// 用相机扫二维码（P6-7b，ADR-0024）：官方 camera 包取景，每一帧的亮度交给 `qr_reader.dart`
/// （纯 Dart 的 zxing2，不联网）。
///
/// - 安卓：后置相机。权限用 permission_handler 申请（选了「不再询问」能知道，好让用户去设置里开）
/// - 其他系统：不支持（[QrCamera.supported] 是 false，界面不显示「扫码」）。电脑上二维码就在屏幕上，
///   用「粘贴截图」「从图片识别」；苹果到 Phase 7 再看（要在 Info.plist 里写相机的用途）
///
/// **认出来的文字可能是密钥**：不记日志
abstract interface class QrCamera {
  /// 这个系统能不能用相机扫码
  bool get supported;

  /// 申请权限、打开相机、开始认。失败抛 [QrCameraException]
  Future<QrCameraSession> open();

  /// 打开系统里这个 App 的设置页（用户之前选了「不再询问」时用）
  Future<bool> openSettings();
}

/// 打开着的相机。用完（或者 App 切到后台）要 [close]
abstract interface class QrCameraSession {
  /// 取景画面：铺满给它的地方，多出来的裁掉
  Widget buildPreview();

  /// 认出来的二维码文字。同一个二维码对着不动会一直认出来，界面自己去重
  Stream<String> get codes;

  /// 开关手电筒。没有闪光灯、开不了时返回 false
  Future<bool> setTorch(bool on);

  Future<void> close();
}

enum QrCameraError {
  /// 用户拒绝了，下次还可以再问
  denied,

  /// 用户选了「不再询问」，只能去系统设置里打开
  permanentlyDenied,

  /// 没有相机
  noCamera,

  /// 打不开（被别的 App 占着之类）
  failed,
}

class QrCameraException implements Exception {
  const QrCameraException(this.error);

  final QrCameraError error;

  @override
  String toString() => 'QrCameraException(${error.name})';
}

/// 平时按系统选；测试里换成假的
final qrCameraProvider = Provider<QrCamera>(
  (ref) =>
      PlatformInfo.isAndroid ? CameraQrCamera() : const UnsupportedQrCamera(),
);

class UnsupportedQrCamera implements QrCamera {
  const UnsupportedQrCamera();

  @override
  bool get supported => false;

  @override
  Future<QrCameraSession> open() =>
      Future.error(const QrCameraException(QrCameraError.noCamera));

  @override
  Future<bool> openSettings() async => false;
}

/// 安卓：camera 包（CameraX）
class CameraQrCamera implements QrCamera {
  CameraQrCamera();

  final _log = appLogger('qr_camera');

  @override
  bool get supported => true;

  @override
  Future<bool> openSettings() => openAppSettings();

  @override
  Future<QrCameraSession> open() async {
    final status = await Permission.camera.request();
    if (status.isPermanentlyDenied) {
      throw const QrCameraException(QrCameraError.permanentlyDenied);
    }
    if (!status.isGranted) {
      throw const QrCameraException(QrCameraError.denied);
    }

    final CameraDescription? camera;
    try {
      final cameras = await availableCameras();
      camera =
          cameras
              .where((c) => c.lensDirection == CameraLensDirection.back)
              .firstOrNull ??
          cameras.firstOrNull;
    } on CameraException catch (e) {
      _log.warning('列不出相机：${e.code}');
      throw const QrCameraException(QrCameraError.failed);
    }
    if (camera == null) {
      throw const QrCameraException(QrCameraError.noCamera);
    }

    // 720p 认二维码够用，一帧也不大。不录像：不要声音（也就不会去要麦克风权限）
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    final session = _CameraSession(controller, _log);
    try {
      await controller.initialize();
      await controller.startImageStream(session._onFrame);
    } on CameraException catch (e) {
      await session.close();
      _log.warning('打不开相机：${e.code}');
      throw QrCameraException(
        e.code == 'CameraAccessDenied'
            ? QrCameraError.denied
            : QrCameraError.failed,
      );
    }
    return session;
  }
}

class _CameraSession implements QrCameraSession {
  _CameraSession(this._controller, this._log);

  final CameraController _controller;
  final Logger _log;
  final _codes = StreamController<String>.broadcast();

  /// 正在认上一帧：新来的帧直接丢掉（相机一秒三十帧，认一帧要几十毫秒）
  bool _busy = false;
  bool _closed = false;

  @override
  Stream<String> get codes => _codes.stream;

  void _onFrame(CameraImage image) {
    if (_busy || _closed || image.planes.isEmpty) return;
    _busy = true;
    // YUV 的第一个平面是亮度，认二维码只要它
    final luminance = image.planes.first;
    unawaited(
      readQrFromLuminance(
            luminance.bytes,
            image.width,
            image.height,
            luminance.bytesPerRow,
          )
          .then(
            (text) {
              if (text != null && !_closed) _codes.add(text);
            },
            onError: (Object e) {
              // 只记类型：不会带出画面内容
              _log.warning('认相机画面出错：${e.runtimeType}');
            },
          )
          .whenComplete(() => _busy = false),
    );
  }

  @override
  Widget buildPreview() => _CoverPreview(_controller);

  @override
  Future<bool> setTorch(bool on) async {
    if (_closed) return false;
    try {
      await _controller.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      return true;
    } on CameraException catch (e) {
      _log.info('开不了手电筒：${e.code}');
      return false;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      if (_controller.value.isStreamingImages) {
        await _controller.stopImageStream();
      }
    } on CameraException catch (e) {
      _log.info('停止取景出错：${e.code}');
    }
    await _controller.dispose();
    await _codes.close();
  }
}

/// 取景画面铺满（像系统相机那样，多出来的裁掉）。
/// 相机给的尺寸是横着的（宽 > 高），竖屏时要对调
class _CoverPreview extends StatelessWidget {
  const _CoverPreview(this.controller);

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    return ValueListenableBuilder<CameraValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final size = value.previewSize;
        if (!value.isInitialized || size == null) {
          return const SizedBox.expand();
        }
        return SizedBox.expand(
          child: ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: portrait ? size.height : size.width,
                height: portrait ? size.width : size.height,
                child: CameraPreview(controller),
              ),
            ),
          ),
        );
      },
    );
  }
}
