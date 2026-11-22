import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 让用户选一张图片，返回它的内容；用户取消时返回 null。
///
/// 参数是对话框的标题。包一层 provider 是为了测试时能换成假的（测试环境里打不开系统的文件选择器）。
final pickImageProvider = Provider<Future<Uint8List?> Function(String title)>(
  (ref) => _pickWithSystemDialog,
);

Future<Uint8List?> _pickWithSystemDialog(String title) async {
  // file_picker 13：静态方法，取消时返回 null（ADR-0007）
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: FileType.image,
  );
  return file?.readAsBytes();
}
