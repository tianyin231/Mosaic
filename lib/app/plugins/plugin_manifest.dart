import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:mosaic/core/module/module_registry.dart';
import 'package:mosaic/core/module/plugin_info.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 插件文件不对。[message] 是给用户看的话，说清楚哪里不对
@immutable
class PluginFormatException implements Exception {
  const PluginFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 插件的说明文件 `plugin.json`（docs/plugins/manifest.md）。
@immutable
class PluginManifest {
  const PluginManifest({
    required this.api,
    required this.id,
    required this.name,
    required this.version,
    required this.author,
    required this.description,
    required this.icon,
    required this.permissions,
    required this.page,
    required this.homeWidget,
    required this.commands,
  });

  /// App 支持到第几版接口（docs/plugins/README.md「接口版本」）
  static const int supportedApi = 5;

  /// 这个插件用的接口版本：只能用这一版有的东西
  final int api;

  final String id;
  final String name;
  final String version;
  final String? author;
  final String? description;

  /// 图标名（`plugin_icons.dart`），没写是 null
  final String? icon;
  final Set<PluginPermission> permissions;

  /// 有没有自己的页面
  final bool page;
  final PluginHomeWidget? homeWidget;
  final List<PluginCommand> commands;

  /// 插件管理页里用的说明
  PluginInfo get info => PluginInfo(
    kind: PluginKind.script,
    version: version,
    author: author,
    permissions: permissions,
  );

  static final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9]*$');
  static final RegExp _versionPattern = RegExp(r'^\d+\.\d+\.\d+$');

  /// 解析；不对时抛 [PluginFormatException]。不认识的字段忽略
  factory PluginManifest.parse(String json, AppLocalizations l10n) {
    final Object? raw;
    try {
      raw = jsonDecode(json);
    } on FormatException catch (e) {
      throw PluginFormatException(l10n.shell_pluginBadJson(e.message));
    }
    if (raw is! Map<String, Object?>) {
      throw PluginFormatException(l10n.shell_pluginBadJsonRoot);
    }
    final r = _Reader(raw, l10n);

    // 先看接口版本：版本更高的插件，别的字段可能就是不认识的写法
    final api = r.required<int>('api');
    if (api > supportedApi) {
      throw PluginFormatException(l10n.shell_pluginApiTooNew(api));
    }
    if (api < 1) throw r.wrong('api');

    final id = r.required<String>('id');
    if (!_idPattern.hasMatch(id)) {
      throw PluginFormatException(l10n.shell_pluginBadId(id));
    }
    if (ModuleRegistry.reservedIds.contains(id)) {
      throw PluginFormatException(l10n.shell_pluginReservedId(id));
    }
    final version = r.required<String>('version');
    if (!_versionPattern.hasMatch(version)) {
      throw PluginFormatException(l10n.shell_pluginBadVersion(version));
    }
    final name = r.required<String>('name');

    final homeWidget = r.optional<Map<String, Object?>>('homeWidget');
    final commands = [
      for (final c in r.list<Map<String, Object?>>('commands'))
        PluginCommand._(_Reader(c, l10n, prefix: 'commands.')),
    ];
    final ids = <String>{};
    for (final c in commands) {
      if (!ids.add(c.id)) {
        throw PluginFormatException(l10n.shell_pluginDuplicateCommand(c.id));
      }
    }
    return PluginManifest(
      api: api,
      id: id,
      name: name,
      version: version,
      author: r.text('author'),
      description: r.text('description'),
      icon: r.text('icon'),
      permissions: {
        for (final p in r.list<String>('permissions'))
          _permission(p, api, l10n),
      },
      page: r.optional<bool>('page') ?? false,
      homeWidget: homeWidget == null
          ? null
          : PluginHomeWidget._(
              _Reader(homeWidget, l10n, prefix: 'homeWidget.'),
              name,
            ),
      commands: commands,
    );
  }
}

PluginPermission _permission(String name, int api, AppLocalizations l10n) {
  final p = PluginPermission.values.asNameMap()[name];
  if (p == null) {
    throw PluginFormatException(l10n.shell_pluginUnknownPermission(name));
  }
  if (p.since > api) {
    throw PluginFormatException(l10n.shell_pluginNeedsApi(name, p.since));
  }
  return p;
}

@immutable
class PluginHomeWidget {
  const PluginHomeWidget({required this.title, required this.wide});

  factory PluginHomeWidget._(_Reader r, String pluginName) {
    final size = r.text('size') ?? 'small';
    if (size != 'small' && size != 'wide') throw r.wrong('size');
    return PluginHomeWidget(
      title: r.text('title') ?? pluginName,
      wide: size == 'wide',
    );
  }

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

  factory PluginCommand._(_Reader r) => PluginCommand(
    id: r.required<String>('id'),
    title: r.required<String>('title'),
    keywords: r.list<String>('keywords'),
  );

  final String id;
  final String title;
  final List<String> keywords;
}

/// 按类型取字段；没有必填的、类型不对时说清楚是哪一个
class _Reader {
  const _Reader(this._map, this._l10n, {this.prefix = ''});

  final Map<String, Object?> _map;
  final AppLocalizations _l10n;
  final String prefix;

  PluginFormatException wrong(String key) =>
      PluginFormatException(_l10n.shell_pluginWrongField('$prefix$key'));

  T? optional<T extends Object>(String key) {
    final v = _map[key];
    if (v == null) return null;
    if (v is! T) throw wrong(key);
    return v;
  }

  T required<T extends Object>(String key) {
    final v = optional<T>(key);
    if (v == null || (v is String && v.trim().isEmpty)) {
      throw PluginFormatException(
        _l10n.shell_pluginMissingField('$prefix$key'),
      );
    }
    return v;
  }

  /// 可以不写的文字；空的当作没写
  String? text(String key) {
    final v = optional<String>(key);
    return v == null || v.trim().isEmpty ? null : v;
  }

  List<T> list<T extends Object>(String key) => [
    for (final v in optional<List<Object?>>(key) ?? const [])
      if (v is T) v else throw wrong(key),
  ];
}
