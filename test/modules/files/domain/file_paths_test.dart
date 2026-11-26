import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/files/domain/file_paths.dart';

void main() {
  group('Windows 路径', () {
    test('名字、上一级、拼接', () {
      expect(FilePaths.nameOf(r'C:\Users\me\文档'), '文档');
      expect(FilePaths.nameOf(r'C:\'), 'C:');
      expect(FilePaths.parentOf(r'C:\Users\me'), r'C:\Users');
      expect(FilePaths.parentOf(r'C:\Users'), r'C:\');
      expect(FilePaths.parentOf(r'C:\'), isNull);
      expect(FilePaths.join(r'C:\', 'a'), r'C:\a');
      expect(FilePaths.join(r'C:\a\', 'b'), r'C:\a\b');
      expect(FilePaths.normalize('D:'), r'D:\');
      expect(FilePaths.isRoot(r'D:\'), isTrue);
    });

    test('面包屑从盘符开始', () {
      final crumbs = FilePaths.crumbsOf(r'C:\Users\me');
      expect([for (final c in crumbs) c.name], ['C:', 'Users', 'me']);
      expect(
        [for (final c in crumbs) c.path],
        [r'C:\', r'C:\Users', r'C:\Users\me'],
      );
    });
  });

  group('Unix / 安卓路径', () {
    test('名字、上一级、在不在下面', () {
      expect(FilePaths.nameOf('/storage/emulated/0/DCIM/'), 'DCIM');
      expect(FilePaths.parentOf('/home'), '/');
      expect(FilePaths.parentOf('/'), isNull);
      expect(FilePaths.join('/', 'home'), '/home');
      expect(FilePaths.isWithin('/a/b/c', '/a/b'), isTrue);
      expect(FilePaths.isWithin('/a/bc', '/a/b'), isFalse);
      expect(FilePaths.isWithin('/a/b', '/a/b/'), isTrue);
    });

    test('面包屑：给了起点（内部存储）就从它开始', () {
      const base = '/storage/emulated/0';
      final crumbs = FilePaths.crumbsOf('$base/DCIM/Camera', base: base);
      expect(crumbs, const [
        PathCrumb(name: '0', path: base, isBase: true),
        PathCrumb(name: 'DCIM', path: '$base/DCIM'),
        PathCrumb(name: 'Camera', path: '$base/DCIM/Camera'),
      ]);
      expect(
        [for (final c in FilePaths.crumbsOf('/home/me')) c.path],
        ['/', '/home', '/home/me'],
      );
    });
  });
}
