import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/context_menu.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';

/// 面包屑：当前路径的每一段都能点，点了跳到那一层。手机上从「内部存储」开始。
/// 放得下时靠左（和下面的过滤框对齐，UI-6）；太长时横着滚动，默认停在最右边（当前文件夹）
class Breadcrumbs extends ConsumerWidget {
  const Breadcrumbs({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final base = ref.watch(filePlacesProvider).browseBase;
    final crumbs = FilePaths.crumbsOf(
      path,
      base: base != null && FilePaths.isWithin(path, base) ? base : null,
    );
    final view = currentFilesView(context);
    // reverse 让长的时候停在最右边；短的时候 reverse 会把它推到右边，
    // 所以里面至少和外面一样宽、从左边排
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Row(
            children: [
              for (var i = 0; i < crumbs.length; i++) ...[
                if (i > 0)
                  Icon(
                    AppIcons.caretRight,
                    size: AppIconSizes.list * 0.75,
                    color: t.colors.textTertiary,
                  ),
                Pressable(
                  onPressed: i == crumbs.length - 1
                      ? null
                      : () => context.go(
                          folderLocation(crumbs[i].path, view: view),
                        ),
                  pressScale: null,
                  semanticLabel: crumbs[i].path,
                  builder: (context, states) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xxs,
                    ),
                    child: Text(
                      crumbs[i].isBase
                          ? l10n.files_placeStorage
                          : crumbs[i].name,
                      maxLines: 1,
                      style: t.text.callout.copyWith(
                        color: i == crumbs.length - 1
                            ? t.colors.textPrimary
                            : states.contains(WidgetState.hovered)
                            ? t.colors.accentInk
                            : t.colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 文件夹页的工具条：过滤框、收藏、刷新、列表 / 网格、排序。
class FolderToolbar extends ConsumerStatefulWidget {
  const FolderToolbar({super.key, required this.path});

  final String path;

  @override
  ConsumerState<FolderToolbar> createState() => _FolderToolbarState();
}

class _FolderToolbarState extends ConsumerState<FolderToolbar> {
  final _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final path = widget.path;
    final favorite = ref.watch(
      filesPrefsProvider.select((p) => p.isFavorite(path)),
    );
    final mode = ref.watch(filesPrefsProvider.select((p) => p.viewMode));
    final field = AppTextField(
      controller: _filter,
      placeholder: l10n.files_filterPlaceholder,
      icon: AppIcons.funnel,
      clearable: true,
      onChanged: ref.read(folderFilterProvider(path).notifier).set,
    );
    return LayoutBuilder(
      builder: (context, box) {
        // 手机上、电脑窗口拖窄时过滤框占满按钮左边；宽的时候最宽 260、靠左。
        // 两种排法里过滤框都是第一个、外面套的也一样，换的时候输入框不会重建（不丢焦点）
        final full = mobile || box.maxWidth < AppLayout.compactContentWidth;
        return Row(
          children: [
            Flexible(
              flex: full ? 1 : 0,
              fit: FlexFit.tight,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: full
                      ? double.infinity
                      : FileBrowserSizes.filterWidth,
                ),
                child: field,
              ),
            ),
            if (!full) const Spacer(),
            const SizedBox(width: AppSpacing.sm),
            AppIconButton(
              icon: AppIcons.star,
              selectedIcon: AppIcons.starFill,
              selected: favorite,
              tooltip: favorite
                  ? l10n.files_removeFavorite
                  : l10n.files_addFavorite,
              onPressed: () =>
                  unawaited(toggleFavoriteWithToast(context, ref, path)),
            ),
            if (!mobile)
              AppIconButton(
                icon: AppIcons.arrowClockwise,
                tooltip: l10n.files_refresh,
                onPressed: () => ref.invalidate(directoryProvider(path)),
              ),
            AppIconButton(
              icon: mode == FileViewMode.list
                  ? AppIcons.squaresFour
                  : AppIcons.rows,
              tooltip: mode == FileViewMode.list
                  ? l10n.files_viewGrid
                  : l10n.files_viewList,
              onPressed: () => unawaited(
                ref
                    .read(filesPrefsProvider.notifier)
                    .setViewMode(
                      mode == FileViewMode.list
                          ? FileViewMode.grid
                          : FileViewMode.list,
                    ),
              ),
            ),
            // 电脑的列表有表头可以点；网格和手机上用菜单排序
            if (mobile || mode == FileViewMode.grid)
              Builder(
                builder: (context) => AppIconButton(
                  icon: AppIcons.sortAscending,
                  tooltip: l10n.files_sort,
                  onPressed: () => unawaited(showSortMenu(context, ref)),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 排序菜单：当前那一项显示箭头（升 / 降），再点一次反过来
Future<void> showSortMenu(BuildContext buttonContext, WidgetRef ref) {
  final box = buttonContext.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset(0, box.size.height));
  final sort = ref.read(filesPrefsProvider).sort;
  return showAppMenu(
    buttonContext,
    position: at,
    entries: [
      for (final by in FileSortBy.values)
        AppMenuItem(
          label: sortLabel(buttonContext, by),
          icon: sort.by != by
              ? null
              : sort.descending
              ? AppIcons.sortDescending
              : AppIcons.sortAscending,
          onSelected: () =>
              unawaited(ref.read(filesPrefsProvider.notifier).sortBy(by)),
        ),
    ],
  );
}
