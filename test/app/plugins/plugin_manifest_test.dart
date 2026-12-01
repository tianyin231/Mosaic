import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/core/module/plugin_info.dart';

import '../../helpers/plugins.dart';

void main() {
  Map<String, Object?> base() => {
    'api': 1,
    'id': 'notes',
    'name': '便签',
    'version': '0.1.0',
  };

  PluginManifest parse(Map<String, Object?> json) =>
      PluginManifest.parse(jsonEncode(json), pluginL10n);

  void rejects(String name, Map<String, Object?> change, String message) {
    test(name, () {
      final json = base()..addAll(change);
      json.removeWhere((key, value) => value == #missing);
      expect(
        () => parse(json),
        throwsA(
          isA<PluginFormatException>().having(
            (e) => e.message,
            'message',
            contains(message),
          ),
        ),
      );
    });
  }

  test('只写必填的', () {
    final m = parse(base());
    expect(m.id, 'notes');
    expect(m.name, '便签');
    expect(m.version, '0.1.0');
    expect(m.author, isNull);
    expect(m.description, isNull);
    expect(m.icon, isNull);
    expect(m.permissions, isEmpty);
    expect(m.page, isFalse);
    expect(m.homeWidget, isNull);
    expect(m.commands, isEmpty);
  });

  test('全都写上；不认识的字段忽略', () {
    final m = parse({
      ...base(),
      'author': '小明',
      'description': '随手记',
      'icon': 'pencil',
      'permissions': ['network', 'storage'],
      'page': true,
      'homeWidget': {'title': '最近', 'size': 'wide'},
      'commands': [
        {
          'id': 'clear',
          'title': '清空',
          'keywords': ['notes'],
        },
      ],
      'future': 1,
    });
    expect(m.author, '小明');
    expect(m.description, '随手记');
    expect(m.icon, 'pencil');
    expect(m.permissions, {PluginPermission.network, PluginPermission.storage});
    expect(m.page, isTrue);
    expect(m.homeWidget!.title, '最近');
    expect(m.homeWidget!.wide, isTrue);
    expect(m.commands.single.id, 'clear');
    expect(m.commands.single.keywords, ['notes']);
  });

  test('小组件没写标题：用插件的名字，默认窄的', () {
    final w = parse({...base(), 'homeWidget': <String, Object?>{}}).homeWidget!;
    expect(w.title, '便签');
    expect(w.wide, isFalse);
  });

  group('不能导入', () {
    test('不是 JSON、最外层不是对象', () {
      for (final bad in ['{', '[]', '"x"', '']) {
        expect(
          () => PluginManifest.parse(bad, pluginL10n),
          throwsA(isA<PluginFormatException>()),
          reason: bad,
        );
      }
    });
    for (final key in ['api', 'id', 'name', 'version']) {
      rejects('缺少 $key', {key: #missing}, '缺少「$key」');
      rejects('$key 类型不对', {key: <Object>[]}, '「$key」');
    }
    rejects('名字是空的', {'name': ' '}, '缺少「name」');
    rejects('接口版本太高', {'api': 99}, '需要更新 Mosaic');
    rejects('接口版本是 0', {'api': 0}, '「api」');
    rejects('接口版本太高时，先说要更新', {'api': 99, 'id': '不认识的写法'}, '更新');
    for (final id in ['Notes', '1a', 'a-b', '便签', 'a/../b', '..']) {
      rejects('id 是 $id', {'id': id}, 'id「$id」不对');
    }
    rejects('id 是保留字', {'id': 'shell'}, 'id「shell」');
    for (final v in ['1', '1.0', 'v1.0.0', '1.0.0-beta']) {
      rejects('版本是 $v', {'version': v}, '版本「$v」');
    }
    rejects('不认识的权限', {
      'permissions': ['storage', 'camera'],
    }, '不认识的权限「camera」');
    for (final name in ['timer', 'clipboardWrite']) {
      rejects('接口版本 1 要第 2 版的权限 $name', {
        'permissions': [name],
      }, '第 2 版接口');
    }
    test('接口版本 2 可以要', () {
      final m = parse({
        ...base(),
        'api': 2,
        'permissions': ['timer', 'clipboardWrite', 'storage'],
      });
      expect(m.api, 2);
      expect(m.permissions, hasLength(3));
    });
    rejects('权限不是列表', {'permissions': 'storage'}, '「permissions」');
    rejects('小组件大小不对', {
      'homeWidget': {'size': 'huge'},
    }, '「homeWidget.size」');
    rejects('命令没有标题', {
      'commands': [
        {'id': 'a'},
      ],
    }, '缺少「commands.title」');
    rejects('命令 id 重复', {
      'commands': [
        {'id': 'a', 'title': 'x'},
        {'id': 'a', 'title': 'y'},
      ],
    }, '「a」重复');
  });
}
