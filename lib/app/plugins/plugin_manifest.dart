import 'dart:convert';

import 'package:flutter/foundation.dart';

/// 插件的说明文件 `plugin.json`（插件验证 spike）。
///
/// 一个插件是一个文件夹：`plugin.json`（说明）、`ui.rfwtxt`（界面，rfw 文本格式）、`main.js`（逻辑）。
@immutable
class PluginManifest {
  const PluginManifest({
    required this.id,
    required this.name,
    required this.version,
    required this.description,
    required this.icon,
    required this.permissions,
    required this.page,
    required this.commands,
    this.homeWidget,
  });

  /// 和模块 id 一样：小写字母和数字，字母开头
  final String id;
  final String name;
  final String version;
  final String description;

  /// 图标名（AppIcons 的名字，比如 `plus`）
  final String icon;

  /// `storage`、`network`
  final Set<String> permissions;

  /// 有没有自己的页面（侧栏里会出现）
  final bool page;

  final PluginHomeWidget? homeWidget;
  final List<PluginCommand> commands;

  static final RegExp _id = RegExp(r'^[a-z][a-z0-9]*$');

  /// 解析；格式不对时抛 [FormatException]，说明哪里不对
  factory PluginManifest.parse(String json) {
    final Object? raw;
    try {
      raw = jsonDecode(json);
    } on FormatException catch (e) {
      throw FormatException('plugin.json 不是合法的 JSON：${e.message}');
    }
    if (raw is! Map) throw const FormatException('plugin.json 最外层要是一个对象 {}');
    final Map<Object?, Object?> map = raw;
    String str(String key, {String? fallback}) {
      final v = map[key];
      if (v is String && v.isNotEmpty) return v;
      if (fallback != null) return fallback;
      throw FormatException('plugin.json 缺少「$key」（要是文字）');
    }

    final id = str('id');
    if (!_id.hasMatch(id)) {
      throw FormatException('id「$id」不对：只能用小写字母和数字，字母开头');
    }
    final hw = raw['homeWidget'];
    final cmds = raw['commands'];
    return PluginManifest(
      id: id,
      name: str('name'),
      version: str('version', fallback: '0.0.0'),
      description: str('description', fallback: ''),
      icon: str('icon', fallback: 'squaresFour'),
      permissions: {
        for (final p in (raw['permissions'] as List?) ?? const [])
          if (p is String) p,
      },
      page: raw['page'] == true,
      homeWidget: hw is Map
          ? PluginHomeWidget(
              title: hw['title'] is String
                  ? hw['title'] as String
                  : str('name'),
              wide: hw['size'] == 'wide',
            )
          : null,
      commands: [
        for (final c in cmds is List ? cmds : const [])
          if (c is Map && c['id'] is String && c['title'] is String)
            PluginCommand(
              id: c['id'] as String,
              title: c['title'] as String,
              keywords: [
                for (final k in (c['keywords'] as List?) ?? const [])
                  if (k is String) k,
              ],
            ),
      ],
    );
  }
}

@immutable
class PluginHomeWidget {
  const PluginHomeWidget({required this.title, required this.wide});

  final String title;
  final bool wide;
}

@immutable
class PluginCommand {
  const PluginCommand({
    required this.id,
    required this.title,
    required this.keywords,
  });

  final String id;
  final String title;
  final List<String> keywords;
}
