import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/plugin_files.dart';

/// 用户选给插件的音频（P4-4c-2，ADR-0020）：存副本，插件只有 id
void main() {
  late Directory dir;
  late PluginSounds sounds;

  setUp(() {
    final root = Directory.systemTemp.createTempSync('mosaic_sounds_');
    addTearDown(() => root.deleteSync(recursive: true));
    dir = Directory('${root.path}/sounds');
    sounds = PluginSounds(dir, maxBytes: 10);
  });

  PickedPluginFile file(String name, List<List<int>> chunks) =>
      PickedPluginFile(
        name: name,
        length: null,
        read: () async => Uint8List(0),
        readStream: () => Stream.fromIterable(chunks),
      );

  test('存一份副本：名字、内容；列出来、删掉', () async {
    final s = await sounds.add(
      file('雨声.MP3', [
        [1, 2],
        [3],
      ]),
    );
    expect(s.name, '雨声.MP3');
    final f = (await sounds.file(s.id))!;
    expect(f.path, endsWith('${s.id}.mp3'));
    expect(f.readAsBytesSync(), [1, 2, 3]);
    expect(await sounds.list(), [s]);
    expect(await sounds.nameOf(s.id), '雨声.MP3');

    await sounds.remove(s.id);
    expect(await sounds.list(), isEmpty);
    expect(dir.listSync(), isEmpty);
  });

  test('读的时候才发现太大：不留下半个文件', () async {
    await expectLater(
      sounds.add(
        file('大.mp3', [
          List.filled(10, 0),
          [1],
        ]),
      ),
      throwsA(isA<PluginSoundTooBig>()),
    );
    expect(dir.listSync(), isEmpty);
  });

  test('大块写到一半超了：也不留下半个文件', () async {
    final big = PluginSounds(dir);
    await expectLater(
      big.add(
        file('大.mp3', [
          Uint8List(PluginSounds.defaultMaxBytes),
          [1],
        ]),
      ),
      throwsA(isA<PluginSoundTooBig>()),
    );
    expect(dir.listSync(), isEmpty);
  });

  test('奇怪的扩展名换掉；id 不对、记录被改过的都找不到', () async {
    final s = await sounds.add(
      file('a.b/../x', [
        [1],
      ]),
    );
    expect((await sounds.file(s.id))!.path, endsWith('${s.id}.audio'));
    for (final id in ['../x', '', '${s.id}/..', s.id.toUpperCase()]) {
      expect(await sounds.file(id), isNull, reason: id);
    }
    // 记录里的文件名改成别处一个真的存在的文件（长度凑得让扩展名的检查也能过）
    final outside = '${'./' * 16}../abmp3';
    expect(outside.substring(s.id.length + 1), 'mp3');
    File('${dir.parent.path}/abmp3').writeAsStringSync('别的东西');
    File('${dir.path}/${s.id}.json')
        .writeAsStringSync('{"name":"x","file":"$outside"}');
    expect(await sounds.file(s.id), isNull);
    expect(await sounds.list(), isEmpty);
  });
}
