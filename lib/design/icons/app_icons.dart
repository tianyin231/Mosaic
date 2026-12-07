// 由 tools/dev/icons/gen_icons.py 根据 tools/dev/icons/icons.txt 生成，不要手改。
// 要加图标：在 icons.txt 里加一行，再运行 python3 tools/dev/icons/gen_icons.py

import 'package:flutter/widgets.dart';

/// App 用的图标：Phosphor（MIT 许可），平时用普通版，选中时用实心版（名字带 Fill）。
///
/// 没用 phosphor_flutter 包，原因见 docs/decisions/0005-icons.md。
/// 发布版编译时只会保留用到的图标，不用担心字体体积。
abstract final class AppIcons {
  /// arrow-clockwise
  static const IconData arrowClockwise = IconData(0xe036, fontFamily: _regular);
  static const IconData arrowClockwiseFill = IconData(
    0xe036,
    fontFamily: _fill,
  );

  /// arrow-counter-clockwise
  static const IconData arrowCounterClockwise = IconData(
    0xe038,
    fontFamily: _regular,
  );
  static const IconData arrowCounterClockwiseFill = IconData(
    0xe038,
    fontFamily: _fill,
  );

  /// arrow-left
  static const IconData arrowLeft = IconData(0xe058, fontFamily: _regular);
  static const IconData arrowLeftFill = IconData(0xe058, fontFamily: _fill);

  /// arrow-square-out
  static const IconData arrowSquareOut = IconData(0xe5de, fontFamily: _regular);
  static const IconData arrowSquareOutFill = IconData(
    0xe5de,
    fontFamily: _fill,
  );

  /// arrow-up
  static const IconData arrowUp = IconData(0xe08e, fontFamily: _regular);
  static const IconData arrowUpFill = IconData(0xe08e, fontFamily: _fill);

  /// arrows-down-up
  static const IconData arrowsDownUp = IconData(0xe098, fontFamily: _regular);
  static const IconData arrowsDownUpFill = IconData(0xe098, fontFamily: _fill);

  /// bell
  static const IconData bell = IconData(0xe0ce, fontFamily: _regular);
  static const IconData bellFill = IconData(0xe0ce, fontFamily: _fill);

  /// caret-down
  static const IconData caretDown = IconData(0xe136, fontFamily: _regular);
  static const IconData caretDownFill = IconData(0xe136, fontFamily: _fill);

  /// caret-left
  static const IconData caretLeft = IconData(0xe138, fontFamily: _regular);
  static const IconData caretLeftFill = IconData(0xe138, fontFamily: _fill);

  /// caret-right
  static const IconData caretRight = IconData(0xe13a, fontFamily: _regular);
  static const IconData caretRightFill = IconData(0xe13a, fontFamily: _fill);

  /// caret-up
  static const IconData caretUp = IconData(0xe13c, fontFamily: _regular);
  static const IconData caretUpFill = IconData(0xe13c, fontFamily: _fill);

  /// check
  static const IconData check = IconData(0xe182, fontFamily: _regular);
  static const IconData checkFill = IconData(0xe182, fontFamily: _fill);

  /// check-circle
  static const IconData checkCircle = IconData(0xe184, fontFamily: _regular);
  static const IconData checkCircleFill = IconData(0xe184, fontFamily: _fill);

  /// clipboard-text
  static const IconData clipboardText = IconData(0xe198, fontFamily: _regular);
  static const IconData clipboardTextFill = IconData(0xe198, fontFamily: _fill);

  /// clock-counter-clockwise
  static const IconData clockCounterClockwise = IconData(
    0xe1a0,
    fontFamily: _regular,
  );
  static const IconData clockCounterClockwiseFill = IconData(
    0xe1a0,
    fontFamily: _fill,
  );

  /// copy
  static const IconData copy = IconData(0xe1ca, fontFamily: _regular);
  static const IconData copyFill = IconData(0xe1ca, fontFamily: _fill);

  /// desktop
  static const IconData desktop = IconData(0xe560, fontFamily: _regular);
  static const IconData desktopFill = IconData(0xe560, fontFamily: _fill);

  /// dots-six-vertical
  static const IconData dotsSixVertical = IconData(
    0xeae2,
    fontFamily: _regular,
  );
  static const IconData dotsSixVerticalFill = IconData(
    0xeae2,
    fontFamily: _fill,
  );

  /// dots-three
  static const IconData dotsThree = IconData(0xe1fe, fontFamily: _regular);
  static const IconData dotsThreeFill = IconData(0xe1fe, fontFamily: _fill);

  /// dots-three-vertical
  static const IconData dotsThreeVertical = IconData(
    0xe208,
    fontFamily: _regular,
  );
  static const IconData dotsThreeVerticalFill = IconData(
    0xe208,
    fontFamily: _fill,
  );

  /// download-simple
  static const IconData downloadSimple = IconData(0xe20c, fontFamily: _regular);
  static const IconData downloadSimpleFill = IconData(
    0xe20c,
    fontFamily: _fill,
  );

  /// eye
  static const IconData eye = IconData(0xe220, fontFamily: _regular);
  static const IconData eyeFill = IconData(0xe220, fontFamily: _fill);

  /// eye-slash
  static const IconData eyeSlash = IconData(0xe224, fontFamily: _regular);
  static const IconData eyeSlashFill = IconData(0xe224, fontFamily: _fill);

  /// file
  static const IconData file = IconData(0xe230, fontFamily: _regular);
  static const IconData fileFill = IconData(0xe230, fontFamily: _fill);

  /// file-audio
  static const IconData fileAudio = IconData(0xea20, fontFamily: _regular);
  static const IconData fileAudioFill = IconData(0xea20, fontFamily: _fill);

  /// file-code
  static const IconData fileCode = IconData(0xe914, fontFamily: _regular);
  static const IconData fileCodeFill = IconData(0xe914, fontFamily: _fill);

  /// file-image
  static const IconData fileImage = IconData(0xea24, fontFamily: _regular);
  static const IconData fileImageFill = IconData(0xea24, fontFamily: _fill);

  /// file-md
  static const IconData fileMd = IconData(0xed50, fontFamily: _regular);
  static const IconData fileMdFill = IconData(0xed50, fontFamily: _fill);

  /// file-pdf
  static const IconData filePdf = IconData(0xe702, fontFamily: _regular);
  static const IconData filePdfFill = IconData(0xe702, fontFamily: _fill);

  /// file-text
  static const IconData fileText = IconData(0xe23a, fontFamily: _regular);
  static const IconData fileTextFill = IconData(0xe23a, fontFamily: _fill);

  /// file-video
  static const IconData fileVideo = IconData(0xea22, fontFamily: _regular);
  static const IconData fileVideoFill = IconData(0xea22, fontFamily: _fill);

  /// file-zip
  static const IconData fileZip = IconData(0xe958, fontFamily: _regular);
  static const IconData fileZipFill = IconData(0xe958, fontFamily: _fill);

  /// film-strip
  static const IconData filmStrip = IconData(0xe792, fontFamily: _regular);
  static const IconData filmStripFill = IconData(0xe792, fontFamily: _fill);

  /// flashlight
  static const IconData flashlight = IconData(0xe246, fontFamily: _regular);
  static const IconData flashlightFill = IconData(0xe246, fontFamily: _fill);

  /// folder-open
  static const IconData folderOpen = IconData(0xe256, fontFamily: _regular);
  static const IconData folderOpenFill = IconData(0xe256, fontFamily: _fill);

  /// folder-simple
  static const IconData folderSimple = IconData(0xe25a, fontFamily: _regular);
  static const IconData folderSimpleFill = IconData(0xe25a, fontFamily: _fill);

  /// folder-simple-dashed
  static const IconData folderSimpleDashed = IconData(
    0xec2a,
    fontFamily: _regular,
  );
  static const IconData folderSimpleDashedFill = IconData(
    0xec2a,
    fontFamily: _fill,
  );

  /// folder-star
  static const IconData folderStar = IconData(0xea86, fontFamily: _regular);
  static const IconData folderStarFill = IconData(0xea86, fontFamily: _fill);

  /// funnel
  static const IconData funnel = IconData(0xe266, fontFamily: _regular);
  static const IconData funnelFill = IconData(0xe266, fontFamily: _fill);

  /// gear-six
  static const IconData gearSix = IconData(0xe272, fontFamily: _regular);
  static const IconData gearSixFill = IconData(0xe272, fontFamily: _fill);

  /// hard-drives
  static const IconData hardDrives = IconData(0xe2a0, fontFamily: _regular);
  static const IconData hardDrivesFill = IconData(0xe2a0, fontFamily: _fill);

  /// heart
  static const IconData heart = IconData(0xe2a8, fontFamily: _regular);
  static const IconData heartFill = IconData(0xe2a8, fontFamily: _fill);

  /// house
  static const IconData house = IconData(0xe2c2, fontFamily: _regular);
  static const IconData houseFill = IconData(0xe2c2, fontFamily: _fill);

  /// image
  static const IconData image = IconData(0xe2ca, fontFamily: _regular);
  static const IconData imageFill = IconData(0xe2ca, fontFamily: _fill);

  /// info
  static const IconData info = IconData(0xe2ce, fontFamily: _regular);
  static const IconData infoFill = IconData(0xe2ce, fontFamily: _fill);

  /// key
  static const IconData key = IconData(0xe2d6, fontFamily: _regular);
  static const IconData keyFill = IconData(0xe2d6, fontFamily: _fill);

  /// link-simple
  static const IconData linkSimple = IconData(0xe2e6, fontFamily: _regular);
  static const IconData linkSimpleFill = IconData(0xe2e6, fontFamily: _fill);

  /// list
  static const IconData list = IconData(0xe2f0, fontFamily: _regular);
  static const IconData listFill = IconData(0xe2f0, fontFamily: _fill);

  /// list-plus
  static const IconData listPlus = IconData(0xe2f8, fontFamily: _regular);
  static const IconData listPlusFill = IconData(0xe2f8, fontFamily: _fill);

  /// lock-key
  static const IconData lockKey = IconData(0xe2fe, fontFamily: _regular);
  static const IconData lockKeyFill = IconData(0xe2fe, fontFamily: _fill);

  /// lock-simple
  static const IconData lockSimple = IconData(0xe308, fontFamily: _regular);
  static const IconData lockSimpleFill = IconData(0xe308, fontFamily: _fill);

  /// magic-wand
  static const IconData magicWand = IconData(0xe6b6, fontFamily: _regular);
  static const IconData magicWandFill = IconData(0xe6b6, fontFamily: _fill);

  /// magnifying-glass
  static const IconData magnifyingGlass = IconData(
    0xe30c,
    fontFamily: _regular,
  );
  static const IconData magnifyingGlassFill = IconData(
    0xe30c,
    fontFamily: _fill,
  );

  /// microphone-stage
  static const IconData microphoneStage = IconData(
    0xe75c,
    fontFamily: _regular,
  );
  static const IconData microphoneStageFill = IconData(
    0xe75c,
    fontFamily: _fill,
  );

  /// minus
  static const IconData minus = IconData(0xe32a, fontFamily: _regular);
  static const IconData minusFill = IconData(0xe32a, fontFamily: _fill);

  /// moon
  static const IconData moon = IconData(0xe330, fontFamily: _regular);
  static const IconData moonFill = IconData(0xe330, fontFamily: _fill);

  /// music-note
  static const IconData musicNote = IconData(0xe33c, fontFamily: _regular);
  static const IconData musicNoteFill = IconData(0xe33c, fontFamily: _fill);

  /// music-notes
  static const IconData musicNotes = IconData(0xe340, fontFamily: _regular);
  static const IconData musicNotesFill = IconData(0xe340, fontFamily: _fill);

  /// note
  static const IconData note = IconData(0xe348, fontFamily: _regular);
  static const IconData noteFill = IconData(0xe348, fontFamily: _fill);

  /// palette
  static const IconData palette = IconData(0xe6c8, fontFamily: _regular);
  static const IconData paletteFill = IconData(0xe6c8, fontFamily: _fill);

  /// password
  static const IconData password = IconData(0xe752, fontFamily: _regular);
  static const IconData passwordFill = IconData(0xe752, fontFamily: _fill);

  /// pause
  static const IconData pause = IconData(0xe39e, fontFamily: _regular);
  static const IconData pauseFill = IconData(0xe39e, fontFamily: _fill);

  /// pencil-simple
  static const IconData pencilSimple = IconData(0xe3b4, fontFamily: _regular);
  static const IconData pencilSimpleFill = IconData(0xe3b4, fontFamily: _fill);

  /// play
  static const IconData play = IconData(0xe3d0, fontFamily: _regular);
  static const IconData playFill = IconData(0xe3d0, fontFamily: _fill);

  /// playlist
  static const IconData playlist = IconData(0xe6aa, fontFamily: _regular);
  static const IconData playlistFill = IconData(0xe6aa, fontFamily: _fill);

  /// plus
  static const IconData plus = IconData(0xe3d4, fontFamily: _regular);
  static const IconData plusFill = IconData(0xe3d4, fontFamily: _fill);

  /// qr-code
  static const IconData qrCode = IconData(0xe3e6, fontFamily: _regular);
  static const IconData qrCodeFill = IconData(0xe3e6, fontFamily: _fill);

  /// question
  static const IconData question = IconData(0xe3e8, fontFamily: _regular);
  static const IconData questionFill = IconData(0xe3e8, fontFamily: _fill);

  /// queue
  static const IconData queue = IconData(0xe6ac, fontFamily: _regular);
  static const IconData queueFill = IconData(0xe6ac, fontFamily: _fill);

  /// quotes
  static const IconData quotes = IconData(0xe660, fontFamily: _regular);
  static const IconData quotesFill = IconData(0xe660, fontFamily: _fill);

  /// repeat
  static const IconData repeat = IconData(0xe3f6, fontFamily: _regular);
  static const IconData repeatFill = IconData(0xe3f6, fontFamily: _fill);

  /// repeat-once
  static const IconData repeatOnce = IconData(0xe3f8, fontFamily: _regular);
  static const IconData repeatOnceFill = IconData(0xe3f8, fontFamily: _fill);

  /// rows
  static const IconData rows = IconData(0xe5a2, fontFamily: _regular);
  static const IconData rowsFill = IconData(0xe5a2, fontFamily: _fill);

  /// share-network
  static const IconData shareNetwork = IconData(0xe408, fontFamily: _regular);
  static const IconData shareNetworkFill = IconData(0xe408, fontFamily: _fill);

  /// shield-check
  static const IconData shieldCheck = IconData(0xe40c, fontFamily: _regular);
  static const IconData shieldCheckFill = IconData(0xe40c, fontFamily: _fill);

  /// shield-warning
  static const IconData shieldWarning = IconData(0xe412, fontFamily: _regular);
  static const IconData shieldWarningFill = IconData(0xe412, fontFamily: _fill);

  /// shuffle
  static const IconData shuffle = IconData(0xe422, fontFamily: _regular);
  static const IconData shuffleFill = IconData(0xe422, fontFamily: _fill);

  /// sidebar-simple
  static const IconData sidebarSimple = IconData(0xec24, fontFamily: _regular);
  static const IconData sidebarSimpleFill = IconData(0xec24, fontFamily: _fill);

  /// skip-back
  static const IconData skipBack = IconData(0xe5a4, fontFamily: _regular);
  static const IconData skipBackFill = IconData(0xe5a4, fontFamily: _fill);

  /// skip-forward
  static const IconData skipForward = IconData(0xe5a6, fontFamily: _regular);
  static const IconData skipForwardFill = IconData(0xe5a6, fontFamily: _fill);

  /// sliders-horizontal
  static const IconData slidersHorizontal = IconData(
    0xe434,
    fontFamily: _regular,
  );
  static const IconData slidersHorizontalFill = IconData(
    0xe434,
    fontFamily: _fill,
  );

  /// sort-ascending
  static const IconData sortAscending = IconData(0xe444, fontFamily: _regular);
  static const IconData sortAscendingFill = IconData(0xe444, fontFamily: _fill);

  /// sort-descending
  static const IconData sortDescending = IconData(0xe446, fontFamily: _regular);
  static const IconData sortDescendingFill = IconData(
    0xe446,
    fontFamily: _fill,
  );

  /// speaker-high
  static const IconData speakerHigh = IconData(0xe44a, fontFamily: _regular);
  static const IconData speakerHighFill = IconData(0xe44a, fontFamily: _fill);

  /// speaker-x
  static const IconData speakerX = IconData(0xe45c, fontFamily: _regular);
  static const IconData speakerXFill = IconData(0xe45c, fontFamily: _fill);

  /// square
  static const IconData square = IconData(0xe45e, fontFamily: _regular);
  static const IconData squareFill = IconData(0xe45e, fontFamily: _fill);

  /// squares-four
  static const IconData squaresFour = IconData(0xe464, fontFamily: _regular);
  static const IconData squaresFourFill = IconData(0xe464, fontFamily: _fill);

  /// star
  static const IconData star = IconData(0xe46a, fontFamily: _regular);
  static const IconData starFill = IconData(0xe46a, fontFamily: _fill);

  /// sun
  static const IconData sun = IconData(0xe472, fontFamily: _regular);
  static const IconData sunFill = IconData(0xe472, fontFamily: _fill);

  /// tag
  static const IconData tag = IconData(0xe478, fontFamily: _regular);
  static const IconData tagFill = IconData(0xe478, fontFamily: _fill);

  /// textbox
  static const IconData textbox = IconData(0xeb0a, fontFamily: _regular);
  static const IconData textboxFill = IconData(0xeb0a, fontFamily: _fill);

  /// trash
  static const IconData trash = IconData(0xe4a6, fontFamily: _regular);
  static const IconData trashFill = IconData(0xe4a6, fontFamily: _fill);

  /// upload-simple
  static const IconData uploadSimple = IconData(0xe4c0, fontFamily: _regular);
  static const IconData uploadSimpleFill = IconData(0xe4c0, fontFamily: _fill);

  /// user
  static const IconData user = IconData(0xe4c2, fontFamily: _regular);
  static const IconData userFill = IconData(0xe4c2, fontFamily: _fill);

  /// vinyl-record
  static const IconData vinylRecord = IconData(0xecac, fontFamily: _regular);
  static const IconData vinylRecordFill = IconData(0xecac, fontFamily: _fill);

  /// warning
  static const IconData warning = IconData(0xe4e0, fontFamily: _regular);
  static const IconData warningFill = IconData(0xe4e0, fontFamily: _fill);

  /// warning-circle
  static const IconData warningCircle = IconData(0xe4e2, fontFamily: _regular);
  static const IconData warningCircleFill = IconData(0xe4e2, fontFamily: _fill);

  /// waveform
  static const IconData waveform = IconData(0xe802, fontFamily: _regular);
  static const IconData waveformFill = IconData(0xe802, fontFamily: _fill);

  /// x
  static const IconData x = IconData(0xe4f6, fontFamily: _regular);
  static const IconData xFill = IconData(0xe4f6, fontFamily: _fill);

  /// x-circle
  static const IconData xCircle = IconData(0xe4f8, fontFamily: _regular);
  static const IconData xCircleFill = IconData(0xe4f8, fontFamily: _fill);

  static const String _regular = 'Phosphor';
  static const String _fill = 'PhosphorFill';
}
