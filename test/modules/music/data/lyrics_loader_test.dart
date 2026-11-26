import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/log/log.dart';
import 'package:mosaic/modules/music/data/lyrics_loader.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('mosaic_lrc_');
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  String song(String name) {
    final f = File('${dir.path}/$name')..writeAsStringSync('假的音频');
    return f.path;
  }

  Future<List<String>?> load(String path, {bool embedded = false}) async {
    final l = await loadLyrics(
      path,
      hasEmbedded: embedded,
      log: appLogger('test'),
    );
    return l == null ? null : [for (final x in l.lines) x.text];
  }

  test('同名 .lrc；扩展名大小写都行', () async {
    final a = song('晚风停靠.mp3');
    File('${dir.path}/晚风停靠.lrc').writeAsStringSync('[00:01.00]第一句');
    expect(await load(a), ['第一句']);

    final b = song('Song.FLAC');
    File('${dir.path}/song.Lrc').writeAsStringSync('[00:01.00]b');
    expect(await load(b), ['b']);
  });

  test('没有 .lrc、标签里也没有：null；读不出来的标签不会出错', () async {
    expect(await load(song('a.mp3')), isNull);
    expect(await load(song('b.mp3'), embedded: true), isNull);
  });

  test('GBK 的 .lrc 文件', () async {
    final a = song('老歌.mp3');
    File('${dir.path}/老歌.lrc')
        .writeAsBytesSync(gbk.encode('[00:01.00]月亮代表我的心'));
    expect(await load(a), ['月亮代表我的心']);
  });
}
