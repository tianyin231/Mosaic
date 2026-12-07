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
    this.shortcutInTextField = true,
    this.shortcutEnabled,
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

  /// 焦点在输入框里时快捷键还要不要生效。默认生效（Ctrl+, 这种和打字不冲突）；
  /// 空格、Ctrl+← → 这种输入框自己要用的给 false：在输入框里按时让给输入框
  final bool shortcutInTextField;

  /// 按下快捷键时再问一次现在要不要生效（比如空格只在音乐页面上播放暂停）。
  /// [context] 同 [run]。返回 false 时这个键交给别人处理（比如按钮的「空格 = 点一下」）。null 表示总是生效
  final bool Function(BuildContext context)? shortcutEnabled;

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
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// 打开这条结果（点这一行、回车）。[context] 同 [AppCommand.run]
  final void Function(BuildContext context) open;

  /// 除了打开以外还能做的（P6-8，比如密码条目的「复制密码」「复制验证码」）：
  /// 选中这一行时右边出现小按钮（手机上每行都有），有快捷键的按快捷键也行
  final List<SearchAction> actions;
}

/// 搜索结果上的一个附加操作（[SearchResult.actions]）
@immutable
class SearchAction {
  const SearchAction({
    required this.title,
    required this.icon,
    required this.run,
    this.shortcut,
  });

  /// 按钮的提示，比如「复制密码」
  final String title;

  final IconData icon;

  /// 选中这一行时按的快捷键（只在命令面板里有效）。搜索框里选中了文字时快捷键让给输入框
  /// （Ctrl+C 是复制选中的字）
  final SingleActivator? shortcut;

  /// 执行：面板先关掉再执行。[context] 同 [AppCommand.run]
  final void Function(BuildContext context) run;
}
