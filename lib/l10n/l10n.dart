import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

import 'package:mosaic/l10n/app_localizations.dart';

export 'package:mosaic/l10n/app_localizations.dart';

/// 界面文案（P1-11，ADR-0008）。文案写在 `lib/l10n/app_zh.arb`，`AppLocalizations` 是自动生成的。
///
/// 用法：`Text(context.l10n.settings_title)`。外壳、设计组件、模块都可以 import 这个文件。
extension AppL10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// App 支持的语言：现在只有中文。
const List<Locale> appSupportedLocales = AppLocalizations.supportedLocales;

/// 交给 MaterialApp 的全部文案来源：我们自己的 + Flutter 自带组件的（文本框右键菜单「粘贴」这类）。
///
/// **不要用生成的 `AppLocalizations.localizationsDelegates`**：它引用的是旧的 flutter_localizations
/// 里的 Material 文案类，和 material_ui 的组件不是同一个类型，Material 组件会找不到中文文案。
/// material_ui 自带了一份，`GlobalMaterialLocalizations.delegates` 包含 Material、Cupertino、Widgets 三种。
const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
