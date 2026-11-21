import 'package:flutter/widgets.dart';

/// 命令面板里的一条命令（P1-9）。模块通过 `AppModule.commands` 提供，外壳也有自己的（打开模块、切换深色……）。
@immutable
class AppCommand {
  const AppCommand({
    required this.id,
    required this.title,
    required this.icon,
    required this.run,
    this.keywords = const [],
    this.shortcut,
  });

  /// 模块里唯一
  final String id;

  /// 显示的名字，比如「打开设置」
  final String title;

  final IconData icon;

  /// 额外能搜到它的词（英文、拼音……），比如「设置」带上 settings、shezhi
  final List<String> keywords;

  /// 快捷键（在整个 App 里都能用，命令面板里也会显示）
  final SingleActivator? shortcut;

  /// 执行。[context] 是 App 最外层导航栈的 context，可以用来跳转页面（`context.go(...)`）、弹出 Sheet
  final void Function(BuildContext context) run;
}

/// 模块内容的一条搜索结果（比如一首歌、一个文件）。
@immutable
class SearchResult {
  const SearchResult({
    required this.title,
    required this.icon,
    required this.open,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// 打开这条结果。[context] 同 [AppCommand.run]
  final void Function(BuildContext context) open;
}
