import 'package:mosaic/core/platform/form_factor.dart';
import 'package:mosaic/design/tokens/controls.dart';

/// 导航方式，按窗口宽度决定（DESIGN.md 第 9 节）。
enum NavStyle {
  /// 宽度 < 600：底部悬浮 Dock
  dock,

  /// 600 ≤ 宽度 < 1000：图标侧栏
  rail,

  /// 宽度 ≥ 1000：完整侧栏
  sidebar,
}

/// 布局 tokens：断点、侧栏宽度、页面边距、最小点击区域（DESIGN.md 第 4、9 节）。
abstract final class AppLayout {
  /// 小于这个宽度用 Dock
  static const double dockMaxWidth = 600;

  /// 达到这个宽度用完整侧栏
  static const double sidebarMinWidth = 1000;

  static const double railWidth = 64;

  /// 桌面标题栏 + 工具栏的高度（原型：52）
  static const double titleBarHeight = 52;

  /// macOS 系统红绿灯按钮占的宽度（要留出空白）
  static const double nativeButtonsWidth = 64;

  /// 手机 Dock 离屏幕底部（安全区以上）的距离
  static const double dockBottomGap = 16;

  /// 外壳挂件（迷你播放条，P2-9）：电脑上浮在内容区底部的那一条有多高、离底部多远
  static const double shellBarHeight = 64;
  static const double shellBarBottomGap = 16;

  /// 页面底部要给电脑挂件留出的空间（条 + 离底部的距离 + 和内容之间的一点空隙）
  static const double shellBarClearance =
      shellBarHeight + shellBarBottomGap + 8;

  /// 手机：和 Dock 合在一起的挂件那一行有多高（不含中间 2 的分隔线 / 进度线）
  static const double dockAccessoryHeight = 56;

  /// Dock 占掉的底部高度（Dock 本身 + 离底部的距离 + 一点余量）。
  /// 页面内容底部要留出这么多，才不会被 Dock 挡住（外壳会自动加到 MediaQuery 的 padding 里）
  static const double dockClearance =
      ControlSizes.dockItemHeight +
      ControlSizes.dockPadding * 2 +
      dockBottomGap +
      8;
  static const double sidebarWidth = 220;
  static const double sidebarMinDragWidth = 200;
  static const double sidebarMaxDragWidth = 280;

  /// 阅读类页面的内容最大宽度
  static const double readableMaxWidth = 720;

  /// 列表 + 详情两栏（密码，P6-4b）：页面至少这么宽时分两栏，左边列表这么宽；再窄就只有列表，点进去推入详情
  static const double twoPaneMinWidth = 760;
  static const double listPaneWidth = 340;

  /// 一块内容比这窄时（手机、两栏的左栏），一行放不下「输入框 + 几个按钮」「一段话 + 两个按钮」：
  /// 搜索框单独占一行，提醒里的按钮放到文字下面（UI-1）
  static const double compactContentWidth = 520;

  /// 宽屏上居中弹窗的最大宽度
  static const double dialogMaxWidth = 480;

  /// 首页小组件网格：内容区至少多宽时排 3 列、2 列（再窄就 1 列）；小组件之间的间距（原型：16）
  static const double homeThreeColumnWidth = 840;
  static const double homeTwoColumnWidth = 520;
  static const double homeGridGap = 16;

  /// 首页一行最多几列
  static int homeColumnsFor(double width) => width >= homeThreeColumnWidth
      ? 3
      : width >= homeTwoColumnWidth
      ? 2
      : 1;

  /// 命令面板（原型）：宽 560，离窗口顶部 76；输入框那一行高 52；结果列表最高 380；
  /// 电脑工具栏里的搜索框宽 340
  static const double paletteWidth = 560;
  static const double paletteTop = 76;
  static const double paletteInputHeight = 52;
  static const double paletteListMaxHeight = 380;
  static const double toolbarSearchWidth = 340;

  /// 首页往下拉多少打开搜索
  static const double pullToSearchDistance = 72;

  /// 大弹窗（比如裁剪图片）最大的宽、高
  static const double largeDialogMaxWidth = 960;
  static const double largeDialogMaxHeight = 720;

  /// 手机上底部 Sheet 最多占屏幕高度的比例
  static const double sheetMaxHeightFactor = 0.9;

  /// 按窗口宽度选导航方式。只看宽度，不看平台。
  static NavStyle navStyleFor(double width) {
    if (width < dockMaxWidth) return NavStyle.dock;
    if (width < sidebarMinWidth) return NavStyle.rail;
    return NavStyle.sidebar;
  }

  /// 页面左右边距：手机 16，桌面 24
  static double pageInset(FormFactor formFactor) =>
      formFactor == FormFactor.mobile ? 16 : 24;

  /// 可点击区域的最小边长：手机 44，桌面 28
  static double minHitTarget(FormFactor formFactor) =>
      formFactor == FormFactor.mobile ? 44 : 28;
}

/// 图标尺寸（DESIGN.md 第 10 节）。
abstract final class AppIconSizes {
  /// 桌面列表
  static const double list = 16;

  /// 工具栏
  static const double toolbar = 20;

  /// 手机导航
  static const double mobileNav = 24;
}

/// 列表里的小封面（音乐模块的歌曲行等，docs/modules/music.md 第 3 节）。
abstract final class CoverSizes {
  /// 电脑档列表
  static const double listDesktop = 32;

  /// 手机档列表
  static const double listMobile = 44;

  /// 专辑网格里每格最窄多宽（电脑）；手机上固定两列
  static const double gridMinDesktop = 160;

  /// 艺人头像（网格里）
  static const double artistDesktop = 136;
  static const double artistMobile = 100;

  /// 专辑页、艺人页顶部的大封面
  static const double detailDesktop = 208;
  static const double detailMobile = 232;

  /// 播放条、播放控制面板里的封面
  static const double playerBar = 44;
  static const double playerSheet = 240;

  /// 首页「正在播放」小组件：横着排（宽的格子、手机）时的封面；
  /// 竖着排（窄的格子）时的大封面（UI-4）
  static const double homeWidget = 64;
  static const double homeWidgetLarge = 96;
}

/// 播放条（docs/modules/music.md 第 3 节「迷你播放条」）。
abstract final class PlayerBarSizes {
  /// 电脑播放条中间那一组（按钮 + 进度条）最宽多宽
  static const double controlsMaxWidth = 520;

  /// 音量滑块的宽度
  static const double volumeWidth = 96;

  /// 进度条两头时间的宽度（放得下「1:23:45」）
  static const double timeWidth = 44;

  /// 播放 / 暂停按钮（比别的按钮大一点）
  static const double playButton = 36;

  /// 电脑上播放队列面板的宽度
  static const double queueWidth = 320;
}

/// 正在播放页（docs/modules/music.md 第 3 节）。
abstract final class NowPlayingSizes {
  /// 封面最大多大
  static const double coverMax = 360;

  /// 暂停时封面缩到多大
  static const double pausedCoverScale = 0.92;

  /// 封面下面那一栏（歌名、进度、按钮、音量）最宽多宽
  static const double controlsMaxWidth = 420;

  /// 大的播放 / 暂停按钮
  static const double playButton = 64;

  /// 手机上往下拖：拖过页面高度的这么多，或者松手时速度超过 [dismissVelocity]（逻辑像素/秒），就收起
  static const double dismissFraction = 0.25;
  static const double dismissVelocity = 700;

  /// 内容区至少这么宽时，歌词放在右边一栏；窄了就和封面二选一（「歌词」按钮切换）
  static const double twoColumnMinWidth = 820;

  /// 歌词：当前这一行停在可见区域从上往下的这个位置
  static const double lyricsAnchor = 0.35;

  /// 歌词：不是当前行的缩小到多大、多透明
  static const double lyricInactiveScale = 0.92;
  static const double lyricInactiveOpacity = 0.4;

  /// 歌词上下边缘淡出的高度（占可见区域的比例）
  static const double lyricsFadeEdge = 0.12;
}

/// 文件模块（docs/modules/files.md 第 3 节）。
abstract final class FileBrowserSizes {
  /// 网格里每格最窄多宽（电脑）；手机上固定三列
  static const double gridMinDesktop = 112;
  static const int gridColumnsMobile = 3;

  /// 网格里图标 / 缩略图占每格宽度的多少。手机上一格只有 110 左右，0.56 只剩 60 出头，
  /// 格子显得空，放大一些（UI-6）
  static const double gridIconFraction = 0.56;
  static const double gridIconFractionMobile = 0.72;

  /// 列表里修改时间、大小两列的宽度（电脑）
  static const double dateColumn = 148;
  static const double sizeColumn = 84;
  static const double typeColumn = 112;

  /// 列表里名字那一列至少留多宽；放不下时右边几列依次省掉（类型、修改时间、大小）
  static const double nameMinWidth = 160;

  /// 网格每格下面名字占几行
  static const int gridNameLines = 2;

  /// 预览页（还不能预览的文件）上的大图标
  static const double infoIcon = 96;

  /// 文件夹页的过滤框最宽多宽（电脑）
  static const double filterWidth = 260;

  /// 文件夹页的内容区至少这么宽时，过滤框放在标题那一行（标题、过滤框、四个按钮都放得下）；
  /// 窄了挪到下面单独一行（UI-6）
  static const double inlineFilterMinWidth = 640;
}
