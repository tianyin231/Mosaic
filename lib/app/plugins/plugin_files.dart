import 'dart:convert';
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
    this.readStream,
  });

  final String name;

  /// 多大；系统没说时是 null
  final int? length;
  final Future<Uint8List> Function() read;

  /// 一点一点读；没有时用 [read]
  final Stream<List<int>> Function()? readStream;

  /// 一点一点读（大文件不用整个放进内存）
  Stream<List<int>> openRead() =>
      readStream?.call() ?? Stream.fromFuture(read());
}

/// 选什么
enum PluginPickKind {
  /// 任何文件（或者 types 里的扩展名）
  file,
  image,

  /// 音频（P4-4c-2）
  audio,
}

/// 弹系统的选择框，取消时返回 null。[types] 是扩展名（只对 [PluginPickKind.file] 有用），空的是任何文件
typedef PluginFilePicker = Future<PickedPluginFile?> Function({
  required String title,
  required PluginPickKind kind,
  List<String> types,
});

/// 测试里换成假的（测试环境打不开系统的选择框）
final pluginFilePickerProvider = Provider<PluginFilePicker>(
  (ref) => _pickWithSystemDialog,
);

Future<PickedPluginFile?> _pickWithSystemDialog({
  required String title,
  required PluginPickKind kind,
  List<String> types = const [],
}) async {
  final custom = kind == PluginPickKind.file && types.isNotEmpty;
  final file = await FilePicker.pickFile(
    dialogTitle: title,
    type: switch (kind) {
      PluginPickKind.image => FileType.image,
      PluginPickKind.audio => FileType.audio,
      PluginPickKind.file => custom ? FileType.custom : FileType.any,
    },
    allowedExtensions: custom ? types : null,
  );
  if (file == null) return null;
  return PickedPluginFile(
    name: file.name,
    length: await file.length(),
    read: file.readAsBytes,
    readStream: file.readAsByteStream,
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

/// 选的音频比 [PluginSounds.maxBytes] 大
class PluginSoundTooBig implements Exception {
  const PluginSoundTooBig();
}

/// 用户选给一个插件的一个音频（P4-4c-2）：插件只知道 id 和名字
typedef PluginSound = ({String id, String name});

/// 用户选给一个插件的音频：`modules/<插件 id>/sounds/<id>.<扩展名>`，名字记在旁边的 `<id>.json`。
///
/// 存的是**副本**（安卓上选择框给的是缓存里的文件，过一阵就没了）。
/// 插件只有 id 和名字，能放，**拿不到内容和路径**（ADR-0020）
class PluginSounds {
  PluginSounds(this.dir, {this.maxBytes = defaultMaxBytes});

  final Directory dir;

  /// 一个最大多大（测试里改小）
  final int maxBytes;
  static const int defaultMaxBytes = 100 * 1024 * 1024;

  /// 一个插件最多几个
  static const int maxCount = 20;

  static final RegExp _idPattern = RegExp(r'^[0-9a-f-]{36}$');
  static final RegExp _extension = RegExp(r'^[a-z0-9]{1,5}$');

  /// 存一个，返回 id 和名字。比 [maxBytes] 大时抛 [PluginSoundTooBig]（不留下半个文件）
  Future<PluginSound> add(PickedPluginFile file) async {
    final id = const Uuid().v7();
    final dot = file.name.lastIndexOf('.');
    final ext = dot < 0 ? '' : file.name.substring(dot + 1).toLowerCase();
    final audio = File(
      _path('$id.${_extension.hasMatch(ext) ? ext : 'audio'}'),
    );
    await dir.create(recursive: true);
    final temp = File('${audio.path}.tmp');
    try {
      final sink = temp.openWrite();
      var written = 0;
      try {
        await for (final chunk in file.openRead()) {
          written += chunk.length;
          if (written > maxBytes) throw const PluginSoundTooBig();
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      await temp.rename(audio.path);
    } on Object {
      if (await temp.exists()) await temp.delete();
      rethrow;
    }
    await File(_path('$id.json')).writeAsString(
      jsonEncode({'name': file.name, 'file': _nameOf(audio)}),
      flush: true,
    );
    return (id: id, name: file.name);
  }

  /// 全部，先选的在前
  Future<List<PluginSound>> list() async {
    if (!await dir.exists()) return const [];
    final sounds = <PluginSound>[];
    await for (final e in dir.list()) {
      final name = _nameOf(e);
      if (e is! File || !name.endsWith('.json')) continue;
      final id = name.substring(0, name.length - 5);
      if (!_idPattern.hasMatch(id)) continue;
      final info = await _info(id);
      if (info != null) sounds.add((id: id, name: info.name));
    }
    return sounds..sort((a, b) => a.id.compareTo(b.id));
  }

  /// 音频文件；id 不对、没有这个时是 null（id 是插件给的，不能让它拼出别处的路径）
  Future<File?> file(String id) async {
    if (!_idPattern.hasMatch(id)) return null;
    final info = await _info(id);
    return info?.file;
  }

  /// 名字（给系统媒体控制显示用）
  Future<String?> nameOf(String id) async =>
      _idPattern.hasMatch(id) ? (await _info(id))?.name : null;

  Future<void> remove(String id) async {
    if (!_idPattern.hasMatch(id)) return;
    final info = await _info(id);
    if (info != null && await info.file.exists()) await info.file.delete();
    final json = File(_path('$id.json'));
    if (await json.exists()) await json.delete();
  }

  Future<({String name, File file})?> _info(String id) async {
    try {
      final Object? json = jsonDecode(
        await File(_path('$id.json')).readAsString(),
      );
      if (json is! Map<String, Object?>) return null;
      final Object? name = json['name'];
      final Object? fileName = json['file'];
      // 文件名也要是 <id>.<扩展名>：改过的记录不能指到别处
      if (name is! String ||
          fileName is! String ||
          !fileName.startsWith('$id.') ||
          !_extension.hasMatch(fileName.substring(id.length + 1))) {
        return null;
      }
      final file = File(_path(fileName));
      return await file.exists() ? (name: name, file: file) : null;
    } on Object {
      return null;
    }
  }

  String _path(String name) => '${dir.path}${Platform.pathSeparator}$name';

  static String _nameOf(FileSystemEntity e) =>
      e.path.split(RegExp(r'[\\/]')).lastWhere((s) => s.isNotEmpty);
}
