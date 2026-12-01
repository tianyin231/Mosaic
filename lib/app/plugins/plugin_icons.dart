import 'package:flutter/widgets.dart';

import 'package:mosaic/design/icons/app_icons.dart';

/// 插件能用的图标（docs/plugins/ui.md「图标」，测试会检查文档里的表）。
/// `plugin.json` 的 `icon` 和界面里的图标用同一张表。**名字定下来就不改**
const Map<String, IconData> pluginIcons = {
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

/// 插件自己的图标（导航、命令、管理页）：没写或者不认识时用「四个方块」
IconData pluginIcon(String? name) => pluginIcons[name] ?? AppIcons.squaresFour;
