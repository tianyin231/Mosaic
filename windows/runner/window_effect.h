#ifndef RUNNER_WINDOW_EFFECT_H_
#define RUNNER_WINDOW_EFFECT_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>
#include <string>

// Window backdrop materials (mica, acrylic, transparent) for the top-level
// window. Dart calls it through the "mosaic/window_effect" method channel:
//
//   setEffect({effect: "none" | "mica" | "acrylic" | "transparent",
//              dark: bool}) -> the effect that was actually applied
//
// Unsupported effects fall back to "none" (for example mica on Windows 10).
// See docs/decisions/0006-desktop-window.md.
class WindowEffect {
 public:
  WindowEffect(flutter::BinaryMessenger* messenger, HWND window);

 private:
  std::string Apply(const std::string& effect, bool dark);

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_WINDOW_EFFECT_H_
