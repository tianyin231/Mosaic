import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/platform/platform_info.dart';

/// 常用位置的种类（界面按它选名字和图标）
enum PlaceKind {
  home,
  desktop,
  downloads,
  documents,
  pictures,
  camera,
  music,
  videos,

  /// 一个磁盘（Windows 的 C:、D:……；其他电脑系统是根目录 /）
  drive,

  /// 手机的内部存储
  storage,
}

@immutable
class FilePlace {
  const FilePlace(this.kind, this.path);

  final PlaceKind kind;
  final String path;

  @override
  bool operator ==(Object other) =>
      other is FilePlace && other.kind == kind && other.path == path;

  @override
  int get hashCode => Object.hash(kind, path);
}

/// 「位置」页上的常用文件夹和磁盘（P3-3）。按系统决定，测试里换成假的。
abstract interface class FilePlacesService {
  /// 常用文件夹（只列存在的）
  Future<List<FilePlace>> folders();

  /// 磁盘（电脑）或者内部存储（手机）
  Future<List<FilePlace>> roots();

  /// 面包屑从哪里开始（手机是内部存储，前面的 /storage/emulated 用户不需要看）；电脑是 null
  String? get browseBase;
}

final filePlacesProvider = Provider<FilePlacesService>(
  (ref) => const PlatformFilePlaces(),
);

class PlatformFilePlaces implements FilePlacesService {
  const PlatformFilePlaces();

  static const _androidStorage = '/storage/emulated/0';

  @override
  String? get browseBase => PlatformInfo.isAndroid ? _androidStorage : null;

  @override
  Future<List<FilePlace>> folders() async {
    final List<(PlaceKind, String)> candidates;
    if (PlatformInfo.isAndroid) {
      const s = _androidStorage;
      candidates = const [
        (PlaceKind.downloads, '$s/Download'),
        (PlaceKind.camera, '$s/DCIM'),
        (PlaceKind.pictures, '$s/Pictures'),
        (PlaceKind.documents, '$s/Documents'),
        (PlaceKind.music, '$s/Music'),
        (PlaceKind.videos, '$s/Movies'),
      ];
    } else {
      // Windows：%USERPROFILE%；其他：$HOME。用户把「文档」挪到别的盘时这里不对（files.md 第 11 节）
      final env = Platform.environment;
      final home = PlatformInfo.isWindows ? env['USERPROFILE'] : env['HOME'];
      if (home == null || home.isEmpty) return const [];
      final sep = Platform.pathSeparator;
      candidates = [
        (PlaceKind.home, home),
        (PlaceKind.desktop, '$home${sep}Desktop'),
        (PlaceKind.downloads, '$home${sep}Downloads'),
        (PlaceKind.documents, '$home${sep}Documents'),
        (PlaceKind.pictures, '$home${sep}Pictures'),
        (PlaceKind.music, '$home${sep}Music'),
        (
          PlaceKind.videos,
          '$home$sep${PlatformInfo.isMacOS ? 'Movies' : 'Videos'}',
        ),
      ];
    }
    final exists = await Future.wait([
      for (final (_, p) in candidates) Directory(p).exists(),
    ]);
    return [
      for (var i = 0; i < candidates.length; i++)
        if (exists[i]) FilePlace(candidates[i].$1, candidates[i].$2),
    ];
  }

  @override
  Future<List<FilePlace>> roots() async {
    if (PlatformInfo.isAndroid) {
      return const [FilePlace(PlaceKind.storage, _androidStorage)];
    }
    if (!PlatformInfo.isWindows) return const [FilePlace(PlaceKind.drive, '/')];
    final letters = [
      for (var c = 0x41; c <= 0x5A; c++) '${String.fromCharCode(c)}:\\',
    ];
    final exists = await Future.wait([
      for (final d in letters) Directory(d).exists(),
    ]);
    return [
      for (var i = 0; i < letters.length; i++)
        if (exists[i]) FilePlace(PlaceKind.drive, letters[i]),
    ];
  }
}
