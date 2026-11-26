import 'package:flutter/widgets.dart';

import 'package:mosaic/core/platform/file_places.dart';
import 'package:mosaic/core/platform/platform_info.dart';
import 'package:mosaic/design/icons/app_icons.dart';
import 'package:mosaic/l10n/l10n.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_format.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';
import 'package:mosaic/modules/files/domain/file_paths.dart';
import 'package:mosaic/modules/files/domain/file_sort.dart';

/// 文件模块界面上的名字、图标（domain 不碰文案，在这里换成文字）。

String placeLabel(BuildContext context, FilePlace place) {
  final l10n = context.l10n;
  return switch (place.kind) {
    PlaceKind.home => l10n.files_placeHome,
    PlaceKind.desktop => l10n.files_placeDesktop,
    PlaceKind.downloads => l10n.files_placeDownloads,
    PlaceKind.documents => l10n.files_placeDocuments,
    PlaceKind.pictures => l10n.files_placePictures,
    PlaceKind.camera => l10n.files_placeCamera,
    PlaceKind.music => l10n.files_placeMusic,
    PlaceKind.videos => l10n.files_placeVideos,
    PlaceKind.storage => l10n.files_placeStorage,
    PlaceKind.drive =>
      place.path == '/'
          ? l10n.files_placeRoot
          : l10n.files_driveLabel(FilePaths.nameOf(place.path)),
  };
}

IconData placeIcon(PlaceKind kind) => switch (kind) {
  PlaceKind.home => AppIcons.house,
  PlaceKind.desktop => AppIcons.desktop,
  PlaceKind.downloads => AppIcons.downloadSimple,
  PlaceKind.documents => AppIcons.fileText,
  PlaceKind.pictures || PlaceKind.camera => AppIcons.image,
  PlaceKind.music => AppIcons.musicNotes,
  PlaceKind.videos => AppIcons.filmStrip,
  PlaceKind.drive || PlaceKind.storage => AppIcons.hardDrives,
};

IconData fileKindIcon(FileKind kind) => switch (kind) {
  FileKind.folder => AppIcons.folderSimpleFill,
  FileKind.image => AppIcons.fileImage,
  FileKind.pdf => AppIcons.filePdf,
  FileKind.markdown => AppIcons.fileMd,
  FileKind.code => AppIcons.fileCode,
  FileKind.text => AppIcons.fileText,
  FileKind.audio => AppIcons.fileAudio,
  FileKind.video => AppIcons.fileVideo,
  FileKind.archive => AppIcons.fileZip,
  FileKind.other => AppIcons.file,
};

String fileKindLabel(BuildContext context, FileEntry e) {
  final l10n = context.l10n;
  return switch (e.kind) {
    FileKind.folder => l10n.files_kindFolder,
    FileKind.image => l10n.files_kindImage,
    FileKind.pdf => l10n.files_kindPdf,
    FileKind.markdown => l10n.files_kindMarkdown,
    FileKind.code => l10n.files_kindCode,
    FileKind.text => l10n.files_kindText,
    FileKind.audio => l10n.files_kindAudio,
    FileKind.video => l10n.files_kindVideo,
    FileKind.archive => l10n.files_kindArchive,
    FileKind.other => () {
      final ext = extensionOf(e.name);
      return ext.isEmpty
          ? l10n.files_kindOther
          : l10n.files_kindOtherExt(ext.toUpperCase());
    }(),
  };
}

String sortLabel(BuildContext context, FileSortBy by) {
  final l10n = context.l10n;
  return switch (by) {
    FileSortBy.name => l10n.files_sortName,
    FileSortBy.modified => l10n.files_sortModified,
    FileSortBy.size => l10n.files_sortSize,
    FileSortBy.type => l10n.files_sortType,
  };
}

/// 修改时间：「今天 09:05」「昨天 21:30」「3月5日」「2024/3/5」；读不到时是空的
String formatModified(BuildContext context, int utcMs, {DateTime? now}) {
  if (utcMs <= 0) return '';
  final l10n = context.l10n;
  final t = DateTime.fromMillisecondsSinceEpoch(utcMs, isUtc: true).toLocal();
  return switch (dateDistance(t, now ?? DateTime.now())) {
    DateDistance.today => l10n.files_modifiedToday(formatClock(t)),
    DateDistance.yesterday => l10n.files_modifiedYesterday(formatClock(t)),
    DateDistance.thisYear => l10n.files_dateThisYear(t.month, t.day),
    DateDistance.older => l10n.files_dateFull(t.year, t.month, t.day),
  };
}

/// 「在资源管理器中显示」（按系统换名字）
String revealLabel(BuildContext context) {
  final l10n = context.l10n;
  if (PlatformInfo.isWindows) return l10n.files_revealWindows;
  if (PlatformInfo.isMacOS) return l10n.files_revealMac;
  return l10n.files_revealOther;
}
