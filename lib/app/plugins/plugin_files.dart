import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'package:mosaic/core/services/background_image.dart';

/// 用户给插件选的文件。插件只知道名字和大小，**拿不到路径**
class PickedPluginFile {
  const PickedPluginFile({
    required this.name,
    required this.length,
    required this.read,
  });

  final String name;

  /// 多大；系统没说时是 null
  final int? length;
  final Future<Uint8List> Function() read;
}

/// 弹系统的选择框，取消时返回 null。[types] 是扩展名，空的是任何文件
typedef PluginFilePicker = Future<PickedPluginFile?> Function({
  required String title,
  required bool image,
  List<String> types,
});

/// 测试里换成假的（测试环境打不开系统的选择框）
final pluginFilePickerProvider = Provider<PluginFilePicker>(
  (ref) => _pickWithSystemDialog,
);

Future<PickedPluginFile?> _pickWithSystemDialog({
  required String title,
  required bool image,
  List<String> types = const [],
}) async {
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: image
        ? FileType.image
        : types.isEmpty
        ? FileType.any
        : FileType.custom,
    allowedExtensions: image || types.isEmpty ? null : types,
  );
  if (file == null) return null;
  return PickedPluginFile(
    name: file.name,
    length: await file.length(),
    read: file.readAsBytes,
  );
}

/// 用户选给一个插件的图片：`modules/<插件 id>/images/<图片 id>.png`。
///
/// 存的是**缩小并重新编码的副本**：原图不动；照片里的拍摄位置之类不会带过来；
/// 以后原图删了、挪了也还能显示。插件只有图片的 id，能显示，**拿不到内容**
class PluginImages {
  PluginImages(this.dir);

  final Directory dir;

  /// 最长边
  static const int maxSide = 1200;

  /// 一个插件最多存几张
  static const int maxCount = 60;

  static final RegExp _idPattern = RegExp(r'^[0-9a-f-]{36}$');

  /// 存一张，返回 id。打不开时抛 [FormatException]
  Future<String> add(Uint8List bytes) async {
    final png = await BackgroundImageStore.shrinkToPng(bytes, maxSide: maxSide);
    final id = const Uuid().v7();
    await dir.create(recursive: true);
    // 先写临时文件再改名：写到一半出错不会留下坏图
    final temp = File('${_path(id)}.tmp');
    await temp.writeAsBytes(png, flush: true);
    await temp.rename(_path(id));
    return id;
  }

  /// 全部图片的 id，先选的在前
  Future<List<String>> list() async {
    if (!await dir.exists()) return const [];
    final ids = <String>[];
    await for (final e in dir.list()) {
      final name = e.uri.pathSegments.last;
      if (e is! File || !name.endsWith('.png')) continue;
      final id = name.substring(0, name.length - 4);
      if (_idPattern.hasMatch(id)) ids.add(id);
    }
    return ids..sort();
  }

  Future<void> remove(String id) async {
    final f = file(id);
    if (f != null && await f.exists()) await f.delete();
  }

  /// 图片文件；id 不对时是 null（id 是插件给的，不能让它拼出别处的路径）
  File? file(String id) => _idPattern.hasMatch(id) ? File(_path(id)) : null;

  String _path(String id) => '${dir.path}${Platform.pathSeparator}$id.png';
}
