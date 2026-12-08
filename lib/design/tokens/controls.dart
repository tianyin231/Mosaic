import 'package:flutter/foundation.dart';

import 'package:mosaic/core/platform/form_factor.dart';

/// 基础控件的尺寸（DESIGN.md 第 14 节），电脑和手机各一套。
///
/// 电脑的数值来自 P1-1 原型；手机上可点击的东西至少 44 高（DESIGN.md 第 9 节）。
@immutable
class ControlSizes {
  const ControlSizes._({
    required this.buttonHeight,
    required this.buttonPadding,
    required this.iconButton,
    required this.fieldHeight,
    required this.segmentedHeight,
    required this.switchWidth,
    required this.switchHeight,
    required this.menuItemHeight,
    required this.toastHeight,
    required this.sliderHeight,
    required this.sliderKnob,
    required this.swatch,
    required this.swatchGap,
    required this.colorPlaneHeight,
    required this.cropHandleHit,
    required this.paletteRowHeight,
  });

  static ControlSizes of(FormFactor formFactor) =>
      formFactor == FormFactor.mobile ? mobile : desktop;

  static const ControlSizes desktop = ControlSizes._(
    buttonHeight: 32,
    buttonPadding: 14,
    iconButton: 28,
    fieldHeight: 32,
    segmentedHeight: 30,
    switchWidth: 40,
    switchHeight: 24,
    menuItemHeight: 28,
    toastHeight: 40,
    sliderHeight: 24,
    sliderKnob: 18,
    swatch: 20,
    swatchGap: 2,
    colorPlaneHeight: 160,
    cropHandleHit: 16,
    paletteRowHeight: 38,
  );

  static const ControlSizes mobile = ControlSizes._(
    buttonHeight: 44,
    buttonPadding: 18,
    iconButton: 44,
    fieldHeight: 44,
    segmentedHeight: 36,
    switchWidth: 50,
    switchHeight: 30,
    menuItemHeight: 44,
    toastHeight: 48,
    sliderHeight: 44,
    sliderKnob: 26,
    swatch: 26,
    swatchGap: 8,
    colorPlaneHeight: 200,
    cropHandleHit: 28,
    paletteRowHeight: 44,
  );

  /// 按钮高度
  final double buttonHeight;

  /// 按钮左右内边距
  final double buttonPadding;

  /// 图标按钮的边长
  final double iconButton;

  /// 输入框高度
  final double fieldHeight;

  /// 分段控件的总高度（含 2px 内边距）
  final double segmentedHeight;

  /// 开关的宽和高；圆形滑块的直径 = 高 − 4
  final double switchWidth;
  final double switchHeight;

  /// 菜单项高度
  final double menuItemHeight;

  /// 轻提示的高度
  final double toastHeight;

  /// 滑块的整体高度（也是能点到的范围）、圆形滑块的直径
  final double sliderHeight;
  final double sliderKnob;

  /// 滑块轨道的粗细
  static const double sliderTrack = 4;

  /// 电脑上设置行右边的滑块宽度（原型：200）
  static const double sliderWidth = 200;

  /// 滑块右边显示数值的宽度（原型：34，放得下「160%」）
  static const double sliderValueWidth = 34;

  /// 颜色色块的直径（原型：电脑 20，手机 26）
  final double swatch;

  /// 色块「能点到的范围」之间的间距。电脑上能点到的范围是 28（色块 20），
  /// 所以 2 + 8 = 看起来间隔 10（原型）；手机上范围 44，间隔 8（原型）
  final double swatchGap;

  /// 取色器里「饱和度 / 亮度」方块的高度
  final double colorPlaneHeight;

  /// 命令面板里一行的高度（原型：电脑 38）
  final double paletteRowHeight;

  /// 裁剪框的角：离角多近算按住了角（手指比鼠标粗，手机上大一些）
  final double cropHandleHit;

  /// 裁剪框：边框粗细、四个角的 L 形把手的长度和粗细
  static const double cropBorder = 1.5;
  static const double cropHandleLength = 18;
  static const double cropHandleThickness = 3;

  /// 裁剪框最小占图片短边的比例
  static const double cropMinFraction = 0.15;

  /// 扫码的取景框（P6-7b）：边长占屏幕短边的比例、边框粗细
  static const double qrViewfinderFraction = 0.68;
  static const double qrViewfinderBorder = 3;

  /// 取色器色相条的粗细（比普通滑块轨道粗，才看得清颜色）
  static const double hueTrack = 12;

  /// 电脑上设置行的最小高度（原型：52）。手机上用密度里的手机列表行高
  static const double settingsRowMinHeight = 52;

  /// 设置行里名字至少留这么宽（名字本身更短就按名字的宽）；再放不下右边的控件，
  /// 控件就挪到名字下面（窗口拖得很窄时）
  static const double settingsLabelMinWidth = 112;

  /// 带图标底块的设置行（模块列表）的最小高度（原型：56）
  static const double settingsIconRowMinHeight = 56;

  /// 首页小组件空着时左边的图标底块边长（UI-4）
  static const double homeEmptyIcon = 44;

  /// 首页小组件的内容区比这窄时改成竖着排：空状态的按钮挪到下一行，
  /// 「正在播放」封面放大、按钮挪到下面（UI-4）
  static const double homeWidgetRowWidth = 420;

  /// 列表行左边的图标底块边长（原型：32，圆角 sm，底色 accentSoft）
  static const double iconBadge = 32;

  /// 进度条的粗细、环形进度的默认直径和粗细
  static const double progressBarHeight = 6;
  static const double progressRing = 160;
  static const double progressRingStroke = 8;

  /// 倒计时的小环（验证码，P6-4a）：列表里的、详情里的直径和粗细
  static const double countdownRingSmall = 16;
  static const double countdownRingSmallStroke = 2.5;
  static const double countdownRingLarge = 28;
  static const double countdownRingLargeStroke = 3;

  /// 分段控件、开关里滑块和外框之间的间隙
  static const double inset = 2;

  /// 分段控件每一段的最小宽度
  static const double segmentMinWidth = 56;

  /// 筛选标签（密码列表上方的分组）最宽多少，名字再长就截断。高度同分段控件
  static const double filterChipMaxWidth = 200;

  /// 菜单的最小、最大宽度
  static const double menuMinWidth = 180;
  static const double menuMaxWidth = 280;

  /// Sheet 顶部拖动条的尺寸（原型：38 × 5）
  static const double sheetHandleWidth = 38;
  static const double sheetHandleHeight = 5;

  /// 键盘焦点框：线宽和离控件的距离
  static const double focusRingWidth = 2;
  static const double focusRingGap = 2;

  /// 禁用状态的不透明度
  static const double disabledOpacity = 0.4;

  /// Dock 里每个按钮的尺寸、Dock 的内边距（原型：62 × 52，内边距 6）
  static const double dockItemWidth = 62;
  static const double dockItemHeight = 52;
  static const double dockPadding = 6;

  /// Dock 最多放几个入口，再多就收进「更多」
  static const int dockMaxItems = 5;

  /// 图标侧栏里每个按钮的边长
  static const double railItem = 44;

  /// 侧栏右边拖动改宽度的区域宽度
  static const double resizeHandleWidth = 8;

  /// 「mac 圆点」窗口按钮：直径、间距、悬停时显示的符号大小（原型：12、8）
  static const double windowDot = 12;
  static const double windowDotGap = 8;
  static const double windowDotGlyph = 8;

  /// 「Windows 原生」窗口按钮：宽度（高度和标题栏一样）、符号大小
  static const double captionButtonWidth = 46;
  static const double captionGlyph = 12;
}
