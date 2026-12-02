#include "window_effect.h"

#include <dwmapi.h>
#include <flutter/standard_method_codec.h>

#include <variant>

namespace {

// DWM attributes, spelled out so that older Windows SDKs still compile.
constexpr DWORD kDwmwaUseImmersiveDarkMode = 20;
constexpr DWORD kDwmwaCaptionColor = 35;
constexpr DWORD kDwmwaSystemBackdropType = 38;  // Windows 11 22H2+
constexpr DWORD kDwmwaMicaEffect = 1029;        // Windows 11 21H2

// DWM_SYSTEMBACKDROP_TYPE values.
constexpr int kBackdropNone = 1;
constexpr int kBackdropMica = 2;
constexpr int kBackdropAcrylic = 3;

// Windows builds that introduced each capability.
constexpr DWORD kBuildWin10Acrylic = 17134;  // Windows 10 1803
constexpr DWORD kBuildWin11 = 22000;         // Windows 11 21H2 (mica)
constexpr DWORD kBuildBackdropType = 22523;  // DWMWA_SYSTEMBACKDROP_TYPE

// Undocumented SetWindowCompositionAttribute, used for acrylic and full
// transparency where the system backdrop API is not available.
constexpr int kWcaAccentPolicy = 19;
constexpr int kAccentDisabled = 0;
constexpr int kAccentTransparentGradient = 2;
constexpr int kAccentAcrylicBlurBehind = 4;

struct AccentPolicy {
  int accent_state;
  int accent_flags;
  DWORD gradient_color;  // 0xAABBGGRR
  int animation_id;
};

struct WindowCompositionAttributeData {
  int attribute;
  PVOID data;
  SIZE_T size;
};

using SetWindowCompositionAttributeFn =
    BOOL(WINAPI*)(HWND, WindowCompositionAttributeData*);
using RtlGetVersionFn = LONG(WINAPI*)(PRTL_OSVERSIONINFOW);

DWORD WindowsBuildNumber() {
  HMODULE ntdll = ::GetModuleHandleW(L"ntdll.dll");
  if (ntdll == nullptr) {
    return 0;
  }
  auto rtl_get_version = reinterpret_cast<RtlGetVersionFn>(
      ::GetProcAddress(ntdll, "RtlGetVersion"));
  if (rtl_get_version == nullptr) {
    return 0;
  }
  RTL_OSVERSIONINFOW info = {};
  info.dwOSVersionInfoSize = sizeof(info);
  if (rtl_get_version(&info) != 0) {
    return 0;
  }
  return info.dwBuildNumber;
}

void SetAccent(HWND window, int state, DWORD gradient_color) {
  HMODULE user32 = ::GetModuleHandleW(L"user32.dll");
  if (user32 == nullptr) {
    return;
  }
  auto set_attribute = reinterpret_cast<SetWindowCompositionAttributeFn>(
      ::GetProcAddress(user32, "SetWindowCompositionAttribute"));
  if (set_attribute == nullptr) {
    return;
  }
  AccentPolicy policy = {state, 2, gradient_color, 0};
  WindowCompositionAttributeData data = {kWcaAccentPolicy, &policy,
                                         sizeof(policy)};
  set_attribute(window, &data);
}

}  // namespace

WindowEffect::WindowEffect(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "mosaic/window_effect",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() != "setEffect") {
          result->NotImplemented();
          return;
        }
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (args == nullptr) {
          result->Error("bad_arguments", "setEffect expects a map");
          return;
        }
        std::string effect = "none";
        bool dark = false;
        auto effect_it = args->find(flutter::EncodableValue("effect"));
        if (effect_it != args->end()) {
          if (const auto* value = std::get_if<std::string>(&effect_it->second)) {
            effect = *value;
          }
        }
        auto dark_it = args->find(flutter::EncodableValue("dark"));
        if (dark_it != args->end()) {
          if (const auto* value = std::get_if<bool>(&dark_it->second)) {
            dark = *value;
          }
        }
        result->Success(flutter::EncodableValue(Apply(effect, dark)));
      });
}

void WindowEffect::ClearSystemBackdrop(DWORD build) {
  if (!system_backdrop_on_) {
    return;
  }
  if (build >= kBuildBackdropType) {
    int none = kBackdropNone;
    ::DwmSetWindowAttribute(window_, kDwmwaSystemBackdropType, &none,
                            sizeof(none));
  }
  if (build >= kBuildWin11) {
    BOOL mica_off = FALSE;
    ::DwmSetWindowAttribute(window_, kDwmwaMicaEffect, &mica_off,
                            sizeof(mica_off));
  }
  system_backdrop_on_ = false;
  backdrop_theme_refreshed_ = false;
}

void WindowEffect::ClearAccent() {
  if (!accent_on_) {
    return;
  }
  SetAccent(window_, kAccentDisabled, 0);
  accent_on_ = false;
}

std::string WindowEffect::Apply(const std::string& effect, bool dark) {
  const DWORD build = WindowsBuildNumber();
  BOOL dark_mode = dark ? TRUE : FALSE;
  ::DwmSetWindowAttribute(window_, kDwmwaUseImmersiveDarkMode, &dark_mode,
                          sizeof(dark_mode));

  // Every branch turns the new material on first and only then clears the
  // old one. Clearing everything up front left the window without any
  // material for a moment, and Flutter's transparent pixels showed as black.

  // System backdrops (Windows 11) need the frame extended over the whole
  // window, so Flutter's transparent pixels show the material.
  const bool system_mica = effect == "mica" && build >= kBuildWin11;
  const bool system_acrylic =
      effect == "acrylic" && build >= kBuildBackdropType;
  if (system_mica || system_acrylic) {
    MARGINS margins = {-1, -1, -1, -1};
    ::DwmExtendFrameIntoClientArea(window_, &margins);
    COLORREF caption_none = 0xFFFFFFFE;
    ::DwmSetWindowAttribute(window_, kDwmwaCaptionColor, &caption_none,
                            sizeof(caption_none));
    if (build >= kBuildBackdropType) {
      // Mica <-> acrylic: just change the type, no "none" in between.
      int backdrop = system_mica ? kBackdropMica : kBackdropAcrylic;
      ::DwmSetWindowAttribute(window_, kDwmwaSystemBackdropType, &backdrop,
                              sizeof(backdrop));
    } else {
      BOOL mica_on = TRUE;
      ::DwmSetWindowAttribute(window_, kDwmwaMicaEffect, &mica_on,
                              sizeof(mica_on));
    }
    if (!backdrop_theme_refreshed_) {
      // The material only seems to pick up the light/dark setting when that
      // setting changes. The runner had already set the same value when it
      // created the window, so on startup a light window sat on a dark
      // material (it looked dimmed) until the theme was switched to dark and
      // back. Flip it once, the way that switch did.
      BOOL opposite = dark ? FALSE : TRUE;
      ::DwmSetWindowAttribute(window_, kDwmwaUseImmersiveDarkMode, &opposite,
                              sizeof(opposite));
      ::DwmSetWindowAttribute(window_, kDwmwaUseImmersiveDarkMode, &dark_mode,
                              sizeof(dark_mode));
      backdrop_theme_refreshed_ = true;
    }
    system_backdrop_on_ = true;
    ClearAccent();
    return system_mica ? "mica" : "acrylic";
  }

  // Everything else keeps a 1px frame so the DWM window shadow stays.
  MARGINS margins = {0, 0, 1, 0};
  ::DwmExtendFrameIntoClientArea(window_, &margins);

  if (effect == "acrylic" && build >= kBuildWin10Acrylic) {
    // Light tint on top of the blur, 0xAABBGGRR. A new accent replaces the
    // old one directly.
    SetAccent(window_, kAccentAcrylicBlurBehind,
              dark ? 0x33201E1Eu : 0x33F6F4F4u);
    accent_on_ = true;
    ClearSystemBackdrop(build);
    return "acrylic";
  }
  if (effect == "transparent") {
    SetAccent(window_, kAccentTransparentGradient, 0);
    accent_on_ = true;
    ClearSystemBackdrop(build);
    return "transparent";
  }
  // Opaque: Dart has already switched to a solid background before asking.
  ClearAccent();
  ClearSystemBackdrop(build);
  return "none";
}
