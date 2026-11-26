import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/data/directory_lister.dart';

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('mosaic_files_');
    addTearDown(() => tmp.deleteSync(recursive: true));
  });

  test('列出文件和子文件夹，带大小和修改时间', () async {
    File('${tmp.path}/笔记.txt').writeAsStringSync('你好');
    Directory('${tmp.path}/照片').createSync();
    final listing = await listDirectoryInBackground(tmp.path);
    expect(listing.error, isNull);
    final byName = {for (final e in listing.entries) e.name: e};
    expect(byName.keys, unorderedEquals(['笔记.txt', '照片']));
    expect(byName['照片']!.isDir, isTrue);
    expect(byName['笔记.txt']!.isDir, isFalse);
    expect(byName['笔记.txt']!.size, 6); // UTF-8 两个汉字
    expect(byName['笔记.txt']!.modifiedMs, greaterThan(0));
  });

  test('找不到的文件夹返回 notFound', () {
    final listing = listDirectorySync('${tmp.path}/没有这个');
    expect(listing.error, DirectoryError.notFound);
    expect(listing.entries, isEmpty);
  });

  test('系统错误码对应的原因', () {
    FileSystemException ex(int code) =>
        FileSystemException('x', 'p', OSError('e', code));
    expect(errorOf(ex(2)), DirectoryError.notFound);
    expect(errorOf(ex(3)), DirectoryError.notFound);
    expect(errorOf(ex(5)), DirectoryError.denied);
    expect(errorOf(ex(13)), DirectoryError.denied);
    expect(errorOf(ex(99)), DirectoryError.other);
    expect(errorOf(const FileSystemException('x')), DirectoryError.other);
  });
}
