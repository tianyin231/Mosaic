#include "secure_clipboard.h"

#include <flutter/standard_method_codec.h>

#include <cstdint>
#include <variant>

namespace {

// Registered formats that Windows 10 1809+ clipboard history and cloud
// clipboard look at ("Cloud Clipboard and Clipboard History Formats" on
// learn.microsoft.com). Any data in the first one keeps all formats out of
// history, cloud sync and well-behaved clipboard monitors; the other two say
// the same thing with a DWORD 0 for programs that only know those.
const wchar_t kExcludeFromMonitoring[] =
    L"ExcludeClipboardContentFromMonitorProcessing";
const wchar_t kCanIncludeInHistory[] = L"CanIncludeInClipboardHistory";
const wchar_t kCanUploadToCloud[] = L"CanUploadToCloudClipboard";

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

// Overwrites and frees memory that was not handed to the clipboard.
void FreeWiped(HGLOBAL memory, size_t bytes) {
  void* data = ::GlobalLock(memory);
  if (data != nullptr) {
    ::SecureZeroMemory(data, bytes);
    ::GlobalUnlock(memory);
  }
  ::GlobalFree(memory);
}

// Puts a DWORD in a registered format. Must be called with the clipboard open.
bool SetDwordFormat(const wchar_t* name, DWORD value) {
  const UINT format = ::RegisterClipboardFormatW(name);
  if (format == 0) {
    return false;
  }
  HGLOBAL memory = ::GlobalAlloc(GMEM_MOVEABLE, sizeof(DWORD));
  if (memory == nullptr) {
    return false;
  }
  void* data = ::GlobalLock(memory);
  if (data == nullptr) {
    ::GlobalFree(memory);
    return false;
  }
  *static_cast<DWORD*>(data) = value;
  ::GlobalUnlock(memory);
  if (::SetClipboardData(format, memory) == nullptr) {
    ::GlobalFree(memory);
    return false;
  }
  return true;
}

// Reads an int argument (the codec sends small numbers as 32-bit).
bool ReadInt(const flutter::EncodableMap& args, const char* key,
             int64_t* out) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it == args.end()) {
    return false;
  }
  if (const auto* value = std::get_if<int32_t>(&it->second)) {
    *out = *value;
    return true;
  }
  if (const auto* value = std::get_if<int64_t>(&it->second)) {
    *out = *value;
    return true;
  }
  return false;
}

}  // namespace

SecureClipboard::SecureClipboard(flutter::BinaryMessenger* messenger,
                                 HWND window)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "mosaic/secure_clipboard",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (args == nullptr) {
          result->Error("bad_arguments", "expects a map");
          return;
        }
        if (call.method_name() == "copy") {
          auto text_it = args->find(flutter::EncodableValue("text"));
          const std::string* text =
              text_it == args->end()
                  ? nullptr
                  : std::get_if<std::string>(&text_it->second);
          if (text == nullptr) {
            result->Error("bad_arguments", "copy expects text");
            return;
          }
          bool clear = false;
          auto clear_it = args->find(flutter::EncodableValue("clear"));
          if (clear_it != args->end()) {
            if (const auto* value = std::get_if<bool>(&clear_it->second)) {
              clear = *value;
            }
          }
          // The error message never contains the text.
          if (!Copy(*text)) {
            result->Error("unavailable", "the clipboard could not be written");
            return;
          }
          clear_pending_ = clear;
          result->Success(
              flutter::EncodableValue(static_cast<int64_t>(last_token_)));
          return;
        }
        if (call.method_name() == "clearIfUnchanged") {
          int64_t token = 0;
          if (!ReadInt(*args, "token", &token)) {
            result->Error("bad_arguments", "clearIfUnchanged expects token");
            return;
          }
          result->Success(flutter::EncodableValue(
              ClearIfUnchanged(static_cast<DWORD>(token))));
          return;
        }
        result->NotImplemented();
      });
}

SecureClipboard::~SecureClipboard() {
  if (clear_pending_) {
    ClearIfUnchanged(last_token_);
  }
}

bool SecureClipboard::Copy(const std::string& utf8) {
  const int source_length = static_cast<int>(utf8.size());
  int length = 0;
  if (source_length > 0) {
    length = ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), source_length,
                                   nullptr, 0);
    if (length <= 0) {
      return false;
    }
  }
  const size_t bytes = (static_cast<size_t>(length) + 1) * sizeof(wchar_t);
  HGLOBAL text = ::GlobalAlloc(GMEM_MOVEABLE, bytes);
  if (text == nullptr) {
    return false;
  }
  auto* buffer = static_cast<wchar_t*>(::GlobalLock(text));
  if (buffer == nullptr) {
    ::GlobalFree(text);
    return false;
  }
  if (length > 0) {
    ::MultiByteToWideChar(CP_UTF8, 0, utf8.data(), source_length, buffer,
                          length);
  }
  buffer[length] = L'\0';
  ::GlobalUnlock(text);

  if (!OpenClipboardWithRetry(window_)) {
    FreeWiped(text, bytes);
    return false;
  }
  // Clipboard history and monitors only look at the clipboard after
  // CloseClipboard, so all formats are already there when they do.
  bool ok = ::EmptyClipboard() != 0 &&
            SetDwordFormat(kExcludeFromMonitoring, 0) &&
            SetDwordFormat(kCanIncludeInHistory, 0) &&
            SetDwordFormat(kCanUploadToCloud, 0);
  if (ok && ::SetClipboardData(CF_UNICODETEXT, text) != nullptr) {
    text = nullptr;  // The clipboard owns it now.
  } else {
    ok = false;
  }
  ::CloseClipboard();
  if (text != nullptr) {
    FreeWiped(text, bytes);
  }
  if (!ok) {
    return false;
  }
  last_token_ = ::GetClipboardSequenceNumber();
  return true;
}

bool SecureClipboard::ClearIfUnchanged(DWORD token) {
  clear_pending_ = false;
  if (::GetClipboardSequenceNumber() != token) {
    return false;  // Something else was copied since: leave it alone.
  }
  if (!OpenClipboardWithRetry(window_)) {
    return false;
  }
  const bool emptied = ::EmptyClipboard() != 0;
  ::CloseClipboard();
  return emptied;
}
