#ifndef RUNNER_SECURE_CLIPBOARD_H_
#define RUNNER_SECURE_CLIPBOARD_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>

// Clipboard for secrets (passwords, one-time codes). Dart calls it through
// the "mosaic/secure_clipboard" method channel
// (lib/core/platform/secure_clipboard.dart):
//
//   copy({text: String, clear: bool}) -> int token
//     Puts the text on the clipboard together with the formats that keep it
//     out of clipboard history (Win+V), the cloud clipboard and clipboard
//     monitors. The token is the clipboard sequence number after the copy.
//   clearIfUnchanged({token: int}) -> bool
//     Empties the clipboard only if nothing was copied since, that is the
//     sequence number still equals the token. Never reads the contents.
//
// If a clear is still pending when the window goes away (the app quits
// before the Dart timer fires), the destructor does the same check.
// See docs/decisions/0023-secure-clipboard.md.
class SecureClipboard {
 public:
  SecureClipboard(flutter::BinaryMessenger* messenger, HWND window);
  ~SecureClipboard();

 private:
  // Returns false if the clipboard could not be opened or written.
  bool Copy(const std::string& utf8);
  bool ClearIfUnchanged(DWORD token);

  HWND window_;
  DWORD last_token_ = 0;
  bool clear_pending_ = false;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_SECURE_CLIPBOARD_H_
