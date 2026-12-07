import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 用户选的要导入的文件。先看大小再读（选错了一个几 GB 的文件也不会整个读进内存）
class PickedImportFile {
  const PickedImportFile({
    required this.name,
    required this.length,
    required this.read,
  });

  /// 文件名（带扩展名）
  final String name;

  /// 多大；系统没说时是 null
  final int? length;
  final Future<Uint8List> Function() read;
}

/// 导入导出、认二维码用到的系统对话框：选文件、选图片、另存为。测试里换成假的（测试环境打不开系统对话框）
abstract interface class BackupFiles {
  /// 让用户选一个文件，取消返回 null
  Future<PickedImportFile?> pick({required String title});

  /// 让用户选一张图片（安卓上是系统的照片选择器），取消返回 null
  Future<PickedImportFile?> pickImage({required String title});

  /// 让用户选地方保存 [bytes]（Windows：另存为；安卓：系统的「保存到」）。取消返回 false
  Future<bool> save({
    required String title,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/json',
  });
}

final backupFilesProvider = Provider<BackupFiles>(
  (ref) => const SystemBackupFiles(),
);

class SystemBackupFiles implements BackupFiles {
  const SystemBackupFiles();

  @override
  Future<PickedImportFile?> pick({required String title}) async {
    // 不限类型：安卓上有的文件管理器给 .json 标的类型不对，限了反而选不到
    final file = await FilePicker.pickFile(dialogTitle: title);
    if (file == null) return null;
    return PickedImportFile(
      name: file.name,
      length: await file.length(),
      read: file.readAsBytes,
    );
  }

  @override
  Future<PickedImportFile?> pickImage({required String title}) async {
    final file = await FilePicker.pickFile(
      dialogTitle: title,
      type: FileType.image,
    );
    if (file == null) return null;
    return PickedImportFile(
      name: file.name,
      length: await file.length(),
      read: file.readAsBytes,
    );
  }

  @override
  Future<bool> save({
    required String title,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/json',
  }) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: title,
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    return uri != null;
  }
}
