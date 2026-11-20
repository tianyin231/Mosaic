import 'package:flutter/foundation.dart';

/// 间距 tokens：4 点网格（DESIGN.md 第 4 节）。
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// 界面密度（用户可调，默认「舒适」）。
enum UiDensity { comfortable, compact }

/// 随界面密度变化的尺寸（DESIGN.md 第 4 节的表格）。
@immutable
class DensityMetrics {
  const DensityMetrics({
    required this.sidebarRow,
    required this.desktopListRow,
    required this.mobileListRow,
    required this.cardPadding,
  });

  factory DensityMetrics.of(UiDensity density) => switch (density) {
    UiDensity.comfortable => const DensityMetrics(
      sidebarRow: 34,
      desktopListRow: 42,
      mobileListRow: 60,
      cardPadding: 18,
    ),
    UiDensity.compact => const DensityMetrics(
      sidebarRow: 30,
      desktopListRow: 34,
      mobileListRow: 52,
      cardPadding: 14,
    ),
  };

  /// 桌面侧栏的行高
  final double sidebarRow;

  /// 桌面列表的行高
  final double desktopListRow;

  /// 手机列表的行高
  final double mobileListRow;

  /// 卡片内边距
  final double cardPadding;

  @override
  bool operator ==(Object other) =>
      other is DensityMetrics &&
      other.sidebarRow == sidebarRow &&
      other.desktopListRow == desktopListRow &&
      other.mobileListRow == mobileListRow &&
      other.cardPadding == cardPadding;

  @override
  int get hashCode =>
      Object.hash(sidebarRow, desktopListRow, mobileListRow, cardPadding);
}
