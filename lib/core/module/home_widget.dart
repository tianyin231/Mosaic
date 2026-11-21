import 'package:flutter/widgets.dart';

/// 首页小组件的宽度：窄的占 1 列，宽的占 2 列（首页只有一列时都占满）。
enum HomeWidgetSize { small, wide }

/// 模块往首页放的一个小组件（ARCHITECTURE.md 第 5 节：首页不认识具体的模块，只渲染这些说明）。
///
/// 模块在 [AppModule.homeWidgets] 里返回它们。[builder] 画小组件的全部内容，
/// 一般用 `HomeWidgetCard`（design/components/home_widget_card.dart）包一层，样子统一。
@immutable
class HomeWidgetSpec {
  const HomeWidgetSpec({
    required this.id,
    required this.title,
    required this.builder,
    this.size = HomeWidgetSize.small,
    this.needsInit = true,
  });

  /// 模块里唯一，定下来不改（以后保存首页布局时要用）
  final String id;

  /// 标题：加载中、出错时也要显示，所以单独给
  final String title;

  final HomeWidgetSize size;

  /// 画小组件。[needsInit] 为 true 时，调用前模块已经初始化好
  final WidgetBuilder builder;

  /// 要不要先初始化模块（比如要读数据库）。只读设置、不依赖 init 的小组件可以给 false，首页打开更快
  final bool needsInit;
}
