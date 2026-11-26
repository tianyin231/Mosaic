import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';

FileEntry f(String name, {int size = 0, int time = 0}) => FileEntry(
  name: name,
  path: '/d/$name',
  isDir: false,
  size: size,
  modifiedMs: time,
);

FileEntry d(String name, {int time = 0}) =>
    FileEntry(name: name, path: '/d/$name', isDir: true, modifiedMs: time);

List<String> names(List<FileEntry> l) => [for (final e in l) e.name];

void main() {
  test('自然排序：数字按大小，前导 0 不影响', () {
    expect(naturalCompare('2.txt', '10.txt'), lessThan(0));
    expect(naturalCompare('a10', 'a9'), greaterThan(0));
    expect(naturalCompare('a01', 'a1'), greaterThan(0)); // 数值相同，前导 0 少的在前
    expect(naturalCompare('a', 'a1'), lessThan(0));
    expect(naturalCompare('x', 'x'), 0);
    // 很长的数字也不会溢出
    expect(
      naturalCompare('v99999999999999999999', 'v100000000000000000000'),
      lessThan(0),
    );
  });

  test('按名称：文件夹在前；中文按拼音和英文混排；不分大小写；数字开头的在前', () {
    final list = [
      f('周报.txt'),
      f('b.txt'),
      d('照片'),
      f('A.txt'),
      f('10.txt'),
      f('2.txt'),
      d('archive'),
    ];
    expect(names(sortEntries(list, FileSort.byName)), [
      'archive',
      '照片',
      '2.txt',
      '10.txt',
      'A.txt',
      'b.txt',
      '周报.txt',
    ]);
  });

  test('降序：文件夹仍然在前', () {
    final list = [f('a'), f('b'), d('x'), d('y')];
    expect(
      names(
        sortEntries(list, const FileSort(FileSortBy.name, descending: true)),
      ),
      ['y', 'x', 'b', 'a'],
    );
  });

  test('按大小、修改时间、类型；相同时按名字', () {
    final list = [
      f('b.txt', size: 10, time: 3),
      f('a.txt', size: 10, time: 1),
      f('c.png', size: 5, time: 2),
    ];
    expect(names(sortEntries(list, const FileSort(FileSortBy.size))), [
      'c.png',
      'a.txt',
      'b.txt',
    ]);
    expect(
      names(
        sortEntries(list, const FileSort(FileSortBy.size, descending: true)),
      ),
      ['a.txt', 'b.txt', 'c.png'],
    );
    expect(
      names(
        sortEntries(
          list,
          const FileSort(FileSortBy.modified, descending: true),
        ),
      ),
      ['b.txt', 'c.png', 'a.txt'],
    );
    expect(names(sortEntries(list, const FileSort(FileSortBy.type))), [
      'c.png',
      'a.txt',
      'b.txt',
    ]);
  });
}
