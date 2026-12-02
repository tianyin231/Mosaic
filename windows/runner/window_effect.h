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
// Switching never passes through a "no material" state, so the window does
// not flash black (Flutter paints transparent pixels while a material is on).
// See docs/decisions/0006-desktop-window.md.
class WindowEffect {
 public:
  WindowEffect(flutter::BinaryMessenger* messenger, HWND window);

 private:
  std::string Apply(const std::string& effect, bool dark);

  void ClearSystemBackdrop(DWORD build);
  void ClearAccent();

  HWND window_;
  // What is currently switched on, so a switch only clears what it replaces.
  // Both start as true so the first call starts from a known state.
  bool system_backdrop_on_ = true;
  bool accent_on_ = true;
  // Whether the light/dark setting has been flipped once since a system
  // backdrop was turned on, see Apply().
  bool backdrop_theme_refreshed_ = false;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_WINDOW_EFFECT_H_
