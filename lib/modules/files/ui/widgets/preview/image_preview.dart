import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';

/// 图片预览（P3-4）：适应窗口显示，双指 / 滚轮缩放、拖动，双击放大或复原；
/// 左右切换同一文件夹里的其他图片（电脑 ← →、两边的按钮，手机左右滑；放大时不切换）。
/// 顺序和文件夹页一样（同样的排序、隐藏文件设置）。
class ImagePreview extends ConsumerStatefulWidget {
  const ImagePreview({super.key, required this.path, this.onChanged});

  final String path;

  /// 切换到另一张时告诉预览页（标题跟着变）
  final ValueChanged<String>? onChanged;

  @override
  ConsumerState<ImagePreview> createState() => _ImagePreviewState();
}

class _ImagePreviewState extends ConsumerState<ImagePreview> {
  PageController? _pages;
  final _focus = FocusNode(debugLabel: 'files.image');
  bool _zoomed = false;
  int _index = 0;

  /// 正在看的这张（切换后和 widget.path 不同）
  late String _current = widget.path;

  /// 上次画的时候一共几张（文件夹读完后会变，这时才需要把页码对上）
  int _count = 0;

  @override
  void dispose() {
    _pages?.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<String> _siblings() {
    final parent = FilePaths.parentOf(widget.path);
    final entries = parent == null
        ? null
        : ref.watch(visibleEntriesProvider(parent));
    final images = [
      for (final e in entries ?? const <FileEntry>[])
        if (!e.isDir && e.kind == FileKind.image) e.path,
    ];
    return images.contains(_current) ? images : [_current];
  }

  void _go(int delta, int count) {
    final target = _index + delta;
    if (target < 0 || target >= count) return;
    _pages?.animateToPage(
      target,
      duration: AppMotion.standard,
      curve: AppMotion.standardCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final images = _siblings();
    // 文件夹还没读完时只有这一张；读完以后把页码对上
    _index = images.indexOf(_current);
    final pages = _pages ??= PageController(initialPage: _index);
    final countChanged = images.length != _count;
    _count = images.length;
    if (countChanged && pages.hasClients && pages.page?.round() != _index) {
      final target = _index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (pages.hasClients) pages.jumpToPage(target);
      });
    }
    final desktop = t.formFactor == FormFactor.desktop;
    final view = PageView.builder(
      controller: _pages,
      physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
      itemCount: images.length,
      onPageChanged: (i) {
        setState(() {
          _current = images[i];
          _zoomed = false;
        });
        widget.onChanged?.call(images[i]);
      },
      itemBuilder: (context, i) => _ZoomableImage(
        key: ValueKey(images[i]),
        path: images[i],
        failed: l10n.files_imageFailed,
        onZoomChanged: (z) {
          if (z != _zoomed) setState(() => _zoomed = z);
        },
      ),
    );
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: (node, e) {
        if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _go(-1, images.length);
        } else if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
          _go(1, images.length);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.radii.lg),
        child: ColoredBox(
          color: t.colors.fill,
          child: Stack(
            children: [
              Positioned.fill(child: view),
              if (desktop && images.length > 1) ...[
                if (_index > 0)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: AppIconButton(
                        icon: AppIcons.caretLeft,
                        tooltip: l10n.files_previousImage,
                        onPressed: () => _go(-1, images.length),
                      ),
                    ),
                  ),
                if (_index < images.length - 1)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: AppIconButton(
                        icon: AppIcons.caretRight,
                        tooltip: l10n.files_nextImage,
                        onPressed: () => _go(1, images.length),
                      ),
                    ),
                  ),
              ],
              if (images.length > 1)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Text(
                      '${_index + 1} / ${images.length}',
                      style: t.text.caption.copyWith(
                        color: t.colors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一张图：缩放、拖动，双击在「适应」和 2 倍之间切换
class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({
    super.key,
    required this.path,
    required this.failed,
    required this.onZoomChanged,
  });

  final String path;
  final String failed;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage>
    with SingleTickerProviderStateMixin {
  static const double _maxScale = 8;
  static const double _doubleTapScale = 2;

  final _transform = TransformationController();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: AppMotion.standard,
  );
  Animation<Matrix4>? _tween;
  Offset _tapAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transform.addListener(() {
      widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01);
    });
    _anim.addListener(() {
      final t = _tween;
      if (t != null) _transform.value = t.value;
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    final Matrix4 end;
    if (zoomed) {
      end = Matrix4.identity();
    } else {
      // 以双击的位置为中心放大
      end = Matrix4.identity()
        ..translateByDouble(
          -_tapAt.dx * (_doubleTapScale - 1),
          -_tapAt.dy * (_doubleTapScale - 1),
          0,
          1,
        )
        ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    }
    _tween = Matrix4Tween(
      begin: _transform.value,
      end: end,
    ).animate(CurvedAnimation(parent: _anim, curve: AppMotion.standardCurve));
    _anim.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    // 按屏幕的两倍解码：放大时还算清楚，又不会把几千万像素的照片整张读进内存
    final decodeWidth = (size.longestSide * dpr * 2).round();
    return GestureDetector(
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: _maxScale,
        child: Center(
          child: Image(
            image: ResizeImage(
              FileImage(File(widget.path)),
              width: decodeWidth,
              height: decodeWidth,
              policy: ResizeImagePolicy.fit,
            ),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                EmptyState(icon: AppIcons.image, title: widget.failed),
          ),
        ),
      ),
    );
  }
}
