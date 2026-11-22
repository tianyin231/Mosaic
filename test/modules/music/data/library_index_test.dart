import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/data/library_database.dart';
import 'package:mosaic/modules/music/data/library_index.dart';

var _id = 0;

TrackRow track(
  String title, {
  String? artist,
  String? albumArtist,
  String? album,
  int? disc,
  int? no,
  int? year,
  String folder = '/m',
  String? cover,
}) => TrackRow(
  id: ++_id,
  path: '$folder/$title.mp3',
  root: '/m',
  folder: folder,
  fileSize: 1,
  modifiedMs: 1,
  title: title,
  artist: artist,
  albumArtist: albumArtist,
  album: album,
  discNo: disc,
  trackNo: no,
  year: year,
  durationMs: 60000,
  format: 'mp3',
  coverFile: cover,
  hasLyrics: false,
  trackKey: title,
  addedMs: _id,
);

void main() {
  test('专辑按「专辑艺人 + 专辑名」归组，合辑不拆散；按碟号、曲号排', () {
    final index = LibraryIndex.build([
      track('b', artist: '甲', albumArtist: '群星', album: '合辑', disc: 1, no: 2),
      track('a', artist: '乙', albumArtist: '群星', album: '合辑', disc: 2, no: 1),
      track('c', artist: '丙', albumArtist: '群星', album: '合辑', disc: 1, no: 1),
      track('x', artist: '甲', album: '合辑'), // 不同艺人的同名专辑：另一张
    ]);
    expect(index.albums, hasLength(2));
    final compilation = index.albums.firstWhere((a) => a.artist == '群星');
    expect(compilation.tracks.map((t) => t.row.title), ['c', 'b', 'a']);
    expect(compilation.discCount, 2);
    expect(index.album(compilation.id), same(compilation));
  });

  test('艺人按歌曲的艺人归组；未知的排最后；中文按拼音', () {
    final index = LibraryIndex.build([
      track('1', artist: '周末计划', album: 'A', year: 2021),
      track('2', artist: 'Apple', album: 'B'),
      track('3'),
      track('4', artist: '林间信号', album: 'C', year: 2020),
      track('5', artist: '林间信号', album: 'D', year: 2024),
    ]);
    expect(index.artists.map((a) => a.name), ['Apple', '林间信号', '周末计划', null]);
    final lin = index.artists[1];
    expect(lin.albums.map((a) => a.title), ['D', 'C']); // 新的在前
    expect(index.albums.last.title, isNull); // 未知专辑在最后
  });

  test('封面和年份：取第一张有封面的、最常见的年份', () {
    final index = LibraryIndex.build([
      track('1', album: 'A', artist: 'x', year: 2019),
      track('2', album: 'A', artist: 'x', year: 2020, cover: 'c.jpg'),
      track('3', album: 'A', artist: 'x', year: 2020),
    ]);
    final a = index.albums.single;
    expect(a.coverFile, 'c.jpg');
    expect(a.year, 2020);
    expect(a.durationMs, 180000);
    expect(index.artists.single.coverFile, 'c.jpg');
  });

  test('文件夹：子文件夹、每层的歌、一共几首', () {
    final index = LibraryIndex.build([
      track('a', folder: '/m'),
      track('b', folder: '/m/华语/林间信号'),
      track('c', folder: '/m/华语'),
      track('d', folder: '/m/Europe'),
      track('e', folder: '/m2'),
    ]);
    expect(index.subfolders('/m'), ['/m/Europe', '/m/华语']);
    expect(index.subfolders('/m/华语'), ['/m/华语/林间信号']);
    expect(index.folderTracks['/m']!.map((t) => t.row.title), ['a']);
    expect(index.countUnder('/m'), 4);
    expect(index.countUnder('/m/华语'), 2);
  });

  test('Windows 路径的子文件夹', () {
    final index = LibraryIndex.build([
      track('a', folder: r'D:\Music\Pop'),
      track('b', folder: r'D:\Music'),
    ]);
    expect(index.subfolders(r'D:\Music'), [r'D:\Music\Pop']);
  });
}
