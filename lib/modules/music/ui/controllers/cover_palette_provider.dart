import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mosaic/core/module/module_providers.dart';
import 'package:mosaic/modules/music/data/music_library_owner.dart';
import 'package:mosaic/modules/music/domain/cover_palette.dart';
import 'package:mosaic/modules/music/ui/controllers/music_providers.dart';

/// 封面缩小到多大再取色（取主色不需要细节，越小越快）
const _sampleSize = 32;

/// 某张封面（`covers/` 里的文件名）的主色。没有封面、读不出来时是 null（用深灰底）。
///
/// 结果留在内存里（每张封面只有 3 个数），同一张专辑切歌时不用重新算。
final coverPaletteProvider = FutureProvider.family<CoverPalette?, String?>((
  ref,
  coverFile,
) async {
  if (coverFile == null) return null;
  final file = ref.read(musicLibraryProvider).coverFile(coverFile);
  try {
    final bytes = await file.readAsBytes();
    final codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: _sampleSize,
      targetHeight: _sampleSize,
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    final data = await frame.image.toByteData();
    frame.image.dispose();
    if (data == null) return null;
    final colors = dominantColors(data.buffer.asUint8List());
    return colors.isEmpty ? null : CoverPalette(colors);
  } on Object catch (e, s) {
    ref
        .read(moduleContextProvider(musicModuleId))
        .log
        .info('封面取色失败：$coverFile', e, s);
    return null;
  }
}, retry: (_, _) => null);
