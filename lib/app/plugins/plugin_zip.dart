import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';
import 'package:mosaic/l10n/l10n.dart';

/// 从压缩包里取出插件的几个文件（ADR-0016）。压缩包来路不明，要当心：
///
/// - **不用 `ZipDecoder`**：它解析时就会把「符号链接」整个解压，几百 KB 的压缩包能吃掉几百 MB 内存。
///   这里只读目录（[ZipDirectory]），自己挑要的文件
/// - 先看声明的大小再解压；archive 保证解压出来的不会超过声明的大小，谎报的会抛异常
/// - 只按文件名挑那几个，**从来不按压缩包里的路径写文件**，所以 `../` 之类没有用
///
/// 插件可以在最外层，也可以在一层文件夹里（压缩整个文件夹、从 GitHub 下载的都是这样）
Map<String, Uint8List> readPluginZip(Uint8List bytes, AppLocalizations l10n) {
  final List<ZipFileHeader> headers;
  try {
    final directory = ZipDirectory()
      ..read(InputMemoryStream(bytes), verify: true);
    if (directory.filePosition < 0) throw ArchiveException('不是 zip');
    headers = directory.fileHeaders;
  } on FormatException {
    throw PluginFormatException(l10n.shell_pluginZipUnreadable);
  }

  // 说明文件在最浅的那层；同一层有好几个就不知道要装哪个
  final manifests = [
    for (final h in headers)
      if (_split(h.filename) case final path
          when path.last == PluginPackage.manifestFile && path[0] != '__MACOSX')
        path,
  ]..sort((a, b) => a.length.compareTo(b.length));
  if (manifests.isEmpty) {
    throw PluginFormatException(
      l10n.shell_pluginMissingFile(PluginPackage.manifestFile),
    );
  }
  if (manifests.length > 1 && manifests[1].length == manifests[0].length) {
    throw PluginFormatException(l10n.shell_pluginZipMany);
  }
  final folder = _folderOf(manifests.first);

  final out = <String, Uint8List>{};
  for (final header in headers) {
    final path = _split(header.filename);
    if (_folderOf(path) != folder) continue;
    if (!PluginPackage.fileNames.contains(path.last)) continue;
    out[path.last] = _read(header, path.last, l10n);
  }
  return out;
}

Uint8List _read(ZipFileHeader header, String name, AppLocalizations l10n) {
  final file = header.file!;
  if (file.uncompressedSize < 0 ||
      file.uncompressedSize > PluginPackage.maxFileBytes) {
    throw PluginFormatException(l10n.shell_pluginFileTooBig(name));
  }
  file
    ..verify = true
    ..throwOnError = true;
  try {
    return ArchiveFile.file(name, file.uncompressedSize, file).content;
  } on FormatException {
    // 坏了、谎报大小、有密码、压缩方式不认识
    throw PluginFormatException(l10n.shell_pluginZipUnreadable);
  }
}

List<String> _split(String name) => name.replaceAll(r'\', '/').split('/');

String _folderOf(List<String> path) =>
    path.sublist(0, path.length - 1).join('/');
