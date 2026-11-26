import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:mosaic/design/theme/app_tokens.dart';
import 'package:mosaic/modules/files/domain/file_entry.dart';
import 'package:mosaic/modules/files/domain/file_kind.dart';
import 'package:mosaic/modules/files/ui/files_texts.dart';

/// 一项的图标：文件夹用强调色，文件按类型换图标。[thumbnail] 为 true 时图片显示缩略图
/// （按显示尺寸解码，只放在内存里，docs/modules/files.md 第 5 节；解码失败时退回图标）。
class FileIcon extends StatelessWidget {
  const FileIcon({
    super.key,
    required this.entry,
    required this.size,
    this.thumbnail = false,
  });

  final FileEntry entry;
  final double size;
  final bool thumbnail;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final kind = entry.kind;
    final icon = Icon(
      fileKindIcon(kind),
      size: size,
      color: kind == FileKind.folder ? t.colors.accent : t.colors.textSecondary,
    );
    if (!thumbnail || kind != FileKind.image) {
      return SizedBox.square(
        dimension: size,
        child: Center(child: icon),
      );
    }
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.radii.sm),
        child: Image(
          image: ResizeImage.resizeIfNeeded(
            px,
            null,
            FileImage(File(entry.path)),
          ),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => Center(child: icon),
        ),
      ),
    );
  }
}
