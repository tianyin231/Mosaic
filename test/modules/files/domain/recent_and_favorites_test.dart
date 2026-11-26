import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/favorite_folders.dart';
import 'package:mosaic/modules/files/domain/recent_files.dart';

void main() {
  group('最近文件', () {
    test('新的在前、同一个文件只留最新一条、最多 50 条', () {
      var list = <RecentFile>[];
      for (var i = 0; i < 60; i++) {
        list = RecentFiles.add(list, '/f$i', i);
      }
      expect(list, hasLength(RecentFiles.maxCount));
      expect(list.first.path, '/f59');
      list = RecentFiles.add(list, '/f30', 100);
      expect(list.first, const RecentFile(path: '/f30', openedAtMs: 100));
      expect(list.where((r) => r.path == '/f30'), hasLength(1));
      expect(RecentFiles.remove(list, '/f30').first.path, '/f59');
    });

    test('存取：读不懂的部分跳过，读出来按时间排好、去重', () {
      final list = [
        const RecentFile(path: '/b', openedAtMs: 2),
        const RecentFile(path: '/a', openedAtMs: 1),
      ];
      expect(RecentFiles.decode(RecentFiles.encode(list)), list);
      expect(RecentFiles.decode(null), isEmpty);
      expect(RecentFiles.decode('不是 JSON'), isEmpty);
      expect(RecentFiles.decode('{"a":1}'), isEmpty);
      expect(
        RecentFiles.decode(
          '[{"path":"/a","openedAt":1},{"path":"/b","openedAt":5},'
          '{"path":"/a","openedAt":0},{"path":3},"x"]',
        ),
        const [
          RecentFile(path: '/b', openedAtMs: 5),
          RecentFile(path: '/a', openedAtMs: 1),
        ],
      );
    });
  });

  group('收藏的文件夹', () {
    const a = FavoriteFolder(path: '/a', name: 'a');
    const b = FavoriteFolder(path: '/b', name: 'b');
    const c = FavoriteFolder(path: '/c', name: 'c');

    test('加到最后、不重复；删除；拖动排序', () {
      var list = FavoriteFolders.add(const [], a);
      list = FavoriteFolders.add(list, b);
      list = FavoriteFolders.add(
        list,
        const FavoriteFolder(path: '/a', name: 'x'),
      );
      expect(list, [a, b]);
      list = FavoriteFolders.add(list, c);
      expect(FavoriteFolders.move(list, 0, 2), [b, c, a]);
      expect(FavoriteFolders.move(list, 2, 0), [c, a, b]);
      expect(FavoriteFolders.remove(list, '/b'), [a, c]);
    });

    test('存取：没有名字时用路径，坏数据跳过', () {
      expect(FavoriteFolders.decode(FavoriteFolders.encode([a, b])), [a, b]);
      expect(FavoriteFolders.decode('[{"path":"/x"},{"name":"y"},1]'), const [
        FavoriteFolder(path: '/x', name: '/x'),
      ]);
      expect(FavoriteFolders.decode('oops'), isEmpty);
    });
  });
}
