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
/// 放在标题下面（文件夹页的说明那一行，和标题的字对齐），后面跟着 [trailing]（几项）。
/// 放得下时靠左（UI-6）；太长时横着滚动，默认停在最右边（当前文件夹）
class Breadcrumbs extends ConsumerWidget {
  const Breadcrumbs({super.key, required this.path, this.trailing});

  final String path;

  /// 跟在最后一段后面的说明（几项）
  final String? trailing;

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
                    // 第一段左边不留，和上面标题的字对齐
                    padding: EdgeInsets.fromLTRB(
                      i == 0 ? 0 : AppSpacing.xs,
                      AppSpacing.xxs,
                      AppSpacing.xs,
                      AppSpacing.xxs,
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
              if (trailing != null)
                Text(
                  '· $trailing',
                  maxLines: 1,
                  style: t.text.callout.copyWith(color: t.colors.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 文件夹页的过滤框（按名字过滤这一层，可以用拼音）。
/// 宽的时候在标题那一行（最宽 260），窄的时候单独一行占满（UI-6）
class FolderFilterField extends ConsumerStatefulWidget {
  const FolderFilterField({super.key, required this.path});

  final String path;

  @override
  ConsumerState<FolderFilterField> createState() => _FolderFilterFieldState();
}

class _FolderFilterFieldState extends ConsumerState<FolderFilterField> {
  final _filter = TextEditingController();

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _filter,
    placeholder: context.l10n.files_filterPlaceholder,
    icon: AppIcons.funnel,
    clearable: true,
    onChanged: ref.read(folderFilterProvider(widget.path).notifier).set,
  );
}

/// 文件夹页标题右边的按钮：收藏、刷新（电脑）、列表 / 网格、排序（手机和网格）
class FolderActions extends ConsumerWidget {
  const FolderActions({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final mobile = t.formFactor == FormFactor.mobile;
    final favorite = ref.watch(
      filesPrefsProvider.select((p) => p.isFavorite(path)),
    );
    final mode = ref.watch(filesPrefsProvider.select((p) => p.viewMode));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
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
