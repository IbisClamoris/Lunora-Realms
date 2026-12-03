#include "flutter_window.h"

#include <optional>
#include <string>
#include <variant>

#include <windows.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {
  if (theme_icon_ != nullptr) {
    DestroyIcon(theme_icon_);
    theme_icon_ = nullptr;
  }
}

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
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_icon_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "lunora_realms/window_icon",
          &flutter::StandardMethodCodec::GetInstance());
  window_icon_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        HWND window = GetHandle();
        if (window == nullptr) {
          result->Error("window_unavailable", "The application window is unavailable.");
          return;
        }

        if (call.method_name() == "minimize") {
          ShowWindow(window, SW_MINIMIZE);
          result->Success();
          return;
        }
        if (call.method_name() == "toggleMaximize") {
          ShowWindow(window, IsZoomed(window) ? SW_RESTORE : SW_MAXIMIZE);
          result->Success();
          return;
        }
        if (call.method_name() == "close") {
          PostMessageW(window, WM_CLOSE, 0, 0);
          result->Success();
          return;
        }
        if (call.method_name() == "startDrag") {
          ReleaseCapture();
          SendMessageW(window, WM_NCLBUTTONDOWN, HTCAPTION, 0);
          result->Success();
          return;
        }
        if (call.method_name() != "setWindowIcon") {
          result->NotImplemented();
          return;
        }

        const auto* icon_path =
            std::get_if<std::string>(call.arguments());
        if (icon_path == nullptr || icon_path->empty()) {
          result->Error("invalid_arguments", "Expected a non-empty icon path.");
          return;
        }

        const int path_length = MultiByteToWideChar(
            CP_UTF8, 0, icon_path->c_str(), -1, nullptr, 0);
        if (path_length <= 1) {
          result->Error("invalid_path", "Could not decode the icon path.");
          return;
        }

        std::wstring wide_path(static_cast<size_t>(path_length), L'\0');
        MultiByteToWideChar(CP_UTF8, 0, icon_path->c_str(), -1,
                            wide_path.data(), path_length);

        HICON new_icon = static_cast<HICON>(LoadImageW(
            nullptr, wide_path.c_str(), IMAGE_ICON, 0, 0,
            LR_LOADFROMFILE | LR_DEFAULTSIZE));
        if (new_icon == nullptr) {
          result->Error("icon_load_failed", "Windows could not load the theme icon.");
          return;
        }

        SendMessageW(window, WM_SETICON, ICON_BIG,
                     reinterpret_cast<LPARAM>(new_icon));
        SendMessageW(window, WM_SETICON, ICON_SMALL,
                     reinterpret_cast<LPARAM>(new_icon));

        if (theme_icon_ != nullptr) {
          DestroyIcon(theme_icon_);
        }
        theme_icon_ = new_icon;
        result->Success(flutter::EncodableValue(true));
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });
  flutter_controller_->ForceRedraw();
  return true;
}

void FlutterWindow::OnDestroy() {
  window_icon_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }
  Win32Window::OnDestroy();
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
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
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
