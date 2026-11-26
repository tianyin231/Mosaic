import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/segmented_control.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/file_info_view.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/image_preview.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/markdown_preview.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/pdf_preview.dart';
import 'package:mosaic/modules/files/ui/widgets/preview/text_preview.dart';

/// 预览页 `/files/<视图>/view?path=...`（P3-4，docs/modules/files.md 第 3 节）：按类型显示
/// 图片、PDF、Markdown、文本和代码；其他类型先试着当文本读，是二进制就显示文件信息。
///
/// 顶部：返回、文件名、（Markdown）预览 / 源码切换、用默认应用打开、在资源管理器中显示、复制路径。
class PreviewPage extends ConsumerStatefulWidget {
  const PreviewPage({super.key, required this.path});

  final String path;

  @override
  ConsumerState<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends ConsumerState<PreviewPage> {
  /// 正在看的文件（图片左右切换后会变）
  late String _path = widget.path;
  bool _source = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final inset = AppLayout.pageInset(t.formFactor);
    final kind = kindOfName(FilePaths.nameOf(widget.path));
    final Widget body = switch (kind) {
      FileKind.image => ImagePreview(
        path: widget.path,
        onChanged: (p) => setState(() => _path = p),
      ),
      FileKind.pdf => PdfPreview(path: widget.path),
      FileKind.markdown => MarkdownPreview(path: widget.path, source: _source),
      FileKind.code => TextPreview(path: widget.path, highlight: true),
      FileKind.text => TextPreview(path: widget.path, highlight: false),
      FileKind.other => TextPreview(
        path: widget.path,
        highlight: false,
        whenBinary: FileInfoView(path: widget.path),
      ),
      _ => FileInfoView(path: widget.path),
    };
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              path: _path,
              markdown: kind == FileKind.markdown,
              source: _source,
              onSource: (v) => setState(() => _source = v),
            ),
            const SizedBox(height: AppSpacing.md),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({
    required this.path,
    required this.markdown,
    required this.source,
    required this.onSource,
  });

  final String path;
  final bool markdown;
  final bool source;
  final ValueChanged<bool> onSource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final navigator = Navigator.of(context);
    final launcher = ref.watch(fileLauncherProvider);
    final mobile = t.formFactor == FormFactor.mobile;
    final switcher = markdown
        ? SegmentedControl<bool>(
            segments: [
              AppSegment(value: false, label: l10n.files_markdownRendered),
              AppSegment(value: true, label: l10n.files_markdownSource),
            ],
            selected: source,
            onChanged: onSource,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (navigator.canPop()) ...[
              AppIconButton(
                icon: AppIcons.caretLeft,
                tooltip: l10n.common_back,
                onPressed: () => navigator.maybePop(),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  FilePaths.nameOf(path),
                  style: t.text.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            if (switcher != null && !mobile) ...[
              const SizedBox(width: AppSpacing.sm),
              switcher,
            ],
            const SizedBox(width: AppSpacing.sm),
            if (launcher.supported) ...[
              AppIconButton(
                icon: AppIcons.arrowSquareOut,
                tooltip: l10n.files_openDefault,
                onPressed: () => unawaited(openWithSystem(context, ref, path)),
              ),
              AppIconButton(
                icon: AppIcons.folderOpen,
                tooltip: revealLabel(context),
                onPressed: () => unawaited(launcher.reveal(path)),
              ),
            ],
            AppIconButton(
              icon: AppIcons.copy,
              tooltip: l10n.files_copyPath,
              onPressed: () => unawaited(copyPath(context, path)),
            ),
          ],
        ),
        if (switcher != null && mobile) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(alignment: Alignment.centerLeft, child: switcher),
        ],
      ],
    );
  }
}
