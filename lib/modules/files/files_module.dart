import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show MaterialPage;

import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_actions.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/pages/files_home_page.dart';
import 'package:mosaic/modules/files/ui/pages/folder_page.dart';
import 'package:mosaic/modules/files/ui/pages/preview_page.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/files_settings_section.dart';
import 'package:mosaic/modules/files/ui/widgets/recent_home_widget.dart';

/// 文件模块（docs/modules/files.md，ADR-0013）。P3-3 浏览；P3-4 预览（图片、PDF、文本和代码、Markdown）；P3-5「用…打开」；P3-6 首页小组件、命令和搜索。
///
/// 没有要初始化的东西：收藏、最近、视图和排序都在设置里（第 5 节），读文件夹在页面里按需做。
/// id `files` 是正式的，以后不改。
class FilesModule extends AppModule {
  const FilesModule();

  @override
  String get id => filesModuleId;

  @override
  String title(BuildContext context) => context.l10n.files_title;

  @override
  String? description(BuildContext context) => context.l10n.files_description;

  @override
  IconData get icon => AppIcons.folderSimple;

  @override
  IconData get selectedIcon => AppIcons.folderSimpleFill;

  /// 地址（docs/modules/files.md 第 3 节）：`/files/<视图>`（位置 / 最近），`/files` 跳到「位置」。
  /// 两个视图是同一个页面（固定 key），切换只换内容；下面是文件夹页 `open?path=` 和预览页 `view?path=`
  @override
  List<RouteBase> get routes => [
    GoRoute(
      path: '/files',
      redirect: (context, state) =>
          state.uri.path == '/files' ? FilesView.places.location : null,
      routes: [
        GoRoute(
          path: ':view',
          redirect: (context, state) =>
              _viewOf(state) == null ? FilesView.places.location : null,
          pageBuilder: (context, state) => MaterialPage(
            key: const ValueKey('files-home'),
            child: FilesHomePage(view: _viewOf(state)!),
          ),
          routes: [
            // 换了文件夹 / 文件（面包屑、Backspace、命令面板都是在同一页上换地址）时按路径重建：
            // 不然页面里的状态会留着上一个的（预览页标题、过滤框里的字，UI-6）
            GoRoute(
              path: 'open',
              builder: (context, state) {
                final path = state.uri.queryParameters['path'] ?? '';
                return FolderPage(key: ValueKey(path), path: path);
              },
            ),
            GoRoute(
              path: 'view',
              builder: (context, state) {
                final path = state.uri.queryParameters['path'] ?? '';
                return PreviewPage(key: ValueKey(path), path: path);
              },
            ),
          ],
        ),
      ],
    ),
  ];

  static FilesView? _viewOf(GoRouterState state) => FilesView.values
      .where((v) => v.path == state.pathParameters['view'])
      .firstOrNull;

  @override
  List<NavChild> navChildren(BuildContext context) => [
    for (final (v, icon) in [
      (FilesView.places, AppIcons.hardDrives),
      (FilesView.recent, AppIcons.clockCounterClockwise),
    ])
      NavChild(
        label: filesViewLabel(context, v),
        icon: icon,
        location: v.location,
      ),
  ];

  /// 首页小组件「最近文件」（P3-6）。只读设置，不用初始化模块
  @override
  List<HomeWidgetSpec> homeWidgets(BuildContext context) => [
    HomeWidgetSpec(
      id: 'recent',
      title: context.l10n.files_recentWidgetTitle,
      size: HomeWidgetSize.wide,
      needsInit: false,
      builder: (context) => const RecentFilesHomeWidget(),
    ),
  ];

  /// 命令（P3-6）：打开最近的文件、收藏 / 取消收藏现在打开着的文件夹。外壳自动加「打开文件」
  @override
  List<AppCommand> commands(BuildContext context) {
    final l10n = context.l10n;
    List<String> words(String s) => s.split(' ');
    return [
      AppCommand(
        id: 'recent',
        title: l10n.files_cmdRecent,
        icon: AppIcons.clockCounterClockwise,
        keywords: words(l10n.files_cmdRecentKeywords),
        run: (c) => c.go(FilesView.recent.location),
      ),
      AppCommand(
        id: 'favoriteFolder',
        title: l10n.files_cmdFavoriteFolder,
        icon: AppIcons.star,
        keywords: words(l10n.files_cmdFavoriteFolderKeywords),
        run: (c) => unawaited(FilesActions.toggleCurrentFolder(c)),
      ),
    ];
  }

  @override
  bool get searchable => true;

  /// 命令面板里搜收藏的文件夹和最近的文件（不搜整个磁盘，docs/modules/files.md 第 4 节）
  @override
  Future<List<SearchResult>> search(BuildContext context, String query) async {
    final l10n = context.l10n;
    final prefs = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(filesPrefsProvider);
    return [
      for (final hit in searchFiles(prefs, query))
        switch (hit) {
          FolderHit() => SearchResult(
            title: hit.name,
            subtitle: l10n.files_searchFolder,
            icon: AppIcons.folderStar,
            open: (c) => FilesActions.openFolder(c, hit.path),
          ),
          RecentHit() => SearchResult(
            title: hit.name,
            subtitle: l10n.files_searchRecent(
              FilePaths.parentOf(hit.path) ?? hit.path,
            ),
            icon: fileKindIcon(kindOfName(hit.name)),
            open: (c) => FilesActions.openFile(c, hit.path),
          ),
        },
    ];
  }

  /// 文件模块自己的预览：什么文件都能打开，优先级最低（别的模块注册了的类型先交给它们，P3-5）
  @override
  List<FileHandler> get fileHandlers => [
    FileHandler(
      id: filesPreviewHandlerId,
      label: (context) => context.l10n.files_openWithPreview,
      icon: AppIcons.eye,
      extensions: const {'*'},
      priority: -100,
      open: (context, path) async {
        await ProviderScope.containerOf(
          context,
          listen: false,
        ).read(filesPrefsProvider.notifier).recordOpened(path);
        if (context.mounted) {
          await GoRouter.of(context).push(fileLocation(path));
        }
      },
    ),
  ];

  @override
  Widget? buildSettingsSection(BuildContext context) =>
      const FilesSettingsSection();
}
