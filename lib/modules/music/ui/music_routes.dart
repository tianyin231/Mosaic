/// 音乐模块的地址（docs/modules/music.md 第 3 节）。
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

String albumLocation(String albumId) => '/music/albums/$albumId';

String artistLocation(String artistId) => '/music/artists/$artistId';

/// 歌单（「我喜欢」的 id 是 `favorites`）
String playlistLocation(String playlistId) => '/music/playlists/$playlistId';

/// 某个文件夹（曲库文件夹或者它下面的子文件夹）
String folderLocation(String path) =>
    '/music/folders/open?path=${Uri.encodeQueryComponent(path)}';

/// 打开详情页：目标就在当前页面下面一层时（专辑网格 → 专辑页）用 `go`，
/// 导航栈是「网格 → 专辑」，返回回到网格，网格也会跟着让开、回来；
/// 从别处过去（艺人页 → 专辑页）用 `push`，返回回到原来的页面。
void openMusicPage(BuildContext context, String location) {
  final here = GoRouterState.of(context).uri.path;
  final parent = location.substring(0, location.lastIndexOf('/'));
  if (parent == here) {
    context.go(location);
  } else {
    unawaited(context.push(location));
  }
}
