import 'package:flutter_test/flutter_test.dart';

import 'package:mosaic/modules/music/domain/library_files.dart';

void main() {
  test('认得音频文件，不分大小写', () {
    expect(isAudioFile('/a/b/歌.MP3'), isTrue);
    expect(isAudioFile(r'C:\Music\x.flac'), isTrue);
    expect(isAudioFile('/a/cover.jpg'), isFalse);
    expect(isAudioFile('/a/noext'), isFalse);
    expect(isAudioFile('/a/.mp3'), isFalse);
  });

  test('没有标题时用文件名', () {
    expect(
      titleFromFileName(r'D:\CloudMusic\下载\Famishin - Growing!.mp3'),
      'Famishin - Growing!',
    );
    expect(titleFromFileName('/x/no_ext'), 'no_ext');
  });

  test('增量扫描：只读新的和变过的，删掉没了的', () {
    const a = FileStamp(size: 1, modifiedMs: 10);
    final plan = planScan(
      known: {'/m/a.mp3': a, '/m/b.mp3': a, '/m/gone.mp3': a},
      found: {
        '/m/a.mp3': a,
        '/m/b.mp3': const FileStamp(size: 2, modifiedMs: 10),
        '/m/new.mp3': a,
      },
    );
    expect(plan.toRead, ['/m/b.mp3', '/m/new.mp3']);
    expect(plan.toRemove, ['/m/gone.mp3']);
  });

  test('认歌的键：大小写、空格、毫秒差一点都算同一首', () {
    final a = trackKeyOf(
      title: ' 晚风停靠 ',
      artist: 'Lin',
      album: '海岸线',
      durationMs: 232400,
    );
    final b = trackKeyOf(
      title: '晚风停靠',
      artist: 'lin',
      album: '海岸线',
      durationMs: 231600,
    );
    expect(a, b);
    expect(a, '晚风停靠|lin|海岸线|232');
    expect(trackKeyOf(title: 'x', durationMs: 0), 'x|||0');
  });

  test('封面指纹：内容一样就一样，内容不同就不同', () {
    expect(fingerprint([1, 2, 3]), fingerprint([1, 2, 3]));
    expect(fingerprint([1, 2, 3]), isNot(fingerprint([1, 2, 4])));
    expect(fingerprint([]), hasLength(16));
  });

  test('文件夹包含关系：Windows 不分大小写、斜杠方向不同也算', () {
    expect(isInsideRoot(r'D:\Music\a.mp3', r'd:\music'), isTrue);
    expect(isInsideRoot('D:/Music/sub/a.mp3', r'D:\Music\'), isTrue);
    expect(isInsideRoot(r'D:\Music2\a.mp3', r'D:\Music'), isFalse);
    expect(
      isInsideRoot('/storage/emulated/0/Music', '/storage/emulated/0/Music'),
      isTrue,
    );
  });

  test('加曲库文件夹：已经包含的不加，包含旧的就替换', () {
    expect(addRoot(['/m'], '/m/sub'), isNull);
    expect(addRoot(['/m'], '/m'), isNull);
    expect(addRoot(['/m/a', '/m/b', '/x'], '/m'), ['/x', '/m']);
    expect(addRoot([], '/m'), ['/m']);
  });

  test('选文件夹的地址转成路径', () {
    expect(
      folderPathFromUri(
        Uri.parse(
          'content://com.android.externalstorage.documents/tree/primary%3AMusic%2F%E5%8D%8E%E8%AF%AD',
        ),
      ),
      '/storage/emulated/0/Music/华语',
    );
    expect(
      folderPathFromUri(
        Uri.parse(
          'content://com.android.externalstorage.documents/tree/primary%3A',
        ),
      ),
      '/storage/emulated/0',
    );
    expect(
      folderPathFromUri(
        Uri.parse(
          'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3AMusic',
        ),
      ),
      '/storage/1A2B-3C4D/Music',
    );
    expect(
      folderPathFromUri(
        Uri.parse(
          'content://com.android.providers.downloads.documents/tree/downloads',
        ),
      ),
      isNull,
    );
    expect(folderPathFromUri(Uri.file('/home/me/Music')), '/home/me/Music');
    expect(
      folderPathFromUri(Uri.directory('/home/me/Music')),
      '/home/me/Music',
    );
    expect(
      folderPathFromUri(
        Uri.directory(r'D:\Music', windows: true),
        windows: true,
      ),
      r'D:\Music',
    );
    expect(
      folderPathFromUri(Uri.directory(r'D:\', windows: true), windows: true),
      r'D:\',
    );
  });
}
