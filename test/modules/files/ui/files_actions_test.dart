import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/favorite_folders.dart';
import 'package:mosaic/modules/files/domain/recent_files.dart';
import 'package:mosaic/modules/files/ui/controllers/files_actions.dart';
import 'package:mosaic/modules/files/ui/controllers/files_prefs.dart';

void main() {
  const prefs = FilesPrefs(
    favorites: [
      FavoriteFolder(path: '/d/工作报告', name: '工作报告'),
      FavoriteFolder(path: '/d/照片', name: '照片'),
    ],
    recent: [
      RecentFile(path: '/d/周报.md', openedAtMs: 3),
      RecentFile(path: '/d/report.pdf', openedAtMs: 2),
      RecentFile(path: '/d/old-report.txt', openedAtMs: 1),
    ],
  );

  List<String> names(String q) => [
    for (final h in searchFiles(prefs, q))
      '${h is FolderHit ? 'F' : 'R'}:${h.name}',
  ];

  test('名字开头的在前；同样时收藏的文件夹在前、最近的按时间', () {
    expect(names('report'), ['R:report.pdf', 'R:old-report.txt']);
    // 拼音首字母：周报（zb 开头）在前，工作报告（gzbg）也对得上
    expect(names('zb'), ['R:周报.md', 'F:工作报告']);
    expect(names('gz'), ['F:工作报告']);
    expect(names('照片'), ['F:照片']);
    expect(names(''), isEmpty);
    expect(names('没有'), isEmpty);
  });

  test('最多 5 条', () {
    final many = FilesPrefs(
      recent: [
        for (var i = 0; i < 9; i++)
          RecentFile(path: '/x/a$i.txt', openedAtMs: i),
      ],
    );
    expect(searchFiles(many, 'a'), hasLength(5));
  });
}
