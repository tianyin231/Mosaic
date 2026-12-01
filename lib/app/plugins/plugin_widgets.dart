import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:rfw/rfw.dart';

import 'package:mosaic/app/plugins/plugin_files.dart';
import 'package:mosaic/app/plugins/plugin_icons.dart';
import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/components/adaptive_grid.dart';
import 'package:mosaic/design/components/button.dart';
import 'package:mosaic/design/components/list_tile.dart';
import 'package:mosaic/design/components/progress.dart';
import 'package:mosaic/design/components/surface.dart';
import 'package:mosaic/design/components/switch.dart';
import 'package:mosaic/design/components/text_field.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/design/tokens/controls.dart';
import 'package:mosaic/design/tokens/layout.dart';
import 'package:mosaic/design/tokens/spacing.dart';
import 'package:mosaic/design/tokens/typography.dart';

/// rfw 自带的基础排版组件（`import core;`），去掉三个（docs/plugins/ui.md）：
/// - `Image`、`Container`：能自己去网上拿图片，会绕过联网权限
/// - `Icon`：和我们的 `Icon` 重名。rfw 按 import 的先后找，不去掉的话用到的是它的
LocalWidgetLibrary pluginCoreWidgets() => LocalWidgetLibrary(
  Map.of(createCoreWidgets().widgets)
    ..remove('Image')
    ..remove('Container')
    ..remove('Icon'),
);

/// 第 1 版以后加的组件：从第几版接口开始有
const Map<String, int> pluginWidgetSince = {
  'ProgressBar': 2,
  'ProgressRing': 2,
  'Grid': 2,
  'LocalImage': 3,
};

/// 插件能用的 Mosaic 组件（`import mosaic;`）。样子全部来自设计 token，所以插件和内置模块一个风格。
/// 清单和参数在 docs/plugins/ui.md，**名字和参数定下来就不改**
///
/// [imageFile] 按图片 id 找这个插件自己的图片（[PluginImages.file]）
LocalWidgetLibrary pluginMosaicWidgets({
  File? Function(String id)? imageFile,
}) => LocalWidgetLibrary(<String, LocalWidgetBuilder>{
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
      style: base.copyWith(
        color: color,
        // 数字等宽：倒计时跳动时不会左右晃（第 2 版）
        fontFeatures: source.v<bool>(['tabular']) ?? false
            ? AppTypography.tabularFigures
            : null,
      ),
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
  // 进度条：value 是 0–1（第 2 版）
  'ProgressBar': (context, source) => AppProgressBar(
    value: _number(source, ['value']) ?? 0,
    semanticLabel: source.v<String>(['label']),
  ),
  // 环形进度：中间可以放 child（第 2 版）
  'ProgressRing': (context, source) => AppProgressRing(
    value: _number(source, ['value']) ?? 0,
    size: _number(source, ['size']) ?? ControlSizes.progressRing,
    semanticLabel: source.v<String>(['label']),
    child: source.optionalChild(['child']),
  ),
  // 自动分列的网格：每格至少 minItemWidth 宽，一行里等高（第 2 版）
  'Grid': (context, source) => AdaptiveGrid(
    minItemWidth: _number(source, ['minItemWidth']) ?? _gridItemWidth,
    gap: _spacing(source.v<String>(['gap'])),
    children: source.childList(['children']),
  ),
  // 用户选给这个插件的图片（第 3 版）：image 是 mosaic.images.pick() 给的 id
  'LocalImage': (context, source) => _LocalImage(
    file: imageFile?.call(source.v<String>(['image']) ?? ''),
    fit: source.v<String>(['fit']) == 'contain' ? BoxFit.contain : BoxFit.cover,
    width: _number(source, ['width']),
    height: _number(source, ['height']),
    label: source.v<String>(['label']),
  ),
  // 间距：size 是 xs / sm / md / lg / xl（和设计 token 一样），横竖都撑开
  'Gap': (context, source) {
    final s = _spacing(source.v<String>(['size']));
    return SizedBox(width: s, height: s);
  },
  'Divider': (context, source) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: SizedBox(
      height: 1,
      child: ColoredBox(color: context.tokens.colors.separator),
    ),
  ),
});

/// 网格每格默认至少多宽
const double _gridItemWidth = 140;

double _spacing(String? size) => switch (size) {
  'xs' => AppSpacing.xs,
  'sm' => AppSpacing.sm,
  'lg' => AppSpacing.lg,
  'xl' => AppSpacing.xl,
  _ => AppSpacing.md,
};

/// 数字参数：整数、小数都行（JS 里 1.0 就是 1）
double? _number(DataSource source, List<Object> key) =>
    source.v<double>(key) ?? source.v<int>(key)?.toDouble();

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

IconData? _icon(String? name) => pluginIcons[name];

/// 插件的图片：按显示的大小解码；没有、打不开时是一个图标
class _LocalImage extends StatelessWidget {
  const _LocalImage({
    required this.file,
    required this.fit,
    this.width,
    this.height,
    this.label,
  });

  final File? file;
  final BoxFit fit;
  final double? width;
  final double? height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final file = this.file;
    final placeholder = SizedBox(
      width: width,
      height: height ?? ControlSizes.progressRing,
      child: Center(
        child: Icon(
          AppIcons.image,
          size: AppSpacing.xxl,
          color: t.colors.textTertiary,
        ),
      ),
    );
    return AppSurface(
      radius: t.radii.md,
      color: t.colors.fill,
      clipContent: true,
      child: file == null
          ? placeholder
          : LayoutBuilder(
              builder: (context, constraints) {
                final shown = width ?? constraints.maxWidth;
                return Image.file(
                  file,
                  width: width,
                  height: height,
                  fit: fit,
                  // 铺满一个矮的框时，图片可能比框宽：宽度按框的宽度解码，够清楚又省内存
                  cacheWidth: shown.isFinite
                      ? (shown * MediaQuery.devicePixelRatioOf(context)).ceil()
                      : PluginImages.maxSide,
                  gaplessPlayback: true,
                  semanticLabel: label,
                  excludeFromSemantics: label == null,
                  errorBuilder: (_, _, _) => placeholder,
                );
              },
            ),
    );
  }
}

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
