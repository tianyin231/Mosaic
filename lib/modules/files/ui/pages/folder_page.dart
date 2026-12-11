import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/empty_state.dart';
import 'package:mosaic/design/components/page_header.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/data/directory_lister.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';
import 'package:mosaic/modules/files/ui/controllers/folder_providers.dart';
import 'package:mosaic/modules/files/ui/files_routes.dart';
import 'package:mosaic/modules/files/ui/widgets/file_actions.dart';
import 'package:mosaic/modules/files/ui/widgets/file_rows.dart';
import 'package:mosaic/modules/files/ui/widgets/files_notice.dart';
import 'package:mosaic/modules/files/ui/widgets/folder_header.dart';

/// 文件夹页 `/files/<视图>/open?path=...`（P3-3）：标题、面包屑、工具条，下面是列表或网格。
///
/// 头部不跟着滚动；列表和网格的每一行（格）高度固定，一万项也只画看得见的部分，
/// 键盘选中时也能直接算出要滚到哪里。
class FolderPage extends ConsumerWidget {
  const FolderPage({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final l10n = context.l10n;
    final inset = AppLayout.pageInset(t.formFactor);
    final listing = ref.watch(directoryProvider(path));
    final entries = ref.watch(visibleEntriesProvider(path));
    final query = ref.watch(folderFilterProvider(path)).trim();
    final mode = ref.watch(filesPrefsProvider.select((p) => p.viewMode));
    final mobile = t.formFactor == FormFactor.mobile;

    final Widget body = switch (listing) {
      AsyncData(value: DirectoryListing(:final error?)) => EmptyState(
        icon: AppIcons.warningCircle,
        title: switch (error) {
          DirectoryError.notFound => l10n.files_errorNotFound,
          DirectoryError.denied => l10n.files_errorDenied,
          DirectoryError.other => l10n.files_errorOther,
        },
      ),
      AsyncError() => EmptyState(
        icon: AppIcons.warningCircle,
        title: l10n.files_errorOther,
      ),
      AsyncData() when entries != null && entries.isEmpty => FilesNotice(
        query.isEmpty ? l10n.files_folderEmpty : l10n.files_noMatch(query),
      ),
      AsyncData() when entries != null => FileBrowser(
        key: ValueKey((path, mode)),
        path: path,
        entries: entries,
        mode: mode,
        inset: inset,
      ),
      _ => const DelayedReading(),
    };

    final count = listing.value?.error == null ? entries?.length : null;
    // SafeArea：手机布局下避开底部的 Dock
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(inset, inset, inset, AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _FolderHeader(
                  path: path,
                  count: count == null ? null : l10n.files_itemCount(count),
                ),
                if (!mobile &&
                    mode == FileViewMode.list &&
                    (entries?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const DesktopFileHeader(),
                ],
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// 文件夹页顶上（UI-6 收拢成两行）：
/// - 第一行：返回 + 文件夹名，右边（宽的时候）过滤框 + 几个按钮
/// - 第二行：路径（面包屑）+ 几项，和标题的字对齐
/// - 窄的时候（手机、电脑窗口拖窄）过滤框挪到下面单独一行、占满
class _FolderHeader extends StatefulWidget {
  const _FolderHeader({required this.path, required this.count});

  final String path;
  final String? count;

  @override
  State<_FolderHeader> createState() => _FolderHeaderState();
}

class _FolderHeaderState extends State<_FolderHeader> {
  /// 宽窄切换时过滤框换了位置，用同一个 key 搬过去：打的字和焦点都不丢
  final _filterKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final mobile = t.formFactor == FormFactor.mobile;
    final back = Navigator.of(context).canPop();
    return LayoutBuilder(
      builder: (context, box) {
        final inline =
            !mobile && box.maxWidth >= FileBrowserSizes.inlineFilterMinWidth;
        final filter = FolderFilterField(key: _filterKey, path: widget.path);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppPageHeader(
              title: FilePaths.nameOf(widget.path),
              actions: [
                if (inline)
                  SizedBox(width: FileBrowserSizes.filterWidth, child: filter),
                FolderActions(path: widget.path),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Padding(
              // 和 AppPageHeader 的说明一样：有返回按钮时和标题的字对齐
              padding: EdgeInsets.only(
                left: back
                    ? ControlSizes.of(t.formFactor).iconButton + AppSpacing.sm
                    : 0,
              ),
              child: Breadcrumbs(path: widget.path, trailing: widget.count),
            ),
            if (!inline) ...[const SizedBox(height: AppSpacing.md), filter],
          ],
        );
      },
    );
  }
}

/// 列表或网格本体，管「选中哪一项」和键盘：
/// 电脑上单击选中、双击或回车打开，方向键移动，Backspace / Alt+↑ 到上一级；手机上点一下就打开。
class FileBrowser extends ConsumerStatefulWidget {
  const FileBrowser({
    super.key,
    required this.path,
    required this.entries,
    required this.mode,
    required this.inset,
  });

  final String path;
  final List<FileEntry> entries;
  final FileViewMode mode;
  final double inset;

  @override
  ConsumerState<FileBrowser> createState() => _FileBrowserState();
}

class _FileBrowserState extends ConsumerState<FileBrowser> {
  final _scroll = ScrollController();
  final _focus = FocusNode(debugLabel: 'files.browser');

  /// 选中的那一项（按路径记，重新排序、过滤后还是它）
  String? _selected;
  DateTime? _lastTap;

  /// 网格每行几格、每行多高；列表是 1 和行高（布局时算出来，键盘滚动要用）
  int _columns = 1;
  double _rowExtent = 1;

  bool get _mobile => context.tokens.formFactor == FormFactor.mobile;

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  int get _selectedIndex =>
      widget.entries.indexWhere((e) => e.path == _selected);

  void _tap(int i) {
    final e = widget.entries[i];
    if (_mobile) {
      openEntry(context, ref, e);
      return;
    }
    final now = DateTime.now();
    final last = _lastTap;
    if (_selected == e.path &&
        last != null &&
        now.difference(last) < kDoubleTapTimeout) {
      _lastTap = null;
      openEntry(context, ref, e);
      return;
    }
    _lastTap = now;
    setState(() => _selected = e.path);
    _focus.requestFocus();
  }

  void _select(int i) {
    final n = widget.entries.length;
    if (n == 0) return;
    final index = i.clamp(0, n - 1);
    setState(() => _selected = widget.entries[index].path);
    _reveal(index);
  }

  /// 滚到能看见第 [index] 项
  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final top = (index ~/ _columns) * _rowExtent;
    final bottom = top + _rowExtent;
    if (top < pos.pixels) {
      _scroll.jumpTo(top);
    } else if (bottom > pos.pixels + pos.viewportDimension) {
      _scroll.jumpTo(
        math.min(bottom - pos.viewportDimension, pos.maxScrollExtent),
      );
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final cur = _selectedIndex;
    final grid = widget.mode == FileViewMode.grid;
    void move(int delta) => _select(cur < 0 ? 0 : cur + delta);

    if (key == LogicalKeyboardKey.arrowUp && alt ||
        key == LogicalKeyboardKey.backspace) {
      final parent = FilePaths.parentOf(widget.path);
      if (parent != null) {
        context.go(folderLocation(parent, view: currentFilesView(context)));
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft && alt) {
      unawaited(Navigator.of(context).maybePop());
      return KeyEventResult.handled;
    }
    if (alt) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowDown) {
      move(grid ? _columns : 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      move(grid ? -_columns : -1);
    } else if (grid && key == LogicalKeyboardKey.arrowRight) {
      move(1);
    } else if (grid && key == LogicalKeyboardKey.arrowLeft) {
      move(-1);
    } else if (key == LogicalKeyboardKey.home) {
      _select(0);
    } else if (key == LogicalKeyboardKey.end) {
      _select(widget.entries.length - 1);
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (cur >= 0) openEntry(context, ref, widget.entries[cur]);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final mobile = _mobile;
    return Focus(
      focusNode: _focus,
      autofocus: !mobile,
      onKeyEvent: _onKey,
      child: widget.mode == FileViewMode.grid ? _grid() : _list(mobile),
    );
  }

  EdgeInsets get _padding =>
      EdgeInsets.fromLTRB(widget.inset, 0, widget.inset, AppSpacing.xxl);

  Widget _list(bool mobile) {
    final t = context.tokens;
    final extent = mobile ? t.density.mobileListRow : t.density.desktopListRow;
    _columns = 1;
    _rowExtent = extent;
    final entries = widget.entries;
    return ListView.builder(
      controller: _scroll,
      padding: _padding,
      itemExtent: extent,
      itemCount: entries.length,
      itemBuilder: (context, i) => mobile
          ? MobileFileRow(entry: entries[i], index: i, onTap: _tap)
          : DesktopFileRow(
              entry: entries[i],
              index: i,
              selected: entries[i].path == _selected,
              onTap: _tap,
            ),
    );
  }

  Widget _grid() {
    final t = context.tokens;
    final mobile = _mobile;
    final entries = widget.entries;
    final caption = t.text.caption;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(caption.fontSize ?? 12) *
        (caption.height ?? 1.3);
    return LayoutBuilder(
      builder: (context, box) {
        final width = math.max(0.0, box.maxWidth - widget.inset * 2);
        const gap = AppSpacing.sm;
        final columns = mobile
            ? FileBrowserSizes.gridColumnsMobile
            : math.max(
                1,
                ((width + gap) / (FileBrowserSizes.gridMinDesktop + gap))
                    .floor(),
              );
        final tileWidth = (width - gap * (columns - 1)) / columns;
        final fraction = mobile
            ? FileBrowserSizes.gridIconFractionMobile
            : FileBrowserSizes.gridIconFraction;
        final iconSize = (tileWidth * fraction).floorToDouble();
        final tileHeight =
            AppSpacing.sm * 2 +
            iconSize +
            AppSpacing.xs +
            lineHeight * FileBrowserSizes.gridNameLines +
            AppSpacing.xxs;
        _columns = columns;
        _rowExtent = tileHeight + gap;
        return GridView.builder(
          controller: _scroll,
          padding: _padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: tileHeight,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
          ),
          itemCount: entries.length,
          itemBuilder: (context, i) => FileGridTile(
            entry: entries[i],
            index: i,
            selected: !mobile && entries[i].path == _selected,
            onTap: _tap,
            iconSize: iconSize,
          ),
        );
      },
    );
  }
}
