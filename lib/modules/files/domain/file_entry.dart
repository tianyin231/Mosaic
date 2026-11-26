import 'package:flutter/foundation.dart';

import 'package:mosaic/modules/files/domain/file_kind.dart';

/// 文件夹里的一项（文件或子文件夹）。
@immutable
class FileEntry {
  const FileEntry({
    required this.name,
    required this.path,
    required this.isDir,
    this.size = 0,
    this.modifiedMs = 0,
  });

  final String name;

  /// 完整路径
  final String path;
  final bool isDir;

  /// 字节数（文件夹是 0）
  final int size;

  /// 修改时间（UTC 毫秒）；读不到时是 0
  final int modifiedMs;

  FileKind get kind => isDir ? FileKind.folder : kindOfName(name);

  /// 默认不显示的文件：点开头的，和 Windows 的系统文件（读不到隐藏属性，按名字认）
  bool get hidden => isHiddenName(name);

  @override
  bool operator ==(Object other) =>
      other is FileEntry &&
      other.path == path &&
      other.isDir == isDir &&
      other.size == size &&
      other.modifiedMs == modifiedMs;

  @override
  int get hashCode => Object.hash(path, isDir, size, modifiedMs);

  @override
  String toString() => 'FileEntry($path${isDir ? '/' : ''})';
}

/// 按名字判断要不要藏起来。Windows 的「隐藏」属性要调系统接口才能读，
/// 先按常见的系统文件名单认（docs/modules/files.md 第 11 节）
bool isHiddenName(String name) {
  if (name.startsWith('.')) return true;
  final lower = name.toLowerCase();
  if (lower.startsWith(r'$') || lower.startsWith('ntuser.')) return true;
  return _windowsSystemNames.contains(lower);
}

const _windowsSystemNames = {
  'system volume information',
  'desktop.ini',
  'thumbs.db',
  'pagefile.sys',
  'hiberfil.sys',
  'swapfile.sys',
  'dumpstack.log',
  'dumpstack.log.tmp',
  'config.msi',
  'recovery',
  'msocache',
  'documents and settings',
  'appdata',
  'application data',
  'local settings',
  'my documents',
  'nethood',
  'printhood',
  'recent',
  'sendto',
  'start menu',
  'templates',
  'cookies',
};
