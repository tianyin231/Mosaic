import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/core/module/file_handler.dart';

FileHandler h(String id, Set<String> ext, {int priority = 0}) => FileHandler(
  id: id,
  label: (_) => id,
  icon: const IconData(0),
  extensions: ext,
  priority: priority,
  open: (_, _) async {},
);

void main() {
  test('扩展名：小写、不带点，Windows 和 Unix 路径都行', () {
    expect(fileExtensionOf(r'C:\音乐\歌.FLAC'), 'flac');
    expect(fileExtensionOf('/a.b/README'), '');
    expect(fileExtensionOf('/x/.bashrc'), '');
  });

  test('按优先级排；同样优先级保持原来的顺序；* 什么都能打开', () {
    final preview = h('files.preview', {'*'}, priority: -100);
    final music = h('music.play', {'mp3', 'flac'}, priority: 10);
    final video = h('video.play', {'mp4'});
    final other = h('other.mp3', {'mp3'}, priority: 10);
    final all = [preview, music, video, other];
    expect(handlersFor(all, '/a/歌.MP3'), [music, other, preview]);
    expect(handlersFor(all, '/a/b.mp4'), [video, preview]);
    expect(handlersFor(all, '/a/c.txt'), [preview]);
    expect(handlersFor(const [], '/a/c.txt'), isEmpty);
  });
}
