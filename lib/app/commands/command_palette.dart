import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mosaic/app/commands/commands.dart';
import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/core/module/app_module.dart';
import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/core/platform/shortcuts.dart';
import 'package:mosaic/core/utils/search_match.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/key_hint.dart';
import 'package:mosaic/design/components/pressable.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/motion.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 打开命令面板（已经开着就不再开一个）。[navigatorContext] 是最外层导航栈下面的 context。
Future<void> showCommandPalette(BuildContext navigatorContext) async {
  if (_CommandPaletteRoute.isOpen) return;
  final navigator = Navigator.of(navigatorContext, rootNavigator: true);
  await navigator.push(
    _CommandPaletteRoute(
      barrierTint: navigatorContext.tokens.colors.scrim,
      label: navigatorContext.l10n.shell_closePalette,
      themes: InheritedTheme.capture(
        from: navigatorContext,
        to: navigator.context,
      ),
    ),
  );
}

class _CommandPaletteRoute extends PopupRoute<void> {
  _CommandPaletteRoute({
    required this.barrierTint,
    required this.label,
    required this.themes,
  });

  static bool isOpen = false;

  final Color barrierTint;

  /// 遮罩的读屏文字「关闭命令面板」
  final String label;
  final CapturedThemes themes;

  @override
  Color? get barrierColor => barrierTint;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => label;

  @override
  Duration get transitionDuration => AppMotion.popover;

  @override
  void install() {
    super.install();
    isOpen = true;
  }

  @override
  void dispose() {
    isOpen = false;
    super.dispose();
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(const CommandPalette());

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.popoverCurve,
    );
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) return FadeTransition(opacity: curved, child: child);
    // 从上面轻轻落下来：往下 10px + 从 0.98 放大
    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, -AppSpacing.sm * (1 - curved.value)),
          child: Transform.scale(
            scale:
                AppMotion.moduleEnterScale +
                (1 - AppMotion.moduleEnterScale) * curved.value,
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// 列表里的一行：命令或者搜索结果
class _Item {
  const _Item({
    required this.title,
    required this.icon,
    required this.run,
    this.subtitle,
    this.shortcut,
    this.actions = const [],
  });

  final String title;
  final IconData icon;

  /// 跟在标题后面的灰字（搜索结果的用户名、艺人、文件夹）
  final String? subtitle;

  /// 命令的快捷键（只在电脑上有），靠右画成小方块
  final String? shortcut;
  final void Function(BuildContext context) run;

  /// 搜索结果的附加操作（P6-8）
  final List<SearchAction> actions;
}

/// 按了选中那一行的某个附加操作的快捷键
class _SearchActionIntent extends Intent {
  const _SearchActionIntent(this.action);

  final SearchAction action;
}

/// 输入框里选中了文字时不生效：键交给输入框（Ctrl+C 是复制选中的字）
class _SearchActionAction extends Action<_SearchActionIntent> {
  _SearchActionAction(this._state);

  final _CommandPaletteState _state;

  @override
  bool isEnabled(_SearchActionIntent intent) {
    final selection = _state._query.selection;
    return !selection.isValid || selection.isCollapsed;
  }

  @override
  Object? invoke(_SearchActionIntent intent) {
    _state._runWith(intent.action.run);
    return null;
  }
}

class _Group {
  const _Group(this.name, this.items, {this.loading = false});

  final String name;
  final List<_Item> items;
  final bool loading;
}

/// 命令面板：输入框 + 分组的结果（命令，以及各模块搜到的内容）。
///
/// 上下方向键选择、回车执行、Esc 关闭；点一行也能执行。搜索结果的附加操作（P6-8）：
/// 选中那一行右边的小按钮（手机上每行都有）、它们的快捷键；电脑上底下一行写着有哪些快捷键。
///
/// 电脑上一打开就选中第一行（回车直接执行）；手机上没有方向键和回车，一开始不选中，
/// 不然第一行一直亮着、像是按住了（UI-8）。
class CommandPalette extends ConsumerStatefulWidget {
  const CommandPalette({super.key});

  /// 没输入时最多显示几条命令
  static const int idleCommandLimit = 8;

  /// 每个模块最多显示几条搜索结果
  static const int resultsPerModule = 5;

  /// 停止输入多久之后再去搜模块内容
  static const Duration searchDelay = Duration(milliseconds: 150);

  @override
  ConsumerState<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends ConsumerState<CommandPalette> {
  final _log = appLogger('palette');
  final _query = TextEditingController();
  late final _searchAction = _SearchActionAction(this);

  /// 选中第几行；-1 是没选中（手机上）
  int _selected = -1;
  bool _started = false;
  Timer? _debounce;

  /// 上一次搜的文字：只是光标动了、选中了文字时，不用重新搜
  String _lastText = '';

  /// 各模块的搜索结果：模块 id → 结果（null 表示正在搜）
  final Map<String, List<SearchResult>?> _results = {};
  int _searchGeneration = 0;

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQueryChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _selected = _firstSelection;
  }

  /// 打开、改了搜索词以后选中哪一行：电脑第一行，手机不选
  int get _firstSelection =>
      context.tokens.formFactor == FormFactor.desktop ? 0 : -1;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    if (_query.text == _lastText) return;
    _lastText = _query.text;
    setState(() => _selected = _firstSelection);
    _debounce?.cancel();
    final q = _query.text.trim();
    final searchable = [
      for (final m in ref.read(enabledModulesProvider))
        if (m.searchable) m,
    ];
    final generation = ++_searchGeneration;
    if (q.isEmpty || searchable.isEmpty) {
      setState(_results.clear);
      return;
    }
    setState(() {
      _results
        ..clear()
        ..addAll({for (final m in searchable) m.id: null});
    });
    _debounce = Timer(CommandPalette.searchDelay, () {
      for (final m in searchable) {
        unawaited(_searchModule(m, q, generation));
      }
    });
  }

  Future<void> _searchModule(AppModule m, String q, int generation) async {
    List<SearchResult> found;
    try {
      await ref.read(moduleRuntimeProvider).ensureInitialized(m.id);
      if (!mounted) return;
      found = await m.search(context, q);
    } on Object catch (e, s) {
      _log.warning('搜索 ${m.id} 出错了', e, s);
      found = const [];
    }
    // 用户已经改了搜索词：这批结果作废
    if (!mounted || generation != _searchGeneration) return;
    setState(() => _results[m.id] = found);
  }

  List<_Group> _groups(BuildContext context) {
    final q = _query.text;
    final showShortcuts = context.tokens.formFactor == FormFactor.desktop;
    final scored = <(int, int, AppCommand)>[];
    final commands = collectCommands(context, ref);
    for (var i = 0; i < commands.length; i++) {
      final c = commands[i];
      final score = matchScore(q, c.title, c.keywords);
      if (score != null) scored.add((score, i, c));
    }
    scored.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    final shown = q.trim().isEmpty
        ? scored.take(CommandPalette.idleCommandLimit)
        : scored;
    final groups = <_Group>[
      if (shown.isNotEmpty)
        _Group(context.l10n.shell_commandsGroup, [
          for (final (_, _, c) in shown)
            _Item(
              title: c.title,
              icon: c.icon,
              // 手机上用不到键盘快捷键，不显示
              shortcut: c.shortcut == null || !showShortcuts
                  ? null
                  : AppShortcuts.label(c.shortcut!),
              run: c.run,
            ),
        ]),
    ];
    final registry = ref.read(enabledModulesProvider);
    for (final m in registry) {
      if (!_results.containsKey(m.id)) continue;
      final results = _results[m.id];
      if (results == null) {
        groups.add(_Group(m.title(context), const [], loading: true));
      } else if (results.isNotEmpty) {
        groups.add(
          _Group(m.title(context), [
            for (final r in results.take(CommandPalette.resultsPerModule))
              _Item(
                title: r.title,
                icon: r.icon,
                subtitle: r.subtitle,
                run: r.open,
                actions: r.actions,
              ),
          ]),
        );
      }
    }
    return groups;
  }

  /// 关掉面板，再执行（执行时拿最外层导航栈的 context）
  void _run(_Item item) => _runWith(item.run);

  void _runWith(void Function(BuildContext context) run) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final target = navigator.context;
    navigator.pop();
    run(target);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final groups = _groups(context);
    final items = [for (final g in groups) ...g.items];
    final selected = items.isEmpty || _selected < 0
        ? -1
        : _selected.clamp(0, items.length - 1);
    final media = MediaQuery.of(context);
    final narrow = AppLayout.navStyleFor(media.size.width) == NavStyle.dock;
    final desktop = t.formFactor == FormFactor.desktop;
    final current = selected >= 0 ? items[selected] : null;
    final actionKeys = [
      for (final a in current?.actions ?? const <SearchAction>[])
        if (a.shortcut != null) a,
    ];

    void move(int delta) {
      if (items.isEmpty) return;
      // 没选中时（手机接了键盘）：往下从第一行开始，往上从最后一行
      final from = selected < 0 ? (delta > 0 ? -1 : 0) : selected;
      setState(() => _selected = (from + delta) % items.length);
    }

    final panel = GlassPanel(
      kind: GlassKind.popover,
      radius: t.radii.xl,
      child: Shortcuts(
        shortcuts: {
          for (final a in actionKeys) a.shortcut!: _SearchActionIntent(a),
        },
        child: Actions(
          actions: {_SearchActionIntent: _searchAction},
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                  move(1),
              const SingleActivator(LogicalKeyboardKey.arrowUp): () => move(-1),
              // 没选中（手机接了键盘）时执行第一行
              const SingleActivator(LogicalKeyboardKey.enter): () {
                if (items.isNotEmpty) _run(items[selected < 0 ? 0 : selected]);
              },
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(context).maybePop(),
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SearchInput(controller: _query),
                Flexible(
                  child: _Results(
                    groups: groups,
                    selected: selected,
                    query: _query.text.trim(),
                    onRun: _run,
                    onAction: (a) => _runWith(a.run),
                    onHover: (i) => setState(() => _selected = i),
                  ),
                ),
                if (desktop && actionKeys.isNotEmpty)
                  _KeyHints(actions: actionKeys),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: context.l10n.shell_commandPalette,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(
            top: narrow
                ? media.padding.top + AppSpacing.sm
                : AppLayout.paletteTop,
            left: AppSpacing.lg,
            right: AppSpacing.lg,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.paletteWidth,
              maxHeight:
                  AppLayout.paletteInputHeight + AppLayout.paletteListMaxHeight,
            ),
            child: panel,
          ),
        ),
      ),
    );
  }
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.colors.separator)),
      ),
      child: SizedBox(
        height: AppLayout.paletteInputHeight,
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.magnifyingGlass,
                size: AppIconSizes.list,
                color: t.colors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                // TextField 要有 Material 祖先（和 AppTextField 一样，用透明的）
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    controller: controller,
                    autofocus: true,
                    style: t.text.body,
                    cursorColor: t.colors.accentFill,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration.collapsed(
                      hintText: context.l10n.shell_searchHint,
                      hintStyle: t.text.body.copyWith(
                        color: t.colors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
              AppIconButton(
                icon: AppIcons.x,
                tooltip: context.l10n.common_close,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.groups,
    required this.selected,
    required this.query,
    required this.onRun,
    required this.onAction,
    required this.onHover,
  });

  final List<_Group> groups;
  final int selected;
  final String query;
  final ValueChanged<_Item> onRun;
  final ValueChanged<SearchAction> onAction;
  final ValueChanged<int> onHover;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final secondary = t.text.caption.copyWith(color: t.colors.textSecondary);
    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Text(
          context.l10n.shell_noResults(query),
          textAlign: TextAlign.center,
          style: t.text.callout.copyWith(color: t.colors.textSecondary),
        ),
      );
    }
    var index = 0;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      children: [
        for (final g in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Text(
              g.loading ? context.l10n.shell_searching(g.name) : g.name,
              style: secondary.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          for (final item in g.items)
            _Row(
              item: item,
              selected: index == selected,
              index: index++,
              onRun: onRun,
              onAction: onAction,
              onHover: onHover,
            ),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.selected,
    required this.index,
    required this.onRun,
    required this.onAction,
    required this.onHover,
  });

  final _Item item;
  final bool selected;
  final int index;
  final ValueChanged<_Item> onRun;
  final ValueChanged<SearchAction> onAction;
  final ValueChanged<int> onHover;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = t.colors;
    final height = ControlSizes.of(t.formFactor).paletteRowHeight;
    final desktop = t.formFactor == FormFactor.desktop;
    // 电脑上只在选中（鼠标指着）的那一行显示，手机上没有「指着」，每行都显示
    final showActions = item.actions.isNotEmpty && (selected || !desktop);
    return MouseRegion(
      onEnter: (_) => onHover(index),
      child: Pressable(
        onPressed: () => onRun(item),
        pressScale: null,
        selected: selected,
        semanticLabel: item.title,
        builder: (context, states) => AnimatedSurface(
          stateKey: (states.key, selected),
          radius: t.radii.md,
          // 手机上没有「选中」，按下时要有反应
          color: states.contains(WidgetState.pressed)
              ? c.fillStrong
              : selected
              ? c.fill
              : const Color(0x00000000),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: ExcludeSemantics(
                      child: Row(
                        children: [
                          Icon(
                            item.icon,
                            size: AppIconSizes.list,
                            color: c.accentInk,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _TitleAndSubtitle(
                              title: item.title,
                              subtitle: item.subtitle,
                            ),
                          ),
                          if (item.shortcut != null) ...[
                            const SizedBox(width: AppSpacing.sm),
                            KeyHint(item.shortcut!),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (showActions)
                    for (final a in item.actions)
                      AppIconButton(
                        icon: a.icon,
                        tooltip: desktop && a.shortcut != null
                            ? context.l10n.shell_actionWithShortcut(
                                a.title,
                                AppShortcuts.label(a.shortcut!),
                              )
                            : a.title,
                        onPressed: () => onAction(a),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 标题，后面紧跟着灰字（UI-8；以前灰字从行的正中间开始，像单独的一列）。
///
/// 两段是分开的 [Text]（测试、读屏都按段找）。放不下时标题优先，但灰字至少留
/// [_subtitleMinFraction] 这么宽（灰字本身更短就按它的宽）；标题短的话灰字可以用完剩下的地方。
/// 都放不下就各自省略成「…」。两段字号不一样，按文字底线对齐。
class _TitleAndSubtitle extends StatelessWidget {
  const _TitleAndSubtitle({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  static const double _subtitleMinFraction = 0.45;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.text.callout,
    );
    if (subtitle == null) return titleText;
    return _TitleThenSubtitle(
      gap: AppSpacing.sm,
      subtitleMinFraction: _subtitleMinFraction,
      children: [
        titleText,
        Text(
          subtitle!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(
            fontWeight: FontWeight.w400,
            color: t.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TitleThenSubtitle extends MultiChildRenderObjectWidget {
  const _TitleThenSubtitle({
    required this.gap,
    required this.subtitleMinFraction,
    required super.children,
  });

  final double gap;
  final double subtitleMinFraction;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTitleThenSubtitle(gap, subtitleMinFraction);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTitleThenSubtitle renderObject,
  ) {
    renderObject
      ..gap = gap
      ..subtitleMinFraction = subtitleMinFraction;
  }
}

class _TitleThenSubtitleParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderTitleThenSubtitle extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _TitleThenSubtitleParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          _TitleThenSubtitleParentData
        > {
  _RenderTitleThenSubtitle(this._gap, this._subtitleMinFraction);

  double _gap;
  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  double _subtitleMinFraction;
  set subtitleMinFraction(double v) {
    if (v == _subtitleMinFraction) return;
    _subtitleMinFraction = v;
    markNeedsLayout();
  }

  RenderBox get _title => firstChild!;
  RenderBox get _subtitle => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _TitleThenSubtitleParentData) {
      child.parentData = _TitleThenSubtitleParentData();
    }
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _title.getMaxIntrinsicWidth(height) +
      _gap +
      _subtitle.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor(width);

  double _heightFor(double width) => math.max(
    _title.getMaxIntrinsicHeight(double.infinity),
    _subtitle.getMaxIntrinsicHeight(double.infinity),
  );

  /// 标题、灰字各给多宽
  (double, double) _widths(double width) {
    final title = _title.getMaxIntrinsicWidth(double.infinity);
    final subtitle = _subtitle.getMaxIntrinsicWidth(double.infinity);
    final room = math.max(0.0, width - _gap);
    if (title + subtitle <= room) return (title, subtitle);
    final keep = math.min(subtitle, width * _subtitleMinFraction);
    final titleWidth = math.min(title, math.max(0.0, room - keep));
    return (titleWidth, math.min(subtitle, room - titleWidth));
  }

  @override
  void performLayout() {
    final (titleWidth, subtitleWidth) = _widths(constraints.maxWidth);
    _title.layout(BoxConstraints(maxWidth: titleWidth), parentUsesSize: true);
    _subtitle.layout(
      BoxConstraints(maxWidth: subtitleWidth),
      parentUsesSize: true,
    );
    // 按文字底线对齐
    final titleBase =
        _title.getDistanceToBaseline(TextBaseline.alphabetic) ??
        _title.size.height;
    final subtitleBase =
        _subtitle.getDistanceToBaseline(TextBaseline.alphabetic) ??
        _subtitle.size.height;
    final base = math.max(titleBase, subtitleBase);
    final titleTop = base - titleBase;
    final subtitleTop = base - subtitleBase;
    (_title.parentData! as _TitleThenSubtitleParentData).offset = Offset(
      0,
      titleTop,
    );
    (_subtitle.parentData! as _TitleThenSubtitleParentData).offset = Offset(
      _title.size.width + _gap,
      subtitleTop,
    );
    size = constraints.constrain(
      Size(
        _title.size.width + _gap + _subtitle.size.width,
        math.max(
          titleTop + _title.size.height,
          subtitleTop + _subtitle.size.height,
        ),
      ),
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      defaultComputeDistanceToHighestActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 电脑上，选中的搜索结果有快捷键时，底下一行写出来：「Enter 打开 · Ctrl C 复制密码 · …」
class _KeyHints extends StatelessWidget {
  const _KeyHints({required this.actions});

  final List<SearchAction> actions;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l10n = context.l10n;
    final hints = [
      l10n.shell_paletteKeyHint(
        AppShortcuts.label(const SingleActivator(LogicalKeyboardKey.enter)),
        l10n.shell_paletteOpen,
      ),
      for (final a in actions)
        l10n.shell_paletteKeyHint(AppShortcuts.label(a.shortcut!), a.title),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: t.colors.separator)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Text(
          hints.join(l10n.shell_paletteKeyHintSeparator),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.text.caption.copyWith(
            fontWeight: FontWeight.w400,
            color: t.colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
