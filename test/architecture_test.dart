import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 架构守卫测试：检查 lib/ 下的 import 是否遵守依赖规则。
///
/// 规则见 docs/ARCHITECTURE.md 第 3 节和 docs/decisions/0002-module-architecture.md：
/// - 模块之间不能互相 import，模块也不能 import app/
/// - app/ 只能 import 模块的入口文件 `modules/<id>/<id>_module.dart`
/// - design/ 不能 import modules/ 和 app/
/// - core/ 不能 import design/、modules/、app/ 和 l10n/（core 不放界面文案）
/// - l10n/ 只放文案，不能 import 本项目别的目录
/// - lib/ 顶层只允许 main.dart，其他文件必须放进约定的目录
void main() {
  final packageName = _readPackageName();
  final dartFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('lib/ 下的文件都在约定的目录里', () {
    final misplaced = <String>[];
    for (final file in dartFiles) {
      final path = _libRelative(file.path);
      if (_layerOf(path).kind == _Kind.unknown) misplaced.add(path);
    }
    expect(
      misplaced,
      isEmpty,
      reason:
          '这些文件不在 app/ core/ design/ l10n/ modules/ 里：\n'
          '${misplaced.join('\n')}',
    );
  });

  test('import 遵守依赖规则', () {
    final violations = <String>[];
    for (final file in dartFiles) {
      final fromPath = _libRelative(file.path);
      final from = _layerOf(fromPath);
      for (final uri in _importedUris(file)) {
        final toPath = _resolveToLibPath(uri, fromPath, packageName);
        if (toPath == null) continue; // dart: 或第三方包
        final reason = _violation(from, _layerOf(toPath), toPath);
        if (reason != null) violations.add('$fromPath → $toPath\n    $reason');
      }
    }
    expect(
      violations,
      isEmpty,
      reason: '发现违反依赖规则的 import：\n${violations.join('\n')}',
    );
  });
}

enum _Kind { app, core, design, l10n, module, unknown }

class _Layer {
  const _Layer(this.kind, [this.moduleId]);

  final _Kind kind;
  final String? moduleId;
}

_Layer _layerOf(String libPath) {
  final parts = libPath.split('/');
  if (parts.length == 1) {
    return parts.first == 'main.dart'
        ? const _Layer(_Kind.app)
        : const _Layer(_Kind.unknown);
  }
  switch (parts.first) {
    case 'app':
      return const _Layer(_Kind.app);
    case 'core':
      return const _Layer(_Kind.core);
    case 'design':
      return const _Layer(_Kind.design);
    case 'l10n':
      return const _Layer(_Kind.l10n);
    case 'modules':
      return parts.length >= 3
          ? _Layer(_Kind.module, parts[1])
          : const _Layer(_Kind.unknown);
  }
  return const _Layer(_Kind.unknown);
}

/// 返回违规原因；不违规时返回 null。
String? _violation(_Layer from, _Layer to, String toPath) {
  switch (from.kind) {
    case _Kind.module:
      if (to.kind == _Kind.module && to.moduleId != from.moduleId) {
        return '模块之间不能互相 import。需要协作请走注册表或 core/services';
      }
      if (to.kind == _Kind.app) return '模块不能依赖外壳 app/';
    case _Kind.app:
      if (to.kind == _Kind.module) {
        final id = to.moduleId!;
        if (toPath != 'modules/$id/${id}_module.dart') {
          return '外壳只能 import 模块的入口文件 modules/$id/${id}_module.dart';
        }
      }
    case _Kind.design:
      if (to.kind == _Kind.module || to.kind == _Kind.app) {
        return 'design/ 不能依赖 modules/ 或 app/';
      }
    case _Kind.core:
      if (to.kind == _Kind.design ||
          to.kind == _Kind.module ||
          to.kind == _Kind.app ||
          to.kind == _Kind.l10n) {
        return 'core/ 不能依赖 design/、modules/、app/ 或 l10n/（界面文案放在调用它的地方）';
      }
    case _Kind.l10n:
      if (to.kind != _Kind.l10n) return 'l10n/ 只放文案，不能依赖本项目别的目录';
    case _Kind.unknown:
      break;
  }
  return null;
}

final _directive = RegExp(r'^\s*(?:import|export)\s+([^;]+);', multiLine: true);
final _quoted = RegExp(r'''['"]([^'"]+)['"]''');

/// 一个文件里所有 import/export 的 URI（包括条件导入里的备选 URI）。
Iterable<String> _importedUris(File file) sync* {
  final source = file.readAsStringSync();
  for (final directive in _directive.allMatches(source)) {
    for (final uri in _quoted.allMatches(directive.group(1)!)) {
      yield uri.group(1)!;
    }
  }
}

/// 把 import 的 URI 换算成相对 lib/ 的路径；不是本项目的文件时返回 null。
String? _resolveToLibPath(String uri, String fromPath, String packageName) {
  if (uri.startsWith('dart:')) return null;
  if (uri.startsWith('package:')) {
    final prefix = 'package:$packageName/';
    return uri.startsWith(prefix) ? uri.substring(prefix.length) : null;
  }
  // 相对路径 import（lint 要求用 package import，这里兜底也检查一下）
  final segments = fromPath.split('/')..removeLast();
  for (final part in uri.split('/')) {
    if (part == '..') {
      if (segments.isEmpty) return null;
      segments.removeLast();
    } else if (part != '.') {
      segments.add(part);
    }
  }
  return segments.join('/');
}

String _libRelative(String path) {
  final normalized = path.replaceAll(r'\', '/');
  return normalized.substring(normalized.indexOf('lib/') + 'lib/'.length);
}

String _readPackageName() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final match = RegExp(r'^name:\s*(\S+)', multiLine: true).firstMatch(pubspec);
  return match!.group(1)!;
}
