import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/module/file_handler.dart';
import 'package:mosaic/core/utils/pinyin.dart';
import 'package:mosaic/design/components/toast.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart'
    show filesPreviewHandlerId;

/// 从文件页面以外的地方打开文件（首页小组件、命令面板，P3-6）。
/// 这些地方拿不到 WidgetRef，从 context 找 ProviderScope。
abstract final class FilesActions {
  static ProviderContainer _c(BuildContext context) =>
      ProviderScope.containerOf(context, listen: false);

  /// 打开一个文件：交给优先级最高的文件处理器（音频给音乐），文件模块的预览挂在「最近」下面
  static void openFile(BuildContext context, String path) {
    final c = _c(context);
    unawaited(c.read(filesPrefsProvider.notifier).recordOpened(path));
    final handler = handlersFor(c.read(fileHandlersProvider), path).firstOrNull;
    if (handler == null || handler.id == filesPreviewHandlerId) {
      context.go(fileLocation(path, view: FilesView.recent));
      return;
    }
    unawaited(handler.open(context, path));
  }

  static void openFolder(BuildContext context, String path) =>
      context.go(folderLocation(path));

  /// 现在打开着的文件夹（不在文件夹页上时是 null）
  static String? currentFolder(BuildContext context) {
    final uri = GoRouter.of(context).state.uri;
    final segs = uri.pathSegments;
    if (segs.length != 3 || segs.first != filesModuleId || segs[2] != 'open') {
      return null;
    }
    final p = uri.queryParameters['path'];
    return p == null || p.isEmpty ? null : p;
  }

  /// 收藏 / 取消收藏现在打开着的文件夹（命令面板）。不在文件夹页上时提示一下
  static Future<void> toggleCurrentFolder(BuildContext context) async {
    final l10n = context.l10n;
    final path = currentFolder(context);
    if (path == null) {
      AppToast.show(context, l10n.files_notInFolder);
      return;
    }
    final prefs = _c(context).read(filesPrefsProvider.notifier);
    final was = _c(context).read(filesPrefsProvider).isFavorite(path);
    final name = FilePaths.nameOf(path);
    AppToast.show(
      context,
      was ? l10n.files_favoriteRemoved(name) : l10n.files_favoriteAdded(name),
      icon: was ? AppIcons.star : AppIcons.starFill,
    );
    await prefs.toggleFavorite(path);
  }
}

/// 命令面板里搜到的一项
sealed class FilesHit {
  const FilesHit(this.path, this.name);

  final String path;
  final String name;
}

class FolderHit extends FilesHit {
  const FolderHit(super.path, super.name);
}

class RecentHit extends FilesHit {
  const RecentHit(super.path, super.name);
}

/// 命令面板里搜文件（P3-6，docs/modules/files.md 第 4 节）：只搜收藏的文件夹和最近的文件，
/// **不搜整个磁盘**。按名字匹配（可以用拼音、首字母）；名字（或它的拼音、首字母）以搜索词开头的在前，
/// 同样时收藏的文件夹在前、最近的按时间。最多 [limit] 条
List<FilesHit> searchFiles(FilesPrefs prefs, String query, {int limit = 5}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final scored = <(int, int, FilesHit)>[];
  var order = 0;
  void consider(FilesHit hit) {
    final name = hit.name.toLowerCase();
    final py = PinyinText.of(hit.name);
    if (!py.matches(q)) return;
    final score =
        name.startsWith(q) || py.full.startsWith(q) || py.initials.startsWith(q)
        ? 0
        : name.contains(q)
        ? 1
        : 2;
    scored.add((score, order++, hit));
  }

  for (final f in prefs.favorites) {
    consider(FolderHit(f.path, f.name));
  }
  for (final r in prefs.recent) {
    consider(RecentHit(r.path, FilePaths.nameOf(r.path)));
  }
  scored.sort((a, b) {
    final s = a.$1.compareTo(b.$1);
    return s != 0 ? s : a.$2.compareTo(b.$2);
  });
  return [for (final s in scored.take(limit)) s.$3];
}
