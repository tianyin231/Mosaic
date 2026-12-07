#include "clipboard_image.h"

#include <flutter/standard_method_codec.h>

namespace {

// Pictures larger than this are not read (a 50-megapixel 32-bit bitmap is
// about 200 MB; the Dart side refuses more than 50 megapixels anyway).
constexpr SIZE_T kMaxBytes = 256u * 1024u * 1024u;

// Another program may hold the clipboard for a moment.
bool OpenClipboardWithRetry(HWND window) {
  for (int attempt = 0; attempt < 5; ++attempt) {
    if (::OpenClipboard(window)) {
      return true;
    }
    ::Sleep(10);
  }
  return false;
}

}  // namespace

ClipboardImage::ClipboardImage(flutter::BinaryMessenger* messenger,
                               HWND window)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "mosaic/clipboard_image",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != "readDib") {
          result->NotImplemented();
          return;
        }
        std::vector<uint8_t> bytes;
        switch (ReadDib(&bytes)) {
          case ReadResult::kOk:
            result->Success(flutter::EncodableValue(std::move(bytes)));
            return;
          case ReadResult::kNoImage:
            result->Success();
            return;
          case ReadResult::kUnavailable:
            result->Error("unavailable", "the clipboard could not be read");
            return;
        }
      });
}

ClipboardImage::ReadResult ClipboardImage::ReadDib(
    std::vector<uint8_t>* out) {
  if (!::IsClipboardFormatAvailable(CF_DIB)) {
    return ReadResult::kNoImage;
  }
  if (!OpenClipboardWithRetry(window_)) {
    return ReadResult::kUnavailable;
  }
  ReadResult status = ReadResult::kNoImage;
  HANDLE handle = ::GetClipboardData(CF_DIB);
  if (handle != nullptr) {
    const SIZE_T size = ::GlobalSize(handle);
    const void* data = ::GlobalLock(handle);
    if (data != nullptr) {
      if (size >= sizeof(BITMAPINFOHEADER) && size <= kMaxBytes) {
        const auto* begin = static_cast<const uint8_t*>(data);
        out->assign(begin, begin + size);
        status = ReadResult::kOk;
      }
      ::GlobalUnlock(handle);
    } else {
      status = ReadResult::kUnavailable;
    }
  }
  ::CloseClipboard();
  return status;
}
