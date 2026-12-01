import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZipDecoder;
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/app/plugins/plugin_manifest.dart';
import 'package:mosaic/app/plugins/plugin_package.dart';

import '../../helpers/plugin_zips.dart';
import '../../helpers/plugins.dart';

void main() {
  PluginPackage read(Uint8List zip) => PluginPackage.fromZip(zip, pluginL10n);

  Matcher rejects(String message) => throwsA(
    isA<PluginFormatException>().having(
      (e) => e.message,
      'message',
      contains(message),
    ),
  );

  group('压缩包', () {
    test('插件在最外层', () {
      final p = read(
        zipOf({'plugin.json': minimalManifest(), 'main.js': 'let a = "中文";'}),
      );
      expect(p.manifest.id, 'notes');
      expect(p.files['main.js'], 'let a = "中文";');
    });

    test('在一层文件夹里（GitHub 下载的、苹果电脑压缩的）；多余的文件不要', () {
      final p = read(
        zipOf({
          '__MACOSX/plugin.json': '垃圾',
          '__MACOSX/notes-main/._plugin.json': '垃圾',
          'notes-main/README.md': '说明',
          'notes-main/plugin.json': minimalManifest(),
          'notes-main/main.js': '1;',
          'notes-main/examples/plugin.json': minimalManifest(id: 'other'),
          'notes-main/examples/main.js': '2;',
        }),
      );
      expect(p.manifest.id, 'notes');
      expect(p.files.keys.toSet(), {'plugin.json', 'main.js'});
      expect(p.files['main.js'], '1;');
    });

    test('Windows 的反斜杠路径', () {
      expect(
        read(zipOf({r'notes\plugin.json': minimalManifest()})).manifest.id,
        'notes',
      );
    });

    test('没有插件、有好几个插件', () {
      expect(
        () => read(zipOf({'readme.txt': 'x'})),
        rejects('缺少文件 plugin.json'),
      );
      expect(
        () => read(
          zipOf({
            'a/plugin.json': minimalManifest(id: 'a'),
            'b/plugin.json': minimalManifest(id: 'b'),
          }),
        ),
        rejects('好几个插件'),
      );
    });

    test('不是压缩包、断掉的、空的', () {
      final zip = zipOf({'plugin.json': minimalManifest()});
      for (final bad in [
        Uint8List(0),
        utf8.encode('这不是压缩包'),
        Uint8List.sublistView(zip, 0, 40),
        Uint8List.sublistView(zip, 0, zip.length - 10),
      ]) {
        expect(() => read(bad), throwsA(isA<PluginFormatException>()));
      }
    });

    test('内容被改坏了', () {
      final zip = zipOf({'plugin.json': minimalManifest()});
      // 本地文件头 30 字节 + 文件名 11 字节之后是内容
      for (var i = 45; i < 55; i++) {
        zip[i] ^= 0xff;
      }
      expect(() => read(zip), throwsA(isA<PluginFormatException>()));
    });
  });

  group('恶意的压缩包', () {
    const mb = 1024 * 1024;

    test('解压炸弹：声明的大小超了就不解压', () {
      final zip = zipOf({
        'plugin.json': minimalManifest(),
        'main.js': Uint8List(40 * mb),
      });
      expect(zip.length, lessThan(mb));
      expect(() => read(zip), rejects('main.js 太大了'));
    });

    test('谎报大小：解压到声明的大小就停', () {
      const real = 20 * mb + 7;
      final zip = lieAboutSize(
        zipOf({'plugin.json': minimalManifest(), 'main.js': Uint8List(real)}),
        real,
        10,
      );
      expect(() => read(zip), rejects('打不开'));
    });

    test('符号链接炸弹：不碰它（ZipDecoder 会在解析时整个解压）', () {
      // 先确认造出来的真的是符号链接，不然下面等于没测
      final small = markSymlink(zipOf({'link': 'target'}), 'link');
      expect(
        ZipDecoder().decodeBytes(small).files.single.isSymbolicLink,
        isTrue,
      );

      final zip = markSymlink(
        zipOf({'plugin.json': minimalManifest(), 'link': Uint8List(200 * mb)}),
        'link',
      );
      // 造这个压缩包本身要内存，只看读的时候涨了多少
      final before = ProcessInfo.currentRss;
      expect(read(zip).files.keys, ['plugin.json']);
      expect(ProcessInfo.currentRss - before, lessThan(60 * mb));
    });

    test('路径里有 ../：只按文件名取，不会写到别处', () {
      final p = read(zipOf({'../../plugin.json': minimalManifest()}));
      expect(p.files.keys, ['plugin.json']);
    });
  });

  group('编码', () {
    final bom = utf8.encode('﻿');

    test('记事本加的 BOM 不影响', () {
      final p = read(
        zipOf({
          'plugin.json': Uint8List.fromList([
            ...bom,
            ...utf8.encode(minimalManifest()),
          ]),
          'main.js': Uint8List.fromList([...bom, ...utf8.encode('1;')]),
        }),
      );
      expect(p.files['main.js'], '1;');
    });

    test('不是 UTF-8（GBK 的中文）：说清楚是哪个文件', () {
      final zip = zipOf({
        'plugin.json': minimalManifest(),
        'main.js': Uint8List.fromList([0x2f, 0x2f, 0xd6, 0xd0, 0xce, 0xc4]),
      });
      expect(() => read(zip), rejects('main.js 要存成 UTF-8'));
    });
  });

  group('文件夹', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('mosaic_folder_');
      addTearDown(() => dir.deleteSync(recursive: true));
    });

    test('太大的文件不读进来', () {
      File('${dir.path}/plugin.json').writeAsStringSync(minimalManifest());
      File('${dir.path}/main.js').writeAsBytesSync(Uint8List(1024 * 1024 + 1));
      expect(
        PluginPackage.fromDirectory(dir, pluginL10n),
        rejects('main.js 太大了'),
      );
    });

    test('没有 plugin.json、文件夹不存在', () {
      expect(
        PluginPackage.fromDirectory(dir, pluginL10n),
        rejects('缺少文件 plugin.json'),
      );
      expect(
        PluginPackage.fromDirectory(Directory('${dir.path}/no'), pluginL10n),
        rejects('缺少文件 plugin.json'),
      );
    });
  });
}
