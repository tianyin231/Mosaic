/// 音乐模块的地址（docs/modules/music.md 第 3 节）。
library;

String albumLocation(String albumId) => '/music/albums/$albumId';

String artistLocation(String artistId) => '/music/artists/$artistId';

/// 某个文件夹（曲库文件夹或者它下面的子文件夹）
String folderLocation(String path) =>
    '/music/folders/open?path=${Uri.encodeQueryComponent(path)}';
