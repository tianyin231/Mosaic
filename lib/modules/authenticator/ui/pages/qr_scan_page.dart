import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/qr_camera.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/theme/forced_dark_theme.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/authenticator/domain/otp_uri.dart';

/// 用相机扫验证码的二维码（P6-7b，ADR-0024）。盖住整个屏幕（现在只有手机上有）。
///
/// 扫到验证链接（或只有密钥的二维码）就关掉、返回里面的文字；扫到别的二维码只在下面提示一句，
/// 接着扫。取消返回 null。**返回的文字可能是密钥**：调用方不要记进日志
Future<String?> scanOtpQrCode(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<String>(
      transitionDuration: AppMotion.standard,
      reverseTransitionDuration: AppMotion.standard,
      pageBuilder: (context, animation, secondary) => const QrScanPage(),
      transitionsBuilder: (context, animation, secondary, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class QrScanPage extends ConsumerStatefulWidget {
  const QrScanPage({super.key});

  @override
  ConsumerState<QrScanPage> createState() => _QrScanPageState();
}

class _QrScanPageState extends ConsumerState<QrScanPage>
    with WidgetsBindingObserver {
  QrCameraSession? _session;
  StreamSubscription<String>? _codes;
  QrCameraError? _error;
  bool _opening = false;

  /// App 切到后台时关了相机（回来要再开）
  bool _pausedInBackground = false;

  /// 扫到了验证码，正在关
  bool _done = false;
  bool _torch = false;

  /// 扫到的不是验证码时的提示；对着它一直有，移开一会儿就消失
  String? _hint;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    unawaited(_closeCamera());
    super.dispose();
  }

  /// 相机要释放给别的 App：切到后台就关，回来再开（camera 包不替我们管）。
  /// 申请权限的系统弹框只让 App 变成 inactive，不算
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        if (_session != null) {
          _pausedInBackground = true;
          unawaited(_closeCamera());
          setState(() => _torch = false);
        }
      case AppLifecycleState.resumed:
        // 从系统设置里打开了权限回来：自动再开
        if (_pausedInBackground || _error == QrCameraError.permanentlyDenied) {
          _pausedInBackground = false;
          unawaited(_open());
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _open() async {
    if (_opening || _session != null || _done) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final session = await ref.read(qrCameraProvider).open();
      if (!mounted || _done || _pausedInBackground) {
        await session.close();
        return;
      }
      _session = session;
      _codes = session.codes.listen(_onCode);
    } on QrCameraException catch (e) {
      _error = e.error;
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  /// 先关相机（马上释放给别的 App），不等取消订阅
  Future<void> _closeCamera() async {
    final session = _session;
    _session = null;
    unawaited(_codes?.cancel());
    _codes = null;
    await session?.close();
  }

  void _onCode(String text) {
    if (_done || !mounted) return;
    final l10n = context.l10n;
    switch (otpQrKindOf(text)) {
      case OtpQrKind.link || OtpQrKind.secret:
        _done = true;
        unawaited(HapticFeedback.mediumImpact());
        unawaited(_closeCamera());
        Navigator.of(context).pop(text.trim());
      case OtpQrKind.migration:
        _showHint(l10n.authenticator_qrMigration);
      case OtpQrKind.other:
        _showHint(l10n.authenticator_qrNotOtp);
    }
  }

  void _showHint(String hint) {
    _hintTimer?.cancel();
    _hintTimer = Timer(AppMotion.toastDuration, () {
      if (mounted) setState(() => _hint = null);
    });
    if (_hint != hint) setState(() => _hint = hint);
  }

  Future<void> _toggleTorch() async {
    final session = _session;
    if (session == null) return;
    final on = !_torch;
    final ok = await session.setTorch(on);
    if (mounted && ok && identical(session, _session)) {
      setState(() => _torch = on);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ForcedDarkTheme(
      child: Builder(
        builder: (context) {
          final t = context.tokens;
          final session = _session;
          final error = _error;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: ColoredBox(
              color: t.colors.bgSurface,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (session != null) ...[
                    session.buildPreview(),
                    _Viewfinder(hint: _hint),
                  ] else if (error != null)
                    _ErrorView(
                      error: error,
                      onRetry: () => unawaited(_open()),
                      onOpenSettings: () =>
                          unawaited(ref.read(qrCameraProvider).openSettings()),
                    ),
                  _TopBar(
                    torch: session == null ? null : _torch,
                    onTorch: () => unawaited(_toggleTorch()),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 中间的取景框（框外变暗）和下面的提示
class _Viewfinder extends StatelessWidget {
  const _Viewfinder({required this.hint});

  final String? hint;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final side =
            math.min(size.width, size.height) *
            ControlSizes.qrViewfinderFraction;
        final hole = Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(
              painter: _ViewfinderPainter(
                hole: hole,
                radius: t.radii.lg,
                dim: t.colors.scrim,
                border: t.colors.textPrimary,
              ),
            ),
            Positioned(
              left: AppSpacing.xl,
              right: AppSpacing.xl,
              top: hole.bottom + AppSpacing.xl,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.colors.scrim,
                    borderRadius: BorderRadius.circular(t.radii.md),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      hint ?? context.l10n.authenticator_qrScanHint,
                      textAlign: TextAlign.center,
                      style: t.text.body.copyWith(color: t.colors.textPrimary),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter({
    required this.hole,
    required this.radius,
    required this.dim,
    required this.border,
  });

  final Rect hole;
  final double radius;
  final Color dim;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(hole, Radius.circular(radius));
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(frame);
    canvas.drawPath(outside, Paint()..color = dim);
    canvas.drawRRect(
      frame,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ControlSizes.qrViewfinderBorder
        ..color = border,
    );
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) =>
      old.hole != hole ||
      old.radius != radius ||
      old.dim != dim ||
      old.border != border;
}

/// 左上角关闭，右上角手电筒（[torch] 为 null 时相机没开，不显示）
class _TopBar extends StatelessWidget {
  const _TopBar({required this.torch, required this.onTorch});

  final bool? torch;
  final VoidCallback onTorch;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final torch = this.torch;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Align(
          alignment: Alignment.topCenter,
          child: Row(
            children: [
              _Round(
                child: AppIconButton(
                  icon: AppIcons.x,
                  tooltip: l10n.common_close,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
              const Spacer(),
              if (torch != null)
                _Round(
                  child: AppIconButton(
                    icon: AppIcons.flashlight,
                    selectedIcon: AppIcons.flashlightFill,
                    selected: torch,
                    tooltip: l10n.authenticator_qrTorch,
                    onPressed: onTorch,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 相机画面上的按钮垫一个暗色圆底，亮的画面上也看得清
class _Round extends StatelessWidget {
  const _Round({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.tokens.colors.scrim,
        shape: BoxShape.circle,
      ),
      child: child,
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.error,
    required this.onRetry,
    required this.onOpenSettings,
  });

  final QrCameraError error;
  final VoidCallback onRetry;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final retry = AppButton(
      label: l10n.common_retry,
      variant: AppButtonVariant.primary,
      onPressed: onRetry,
    );
    return SafeArea(
      child: switch (error) {
        QrCameraError.denied => EmptyState(
          icon: AppIcons.qrCode,
          title: l10n.authenticator_qrCameraDenied,
          message: l10n.authenticator_qrCameraDeniedMessage,
          action: retry,
        ),
        QrCameraError.permanentlyDenied => EmptyState(
          icon: AppIcons.qrCode,
          title: l10n.authenticator_qrCameraDenied,
          message: l10n.authenticator_qrCameraSettingsMessage,
          action: AppButton(
            label: l10n.authenticator_qrOpenSettings,
            variant: AppButtonVariant.primary,
            onPressed: onOpenSettings,
          ),
        ),
        QrCameraError.noCamera => EmptyState(
          icon: AppIcons.qrCode,
          title: l10n.authenticator_qrNoCamera,
          message: l10n.authenticator_qrNoCameraMessage,
        ),
        QrCameraError.failed => EmptyState(
          icon: AppIcons.qrCode,
          title: l10n.authenticator_qrCameraFailed,
          message: l10n.authenticator_qrCameraFailedMessage,
          action: retry,
        ),
      },
    );
  }
}
