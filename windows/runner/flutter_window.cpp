#include "flutter_window.h"

#include <shellapi.h>

#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {
constexpr int kVoiceTypingHotkeyId = 1001;

std::wstring Utf8ToWideString(const std::string& str) {
  if (str.empty()) return L"";
  const int needed = MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, nullptr, 0);
  if (needed <= 0) return L"";
  std::wstring out(needed - 1, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, out.data(), needed);
  return out;
}

bool TypeTextViaSendInput(const std::string& utf8_text,
                          HWND main_hwnd,
                          HWND character_hwnd,
                          HWND fallback_external_hwnd) {
  const std::wstring wide = Utf8ToWideString(utf8_text);
  if (wide.empty()) return false;

  HWND fg = GetForegroundWindow();
  if ((fg == main_hwnd || fg == character_hwnd || fg == nullptr) &&
      fallback_external_hwnd != nullptr && IsWindow(fallback_external_hwnd)) {
    if (IsIconic(fallback_external_hwnd)) {
      ShowWindow(fallback_external_hwnd, SW_RESTORE);
    }
    SetForegroundWindow(fallback_external_hwnd);
    Sleep(45);
  }

  std::vector<INPUT> inputs;
  inputs.reserve(wide.size() * 2);
  for (wchar_t ch : wide) {
    if (ch == L'\r') continue;
    if (ch == L'\n') {
      // Use Shift+Enter so chat apps (WhatsApp, Discord) insert a newline
      // instead of prematurely sending the message.
      INPUT shift_down = {};
      shift_down.type = INPUT_KEYBOARD;
      shift_down.ki.wVk = VK_SHIFT;

      INPUT enter_down = {};
      enter_down.type = INPUT_KEYBOARD;
      enter_down.ki.wVk = VK_RETURN;

      INPUT enter_up = enter_down;
      enter_up.ki.dwFlags = KEYEVENTF_KEYUP;

      INPUT shift_up = shift_down;
      shift_up.ki.dwFlags = KEYEVENTF_KEYUP;

      inputs.push_back(shift_down);
      inputs.push_back(enter_down);
      inputs.push_back(enter_up);
      inputs.push_back(shift_up);
      continue;
    }

    INPUT down = {};
    down.type = INPUT_KEYBOARD;
    down.ki.wScan = static_cast<WORD>(ch);
    down.ki.dwFlags = KEYEVENTF_UNICODE;

    INPUT up = down;
    up.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;

    inputs.push_back(down);
    inputs.push_back(up);
  }

  if (inputs.empty()) return false;
  const UINT sent =
      SendInput(static_cast<UINT>(inputs.size()), inputs.data(), sizeof(INPUT));
  return sent == inputs.size();
}
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupPlatformChannel();
  SetupCharacterChannel();
  RegisterHotKey(GetHandle(), kVoiceTypingHotkeyId,
                 MOD_CONTROL | MOD_SHIFT | MOD_NOREPEAT, VK_SPACE);
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetupPlatformChannel() {
  platform_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "com.voxpilot/platform",
          &flutter::StandardMethodCodec::GetInstance());

  platform_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());

        if (call.method_name() == "launchAllowlistedApp") {
          if (!args) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto it = args->find(flutter::EncodableValue("appId"));
          if (it == args->end()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto* app_id = std::get_if<std::string>(&it->second);
          if (!app_id) {
            result->Success(flutter::EncodableValue(false));
            return;
          }

          LPCWSTR executable = nullptr;
          if (*app_id == "notepad") {
            executable = L"notepad.exe";
          } else if (*app_id == "calculator") {
            executable = L"calc.exe";
          } else if (*app_id == "chrome") {
            executable = L"chrome.exe";
          }

          if (executable == nullptr) {
            result->Success(flutter::EncodableValue(false));
            return;
          }

          const INT_PTR launch_rc = reinterpret_cast<INT_PTR>(ShellExecuteW(
              nullptr, L"open", executable, nullptr, nullptr, SW_SHOWNORMAL));
          result->Success(flutter::EncodableValue(launch_rc > 32));
          return;
        }

        if (call.method_name() == "setAlwaysOnTop") {
          bool enabled = false;
          if (args) {
            const auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<bool>(&it->second)) {
                enabled = *val;
              }
            }
          }
          const HWND hwnd = GetHandle();
          if (hwnd != nullptr) {
            SetWindowPos(hwnd, enabled ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0,
                         0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Success(flutter::EncodableValue(false));
          }
          return;
        }

        if (call.method_name() == "setCompactMode") {
          bool compact = false;
          if (args) {
            const auto it = args->find(flutter::EncodableValue("compact"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<bool>(&it->second)) {
                compact = *val;
              }
            }
          }
          const HWND hwnd = GetHandle();
          if (hwnd != nullptr) {
            const int width = compact ? 460 : 1040;
            const int height = compact ? 680 : 740;
            SetWindowPos(hwnd, nullptr, 0, 0, width, height,
                         SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Success(flutter::EncodableValue(false));
          }
          return;
        }

        if (call.method_name() == "insertTextToActiveApp") {
          if (!args) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto it = args->find(flutter::EncodableValue("text"));
          if (it == args->end()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const auto* text = std::get_if<std::string>(&it->second);
          if (!text || text->empty()) {
            result->Success(flutter::EncodableValue(false));
            return;
          }
          const HWND char_hwnd =
              character_window_ ? character_window_->hwnd() : nullptr;
          const bool typed = TypeTextViaSendInput(
              *text, GetHandle(), char_hwnd, last_external_hwnd_);
          result->Success(flutter::EncodableValue(typed));
          return;
        }

        result->NotImplemented();
      });
}

void FlutterWindow::CaptureExternalForegroundWindow() {
  const HWND fg = GetForegroundWindow();
  const HWND main_hwnd = GetHandle();
  const HWND char_hwnd =
      character_window_ ? character_window_->hwnd() : nullptr;
  if (fg != nullptr && fg != main_hwnd && fg != char_hwnd && IsWindow(fg)) {
    last_external_hwnd_ = fg;
  }
}

void FlutterWindow::SetupCharacterChannel() {
  character_window_ = std::make_unique<CharacterOverlayWindow>();
  character_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "com.voxpilot/character",
          &flutter::StandardMethodCodec::GetInstance());

  character_window_->SetCallbacks(
      [this]() {
        CaptureExternalForegroundWindow();
        const HWND main_hwnd = GetHandle();
        if (main_hwnd != nullptr) {
          if (IsIconic(main_hwnd)) {
            ShowWindow(main_hwnd, SW_RESTORE);
          } else {
            ShowWindow(main_hwnd, SW_SHOW);
          }
          SetForegroundWindow(main_hwnd);
        }
        if (character_channel_) {
          character_channel_->InvokeMethod("onCharacterClicked", nullptr);
        }
      },
      [this]() {
        CaptureExternalForegroundWindow();
        if (character_channel_) {
          character_channel_->InvokeMethod("onCharacterToggleMic", nullptr);
        }
      },
      [this]() {
        if (character_channel_) {
          character_channel_->InvokeMethod("onCharacterHover", nullptr);
        }
      },
      [this](int new_size) {
        if (character_channel_) {
          character_channel_->InvokeMethod(
              "onCharacterResized",
              std::make_unique<flutter::EncodableValue>(new_size));
        }
      });

  character_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "updateCharacterWindow") {
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (!args || !character_window_) {
            result->Success(flutter::EncodableValue(false));
            return;
          }

          auto get_bool = [&](const char* key, bool fallback) {
            const auto it = args->find(flutter::EncodableValue(key));
            if (it != args->end()) {
              if (const auto* val = std::get_if<bool>(&it->second)) return *val;
            }
            return fallback;
          };
          auto get_int = [&](const char* key, int fallback) {
            const auto it = args->find(flutter::EncodableValue(key));
            if (it != args->end()) {
              if (const auto* val = std::get_if<int>(&it->second)) return *val;
            }
            return fallback;
          };
          auto get_double = [&](const char* key, double fallback) {
            const auto it = args->find(flutter::EncodableValue(key));
            if (it != args->end()) {
              if (const auto* val = std::get_if<double>(&it->second)) {
                return *val;
              }
            }
            return fallback;
          };
          auto get_string = [&](const char* key, const std::string& fallback) {
            const auto it = args->find(flutter::EncodableValue(key));
            if (it != args->end()) {
              if (const auto* val = std::get_if<std::string>(&it->second)) {
                return *val;
              }
            }
            return fallback;
          };

          character_window_->Configure(
              get_bool("visible", false), get_int("size", 112),
              get_bool("alwaysOnTop", true),
              get_bool("floatingAnimation", true),
              get_double("animationSpeed", 1.0), get_string("state", "idle"),
              get_string("imagePath", ""),
              get_bool("showOfflineIndicator", true),
              get_bool("isOffline", false), get_bool("isSpeaking", false),
              get_double("speechLevel", 0.0));

          result->Success(flutter::EncodableValue(true));
          return;
        }

        result->NotImplemented();
      });
}

void FlutterWindow::OnDestroy() {
  if (GetHandle() != nullptr) {
    UnregisterHotKey(GetHandle(), kVoiceTypingHotkeyId);
  }
  if (character_window_) {
    character_window_->Destroy();
    character_window_.reset();
  }
  character_channel_.reset();
  platform_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_HOTKEY:
      if (wparam == kVoiceTypingHotkeyId) {
        CaptureExternalForegroundWindow();
        if (character_channel_) {
          character_channel_->InvokeMethod("onCharacterToggleMic", nullptr);
        }
        return 0;
      }
      break;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
