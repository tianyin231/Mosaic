import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';

void main() {
  test('扩展名：小写、不带点；点开头和点结尾的不算', () {
    expect(extensionOf('照片.JPG'), 'jpg');
    expect(extensionOf('a.tar.gz'), 'gz');
    expect(extensionOf('.gitignore'), '');
    expect(extensionOf('README'), '');
    expect(extensionOf('奇怪.'), '');
  });

  test('按扩展名分类', () {
    expect(kindOfName('a.png'), FileKind.image);
    expect(kindOfName('a.HEIC'), FileKind.image);
    expect(kindOfName('说明.pdf'), FileKind.pdf);
    expect(kindOfName('README.md'), FileKind.markdown);
    expect(kindOfName('main.dart'), FileKind.code);
    expect(kindOfName('index.ts'), FileKind.code); // 不是视频
    expect(kindOfName('notes.txt'), FileKind.text);
    expect(kindOfName('歌.flac'), FileKind.audio);
    expect(kindOfName('电影.mkv'), FileKind.video);
    expect(kindOfName('包.7z'), FileKind.archive);
    expect(kindOfName('data.bin'), FileKind.other);
    expect(kindOfName('Makefile'), FileKind.text);
    expect(kindOfName('.gitignore'), FileKind.text);
    expect(kindOfName('noext'), FileKind.other);
  });

  test('文件夹的类型永远是 folder（不看名字）', () {
    const e = FileEntry(name: 'photos.jpg', path: '/x/photos.jpg', isDir: true);
    expect(e.kind, FileKind.folder);
  });

  test('隐藏文件：点开头、Windows 系统文件', () {
    expect(isHiddenName('.git'), isTrue);
    expect(isHiddenName(r'$RECYCLE.BIN'), isTrue);
    expect(isHiddenName('System Volume Information'), isTrue);
    expect(isHiddenName('desktop.ini'), isTrue);
    expect(isHiddenName('NTUSER.DAT'), isTrue);
    expect(isHiddenName('AppData'), isTrue);
    expect(isHiddenName('文档'), isFalse);
    expect(isHiddenName('a.txt'), isFalse);
  });
}
