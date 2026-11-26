import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';

/// rfw 自带的基础排版组件，去掉能自己去网上拿图片的（Image、Container 的背景图）：
/// 插件联网只能走 `mosaic.fetch`，要 network 权限
LocalWidgetLibrary safeCoreWidgets() => LocalWidgetLibrary(
  Map.of(createCoreWidgets().widgets)
    ..remove('Image')
    ..remove('Container'),
);

/// 插件能用的 Mosaic 组件（`import mosaic;`）。样子全部来自设计 token，所以插件和内置模块一个风格。
///
/// 组件：PageFrame、Card、Label、Button、IconButton、ListTile、Switch、TextField、Icon、Gap、Divider
LocalWidgetLibrary mosaicWidgets() => LocalWidgetLibrary(
  <String, LocalWidgetBuilder>{
    // 插件的页面：标题 + 能滚动的内容，左右边距、避开 Dock 都处理好了
    'PageFrame': (context, source) {
      final t = context.tokens;
      final inset = AppLayout.pageInset(t.formFactor);
      return SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(source.v<String>(['title']) ?? '', style: t.text.largeTitle),
              const SizedBox(height: AppSpacing.lg),
              source.child(['child']),
            ],
          ),
        ),
      );
    },
    'Card': (context, source) {
      final t = context.tokens;
      return AppSurface(
        radius: t.radii.lg,
        color: t.colors.card,
        strokeColor: t.colors.cardStroke,
        shadows: t.shadows.card,
        padding: EdgeInsets.all(t.density.cardPadding),
        child: source.child(['child']),
      );
    },
    // 文字：style 是 largeTitle / title / headline / body / callout / caption；
    // tone 是 primary / secondary / tertiary / accent。text 可以是文字、数字
    'Label': (context, source) {
      final t = context.tokens;
      final base = switch (source.v<String>(['style'])) {
        'largeTitle' => t.text.largeTitle,
        'title' => t.text.title,
        'headline' => t.text.headline,
        'callout' => t.text.callout,
        'caption' => t.text.caption,
        _ => t.text.body,
      };
      final color = switch (source.v<String>(['tone'])) {
        'secondary' => t.colors.textSecondary,
        'tertiary' => t.colors.textTertiary,
        'accent' => t.colors.accentInk,
        _ => t.colors.textPrimary,
      };
      final maxLines = source.v<int>(['maxLines']);
      return Text(
        _text(source, ['text']),
        style: base.copyWith(color: color),
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        textAlign: switch (source.v<String>(['align'])) {
          'center' => TextAlign.center,
          'end' => TextAlign.end,
          _ => null,
        },
      );
    },
    'Button': (context, source) => AppButton(
      label: _text(source, ['label']),
      icon: _icon(source.v<String>(['icon'])),
      variant: source.v<bool>(['primary']) ?? false
          ? AppButtonVariant.primary
          : AppButtonVariant.secondary,
      onPressed: source.voidHandler(['onPressed']),
    ),
    'IconButton': (context, source) => AppIconButton(
      icon: _icon(source.v<String>(['icon'])) ?? AppIcons.question,
      tooltip: source.v<String>(['tooltip']) ?? '',
      onPressed: source.voidHandler(['onPressed']),
    ),
    'ListTile': (context, source) => AppListTile(
      title: _text(source, ['title']),
      subtitle: source.v<String>(['subtitle']),
      icon: _icon(source.v<String>(['icon'])),
      selected: source.v<bool>(['selected']) ?? false,
      onTap: source.voidHandler(['onTap']),
    ),
    // onChanged 的参数里多一个 value（开关的新状态）
    'Switch': (context, source) => AppSwitch(
      value: source.v<bool>(['value']) ?? false,
      onChanged: source.handler<ValueChanged<bool>>(
        ['onChanged'],
        (trigger) =>
            (v) => trigger(<String, Object?>{'value': v}),
      ),
    ),
    // onChanged / onSubmitted 的参数里多一个 value（输入的文字）
    'TextField': (context, source) => _PluginTextField(
      initial: source.v<String>(['value']) ?? '',
      placeholder: source.v<String>(['placeholder']),
      onChanged: source.handler<ValueChanged<String>>(
        ['onChanged'],
        (trigger) =>
            (v) => trigger(<String, Object?>{'value': v}),
      ),
      onSubmitted: source.handler<ValueChanged<String>>(
        ['onSubmitted'],
        (trigger) =>
            (v) => trigger(<String, Object?>{'value': v}),
      ),
    ),
    'Icon': (context, source) {
      final t = context.tokens;
      return Icon(
        _icon(source.v<String>(['name'])) ?? AppIcons.question,
        size:
            source.v<double>(['size']) ??
            (t.formFactor == FormFactor.mobile
                ? AppIconSizes.mobileNav
                : AppIconSizes.toolbar),
        color: switch (source.v<String>(['tone'])) {
          'accent' => t.colors.accent,
          'secondary' => t.colors.textSecondary,
          _ => t.colors.textPrimary,
        },
      );
    },
    // 间距：size 是 xs / sm / md / lg / xl（和设计 token 一样），横竖都撑开
    'Gap': (context, source) {
      final s = switch (source.v<String>(['size'])) {
        'xs' => AppSpacing.xs,
        'sm' => AppSpacing.sm,
        'lg' => AppSpacing.lg,
        'xl' => AppSpacing.xl,
        _ => AppSpacing.md,
      };
      return SizedBox(width: s, height: s);
    },
    'Divider': (context, source) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: SizedBox(
        height: 1,
        child: ColoredBox(color: context.tokens.colors.separator),
      ),
    ),
  },
);

/// 文字参数可以是文字、数字、布尔值，或者它们的列表（拼起来）。
/// rfw 的 `v<T>` 只认 String / int / double / bool 四种，挨个试
String _text(DataSource source, List<Object> key) {
  final one = _scalar(source, key);
  if (one != null) return one;
  final n = source.length(key);
  return [
    for (var i = 0; i < n; i++) _scalar(source, [...key, i]) ?? '',
  ].join();
}

String? _scalar(DataSource source, List<Object> key) {
  final v =
      source.v<String>(key) ??
      source.v<int>(key) ??
      source.v<double>(key) ??
      source.v<bool>(key);
  return v?.toString();
}

IconData? _icon(String? name) => name == null ? null : _icons[name];

/// 插件能用的图标（AppIcons 里的名字）
const Map<String, IconData> _icons = {
  'plus': AppIcons.plus,
  'minus': AppIcons.minus,
  'check': AppIcons.check,
  'x': AppIcons.x,
  'star': AppIcons.star,
  'heart': AppIcons.heart,
  'house': AppIcons.house,
  'sun': AppIcons.sun,
  'moon': AppIcons.moon,
  'bell': AppIcons.bell,
  'gear': AppIcons.gearSix,
  'trash': AppIcons.trash,
  'copy': AppIcons.copy,
  'pencil': AppIcons.pencilSimple,
  'quotes': AppIcons.quotes,
  'musicNotes': AppIcons.musicNotes,
  'folder': AppIcons.folderSimple,
  'file': AppIcons.file,
  'image': AppIcons.image,
  'play': AppIcons.play,
  'pause': AppIcons.pause,
  'arrowClockwise': AppIcons.arrowClockwise,
  'magnifyingGlass': AppIcons.magnifyingGlass,
  'info': AppIcons.info,
  'warning': AppIcons.warning,
  'clock': AppIcons.clockCounterClockwise,
  'squaresFour': AppIcons.squaresFour,
  'list': AppIcons.list,
  'user': AppIcons.user,
  'lock': AppIcons.lockSimple,
};

/// 插件的输入框：自己管 controller（rfw 每次重建只给初始文字）
class _PluginTextField extends StatefulWidget {
  const _PluginTextField({
    required this.initial,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
  });

  final String initial;
  final String? placeholder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_PluginTextField> createState() => _PluginTextFieldState();
}

class _PluginTextFieldState extends State<_PluginTextField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial,
  );

  @override
  void didUpdateWidget(_PluginTextField old) {
    super.didUpdateWidget(old);
    // 插件把内容清空了（比如提交以后）就跟着清
    if (widget.initial != old.initial && widget.initial != _c.text) {
      _c.text = widget.initial;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _c,
    placeholder: widget.placeholder,
    onChanged: widget.onChanged,
    onSubmitted: widget.onSubmitted,
  );
}
