import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/file_handler.dart';
import 'package:mosaic/core/platform/file_launcher.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';

/// 文件模块自己的预览，作为「用…打开」里优先级最低的兜底（什么文件都能打开）
const filesPreviewHandlerId = 'files.preview';

/// 点开一项：文件夹推入文件夹页；文件记进「最近」，再交给优先级最高的文件处理器
/// （音频交给音乐模块，其他的是文件模块自己的预览，P3-5）
void openEntry(BuildContext context, WidgetRef ref, FileEntry e) {
  if (e.isDir) {
    pushFilesPage(
      context,
      folderLocation(e.path, view: currentFilesView(context)),
    );
    return;
  }
  final handlers = handlersFor(ref.read(fileHandlersProvider), e.path);
  openWith(context, ref, e.path, handlers.firstOrNull);
}

/// 用 [handler] 打开文件（null 时用文件模块的预览），记进「最近」
void openWith(
  BuildContext context,
  WidgetRef ref,
  String path,
  FileHandler? handler,
) {
  unawaited(ref.read(filesPrefsProvider.notifier).recordOpened(path));
  if (handler == null || handler.id == filesPreviewHandlerId) {
    pushFilesPage(context, fileLocation(path, view: currentFilesView(context)));
    return;
  }
  unawaited(handler.open(context, path));
}

/// 右键 / 长按 /「⋯」菜单（docs/modules/files.md 第 3 节）。
/// [onRemoveRecent] 不为 null 时（「最近」里）多一项「从最近中移除」
List<AppMenuEntry> fileMenuEntries(
  BuildContext context,
  WidgetRef ref,
  FileEntry e, {
  VoidCallback? onRemoveRecent,
}) {
  final l10n = context.l10n;
  final launcher = ref.read(fileLauncherProvider);
  final favorite = e.isDir && ref.read(filesPrefsProvider).isFavorite(e.path);
  // 第一个是「打开」用的；其他能打开它的列成「用…打开」
  final others = e.isDir
      ? const <FileHandler>[]
      : handlersFor(ref.read(fileHandlersProvider), e.path).skip(1);
  return [
    AppMenuItem(
      label: l10n.files_open,
      icon: e.isDir ? AppIcons.folderOpen : AppIcons.eye,
      onSelected: () => openEntry(context, ref, e),
    ),
    for (final h in others)
      AppMenuItem(
        label: h.label(context),
        icon: h.icon,
        onSelected: () => openWith(context, ref, e.path, h),
      ),
    if (e.isDir)
      AppMenuItem(
        label: favorite ? l10n.files_removeFavorite : l10n.files_addFavorite,
        icon: favorite ? AppIcons.starFill : AppIcons.star,
        onSelected: () =>
            unawaited(toggleFavoriteWithToast(context, ref, e.path)),
      ),
    if (launcher.supported && !e.isDir)
      AppMenuItem(
        label: l10n.files_openDefault,
        icon: AppIcons.arrowSquareOut,
        onSelected: () => unawaited(openWithSystem(context, ref, e.path)),
      ),
    if (launcher.supported)
      AppMenuItem(
        label: revealLabel(context),
        icon: AppIcons.folderOpen,
        onSelected: () => unawaited(launcher.reveal(e.path)),
      ),
    AppMenuItem(
      label: l10n.files_copyPath,
      icon: AppIcons.copy,
      onSelected: () => unawaited(copyPath(context, e.path)),
    ),
    if (onRemoveRecent != null) ...[
      const AppMenuDivider(),
      AppMenuItem(
        label: l10n.files_removeRecent,
        icon: AppIcons.x,
        onSelected: onRemoveRecent,
      ),
    ],
  ];
}

/// 在 [context] 这个控件的右下角弹出菜单（右键时传鼠标的位置 [at]）
Future<void> showFileMenu(
  BuildContext context,
  WidgetRef ref,
  FileEntry e, {
  Offset? at,
  VoidCallback? onRemoveRecent,
}) {
  var position = at;
  if (position == null) {
    final box = context.findRenderObject()! as RenderBox;
    position = box.localToGlobal(box.size.bottomRight(Offset.zero));
  }
  return showAppMenu(
    context,
    position: position,
    entries: fileMenuEntries(context, ref, e, onRemoveRecent: onRemoveRecent),
  );
}

Future<void> toggleFavoriteWithToast(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final l10n = context.l10n;
  final was = ref.read(filesPrefsProvider).isFavorite(path);
  final name = FilePaths.nameOf(path);
  AppToast.show(
    context,
    was ? l10n.files_favoriteRemoved(name) : l10n.files_favoriteAdded(name),
    icon: was ? AppIcons.star : AppIcons.starFill,
  );
  await ref.read(filesPrefsProvider.notifier).toggleFavorite(path);
}

Future<void> copyPath(BuildContext context, String path) async {
  final message = context.l10n.files_pathCopied;
  AppToast.show(context, message, icon: AppIcons.copy);
  await Clipboard.setData(ClipboardData(text: path));
}

Future<void> openWithSystem(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final failed = context.l10n.files_openFailed;
  final ok = await ref.read(fileLauncherProvider).openDefault(path);
  if (!ok && context.mounted) AppToast.show(context, failed);
}
