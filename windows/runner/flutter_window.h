#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "clipboard_image.h"
#include "secure_clipboard.h"
#include "win32_window.h"
#include "window_effect.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Window materials (mica / acrylic / transparent), see window_effect.h.
  std::unique_ptr<WindowEffect> window_effect_;

  // Clipboard for passwords and one-time codes, see secure_clipboard.h.
  std::unique_ptr<SecureClipboard> secure_clipboard_;

  // Reads screenshots from the clipboard, see clipboard_image.h.
  std::unique_ptr<ClipboardImage> clipboard_image_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
