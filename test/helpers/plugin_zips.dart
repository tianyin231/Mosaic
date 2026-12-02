import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// 最小的、能装的 plugin.json
String minimalManifest({
  String id = 'notes',
  String version = '0.1.0',
  List<String> permissions = const [],
  int api = 1,
}) => jsonEncode({
  'api': api,
  'id': id,
  'name': '插件 $id',
  'version': version,
  'permissions': permissions,
});

/// 压一个 zip：路径 → 内容（文字或字节）
Uint8List zipOf(Map<String, Object> files) {
  final archive = Archive();
  for (final MapEntry(key: name, value: content) in files.entries) {
    archive.add(
      ArchiveFile.bytes(
        name,
        content is String ? utf8.encode(content) : content as Uint8List,
      ),
    );
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

/// 把 zip 里叫 [name] 的条目改成「符号链接」：直接改目录里的文件类型
Uint8List markSymlink(Uint8List zip, String name) {
  const centralHeader = 0x02014b50;
  final out = Uint8List.fromList(zip);
  final data = ByteData.sublistView(out);
  for (var i = 0; i + 46 <= out.length; i++) {
    if (data.getUint32(i, Endian.little) != centralHeader) continue;
    final length = data.getUint16(i + 28, Endian.little);
    if (utf8.decode(out.sublist(i + 46, i + 46 + length)) != name) continue;
    // 「由谁制作」的高字节 3 是 Unix；外部属性的高 16 位是文件类型和权限，0xa000 是符号链接
    data
      ..setUint8(i + 5, 3)
      ..setUint32(i + 38, 0xa1ff << 16, Endian.little);
    return out;
  }
  throw StateError('没找到 $name');
}

/// 把 zip 里声明的大小 [real] 全部改成 [fake]（谎报大小的恶意压缩包）
Uint8List lieAboutSize(Uint8List zip, int real, int fake) {
  final out = Uint8List.fromList(zip);
  final data = ByteData.sublistView(out);
  var changed = 0;
  for (var i = 0; i + 4 <= out.length; i++) {
    if (data.getUint32(i, Endian.little) == real) {
      data.setUint32(i, fake, Endian.little);
      changed++;
    }
  }
  if (changed == 0) throw StateError('没找到大小 $real');
  return out;
}
