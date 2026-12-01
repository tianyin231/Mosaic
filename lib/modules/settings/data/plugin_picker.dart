import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/platform_info.dart';

/// 用户选的文件。先看大小再读，免得拿错了一个几 GB 的压缩包也整个读进内存
class PickedPluginZip {
  const PickedPluginZip({required this.length, required this.read});

  /// 多大；系统没说时是 null
  final int? length;
  final Future<Uint8List> Function() read;
}

/// 让用户选一个 zip，取消时返回 null。参数是对话框的标题。
/// 包一层 provider，测试里换成假的（测试环境打不开系统的选择框）
final pickPluginZipProvider =
    Provider<Future<PickedPluginZip?> Function(String title)>(
      (ref) => (title) async {
        final file = await FilePicker.pickFile(
          dialogTitle: title,
          type: FileType.custom,
          allowedExtensions: const ['zip'],
        );
        if (file == null) return null;
        return PickedPluginZip(
          length: await file.length(),
          read: file.readAsBytes,
        );
      },
    );

/// 让用户选一个文件夹，返回路径
final pickPluginFolderProvider =
    Provider<Future<String?> Function(String title)>(
      (ref) => (title) async {
        final uri = await FilePicker.pickDirectory(dialogTitle: title);
        return uri?.toFilePath();
      },
    );

/// 能不能从文件夹导入：手机上选文件夹拿到的不是路径（安卓是 `content://`），只能用 zip
final canImportFolderProvider = Provider<bool>((ref) => PlatformInfo.isDesktop);
