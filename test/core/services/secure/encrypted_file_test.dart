import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mosaic/core/services/secure/encrypted_file.dart';

void main() {
  late Directory dir;
  late File main;
  late EncryptedFile ef;
  final key = Uint8List.fromList(List.generate(32, (i) => i));

  File sibling(String suffix) => File('${main.path}$suffix');
  List<int> text(String s) => utf8.encode(s);
  Future<String?> readText([EncryptedFile? f]) async {
    final c = await (f ?? ef).read(key);
    return c == null ? null : utf8.decode(c.plaintext);
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('encrypted_file_test');
    main = File('${dir.path}/vault.bin');
    ef = EncryptedFile(main, format: 'test-vault');
  });

  tearDown(() => dir.delete(recursive: true));

  test('还没存过：不存在，读出来是 null', () async {
    expect(await ef.exists(), isFalse);
    expect(await ef.read(key), isNull);
  });

  test('写了能读回来；文件里看不到明文；每次 IV 都不一样', () async {
    await ef.write(key, text('密码是 hunter2'));
    expect(await readText(), '密码是 hunter2');
    final first = jsonDecode(await main.readAsString()) as Map;
    expect(first['format'], 'test-vault');
    expect(first['version'], 1);
    expect(await main.readAsString(), isNot(contains('hunter2')));

    await ef.write(key, text('密码是 hunter2'));
    final second = jsonDecode(await main.readAsString()) as Map;
    expect(second['iv'], isNot(first['iv']));
    expect(sibling('.tmp').existsSync(), isFalse);
  });

  test('上一版留在 .bak：正本没了也能找回（标记成恢复的）', () async {
    await ef.write(key, text('v1'));
    await ef.write(key, text('v2'));
    expect(
      await readText(EncryptedFile(sibling('.bak'), format: 'test-vault')),
      'v1',
    );
    await main.delete();
    final c = await ef.read(key);
    expect(utf8.decode(c!.plaintext), 'v1');
    expect(c.recovered, isTrue);
  });

  test('换名换到一半断电（没有正本、.tmp 是完整的新版）：用 .tmp', () async {
    await ef.write(key, text('v1'));
    // 做出「.tmp 写完了，正本已经改名成 .bak，.tmp 还没改名」的样子
    await EncryptedFile(
      sibling('.tmp'),
      format: 'test-vault',
    ).write(key, text('v2'));
    await main.rename(sibling('.bak').path);
    final c = await ef.read(key);
    expect(utf8.decode(c!.plaintext), 'v2');
    expect(c.recovered, isFalse);
    // 接着写也正常
    await ef.write(key, text('v3'));
    expect(await readText(), 'v3');
  });

  test('.tmp 只写了一半：不管它，用正本', () async {
    await ef.write(key, text('v1'));
    await sibling('.tmp').writeAsString('{"format":"test-vault","ver');
    expect(await readText(), 'v1');
    await ef.write(key, text('v2'));
    expect(await readText(), 'v2');
  });

  test('正本坏了用 .bak；下一次写不会拿坏的盖掉好的 .bak，坏的改名成 .broken', () async {
    await ef.write(key, text('v1'));
    await ef.write(key, text('v2'));
    await main.writeAsString('坏掉的内容');
    final c = await ef.read(key);
    expect(utf8.decode(c!.plaintext), 'v1');
    expect(c.recovered, isTrue);

    await ef.write(key, text('v3'));
    expect(await readText(), 'v3');
    expect(await sibling('.broken').readAsString(), '坏掉的内容');
    expect(
      await readText(EncryptedFile(sibling('.bak'), format: 'test-vault')),
      'v1',
    );
  });

  test('钥匙不对、format 不对：读不出来，文件一个都不动', () async {
    await ef.write(key, text('v1'));
    await ef.write(key, text('v2'));
    final before = {
      for (final f in dir.listSync().whereType<File>())
        f.path: f.readAsStringSync(),
    };
    final wrong = Uint8List.fromList(List.generate(32, (i) => 255 - i));
    await expectLater(ef.read(wrong), throwsA(isA<EncryptedFileUnreadable>()));
    await expectLater(
      EncryptedFile(main, format: 'other').read(key),
      throwsA(isA<EncryptedFileUnreadable>()),
    );
    final after = {
      for (final f in dir.listSync().whereType<File>())
        f.path: f.readAsStringSync(),
    };
    expect(after, before);
  });

  test('setAside：正本和上一版都改名留着，之后算没存过', () async {
    await ef.write(key, text('v1'));
    await ef.write(key, text('v2'));
    await ef.setAside('.old');
    expect(await ef.exists(), isFalse);
    expect(sibling('.old').existsSync(), isTrue);
    expect(sibling('.old.bak').existsSync(), isTrue);
    expect(
      await readText(EncryptedFile(sibling('.old'), format: 'test-vault')),
      'v2',
    );
  });

  test('delete：正本、上一版、.tmp、坏的都删掉，之后算没存过；没有文件也不报错', () async {
    await ef.write(key, text('v1'));
    await ef.write(key, text('v2'));
    sibling('.tmp').writeAsStringSync('半份');
    sibling('.broken').writeAsStringSync('坏的');
    final other = File('${dir.path}/other.txt')..writeAsStringSync('别的');
    await ef.delete();
    expect(await ef.exists(), isFalse);
    for (final s in ['', '.bak', '.tmp', '.broken']) {
      expect(sibling(s).existsSync(), isFalse, reason: s);
    }
    expect(other.existsSync(), isTrue);
    await ef.delete();
    await ef.write(key, text('v3'));
    expect(await readText(), 'v3');
  });
}
