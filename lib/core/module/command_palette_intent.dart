import 'package:flutter/widgets.dart';

/// 「打开命令面板」。外壳在最外层处理它（app/commands/global_shortcuts.dart），
/// 模块里的搜索按钮直接 `Actions.invoke(context, const OpenCommandPaletteIntent())`，不用 import 外壳。
class OpenCommandPaletteIntent extends Intent {
  const OpenCommandPaletteIntent();
}
