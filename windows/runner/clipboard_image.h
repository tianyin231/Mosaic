#ifndef RUNNER_CLIPBOARD_IMAGE_H_
#define RUNNER_CLIPBOARD_IMAGE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <cstdint>
#include <memory>
#include <vector>

// Reads a picture (a screenshot) from the clipboard; Flutter itself only reads
// text. Dart calls it through the "mosaic/clipboard_image" method channel
// (lib/core/platform/clipboard_image.dart):
//
//   readDib() -> Uint8List or null
//     The clipboard's CF_DIB data as is: a BITMAPINFOHEADER (or a newer
//     header) followed by the pixels, without a file header. Windows
//     synthesizes CF_DIB from CF_DIBV5 and CF_BITMAP, so this covers
//     Win+Shift+S, PrtScn and "copy image" in browsers. null when there is
//     no picture on the clipboard; the error "unavailable" when the
//     clipboard could not be opened.
//
// The Dart side parses the pixels (lib/core/utils/qr_reader.dart). Nothing
// here writes to the clipboard. See docs/decisions/0024-qr-codes.md.
class ClipboardImage {
 public:
  ClipboardImage(flutter::BinaryMessenger* messenger, HWND window);

 private:
  enum class ReadResult { kOk, kNoImage, kUnavailable };

  ReadResult ReadDib(std::vector<uint8_t>* out);

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_CLIPBOARD_IMAGE_H_
