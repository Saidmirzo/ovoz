#include "desktop_channel.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <vector>

DesktopChannel* DesktopChannel::instance_ = nullptr;
HWND DesktopChannel::last_other_ = nullptr;

namespace {

const flutter::EncodableValue* Arg(const flutter::EncodableValue* args, const char* key) {
  const auto* map = std::get_if<flutter::EncodableMap>(args);
  if (!map) return nullptr;
  auto it = map->find(flutter::EncodableValue(key));
  return it == map->end() ? nullptr : &it->second;
}

bool BoolArg(const flutter::EncodableValue* args, const char* key, bool fallback) {
  const auto* v = Arg(args, key);
  if (!v) return fallback;
  if (const auto* b = std::get_if<bool>(v)) return *b;
  return fallback;
}

void Key(std::vector<INPUT>& inputs, WORD vk, bool up) {
  INPUT in = {};
  in.type = INPUT_KEYBOARD;
  in.ki.wVk = vk;
  in.ki.dwFlags = up ? KEYEVENTF_KEYUP : 0;
  inputs.push_back(in);
}

}  // namespace

DesktopChannel::DesktopChannel(flutter::BinaryMessenger* messenger, HWND window) : window_(window) {
  instance_ = this;
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "uz.ovoz/desktop", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) { Handle(call, std::move(result)); });
  HWND fg = GetForegroundWindow();
  if (fg && !IsOwn(fg)) last_other_ = fg;
  hook_ = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, OnForeground, 0, 0,
                          WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);
}

DesktopChannel::~DesktopChannel() {
  if (hook_) UnhookWinEvent(hook_);
  instance_ = nullptr;
}

bool DesktopChannel::IsOwn(HWND hwnd) const {
  if (!hwnd) return false;
  DWORD pid = 0;
  GetWindowThreadProcessId(hwnd, &pid);
  return pid == GetCurrentProcessId();
}

void CALLBACK DesktopChannel::OnForeground(HWINEVENTHOOK, DWORD, HWND hwnd, LONG, LONG, DWORD, DWORD) {
  if (instance_ && hwnd && !instance_->IsOwn(hwnd)) last_other_ = hwnd;
}

void DesktopChannel::Handle(const flutter::MethodCall<flutter::EncodableValue>& call,
                            std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& m = call.method_name();
  const flutter::EncodableValue* args = call.arguments();

  if (m == "captureTarget") {
    HWND fg = GetForegroundWindow();
    target_ = (fg && !IsOwn(fg)) ? fg : last_other_;
    if (target_ && !IsWindow(target_)) target_ = nullptr;
    result->Success(flutter::EncodableValue(target_ != nullptr));
  } else if (m == "caretRect") {
    HWND t = target_ ? target_ : GetForegroundWindow();
    GUITHREADINFO gti = {};
    gti.cbSize = sizeof(gti);
    DWORD tid = t ? GetWindowThreadProcessId(t, nullptr) : 0;
    if (tid && GetGUIThreadInfo(tid, &gti) && gti.hwndCaret) {
      POINT pt = {gti.rcCaret.left, gti.rcCaret.top};
      ClientToScreen(gti.hwndCaret, &pt);
      flutter::EncodableMap r = {
          {flutter::EncodableValue("x"), flutter::EncodableValue(static_cast<double>(pt.x))},
          {flutter::EncodableValue("y"), flutter::EncodableValue(static_cast<double>(pt.y))},
          {flutter::EncodableValue("w"), flutter::EncodableValue(2.0)},
          {flutter::EncodableValue("h"),
           flutter::EncodableValue(static_cast<double>(gti.rcCaret.bottom - gti.rcCaret.top))},
          {flutter::EncodableValue("kind"), flutter::EncodableValue("caret")},
          {flutter::EncodableValue("physical"), flutter::EncodableValue(true)},
      };
      result->Success(flutter::EncodableValue(r));
    } else {
      result->Success();
    }
  } else if (m == "paste") {
    HWND t = target_ ? target_ : last_other_;
    if (t && IsWindow(t) && GetForegroundWindow() != t) {
      DWORD fg_thread = GetWindowThreadProcessId(GetForegroundWindow(), nullptr);
      DWORD me = GetCurrentThreadId();
      AttachThreadInput(me, fg_thread, TRUE);
      SetForegroundWindow(t);
      AttachThreadInput(me, fg_thread, FALSE);
      Sleep(120);
    }
    std::vector<INPUT> inputs;
    Key(inputs, VK_CONTROL, false);
    Key(inputs, 'V', false);
    Key(inputs, 'V', true);
    Key(inputs, VK_CONTROL, true);
    UINT sent = SendInput(static_cast<UINT>(inputs.size()), inputs.data(), sizeof(INPUT));
    result->Success(flutter::EncodableValue(sent == inputs.size()));
  } else if (m == "isTrusted") {
    result->Success(flutter::EncodableValue(true));
  } else if (m == "openAccessibilitySettings" || m == "setDockIcon") {
    result->Success();
  } else if (m == "showInactive") {
    ShowWindow(window_, SW_SHOWNOACTIVATE);
    LONG_PTR ex = GetWindowLongPtr(window_, GWL_EXSTYLE);
    HWND after = (ex & WS_EX_TOPMOST) ? HWND_TOPMOST : HWND_TOP;
    SetWindowPos(window_, after, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
    result->Success();
  } else if (m == "activate") {
    ShowWindow(window_, SW_SHOW);
    SetForegroundWindow(window_);
    result->Success();
  } else if (m == "setOverlay") {
    bool on = BoolArg(args, "on", false);
    LONG_PTR ex = GetWindowLongPtr(window_, GWL_EXSTYLE);
    if (on) {
      // Clicking the floating button must not steal focus from the app being typed in.
      ex |= WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW;
      ex &= ~WS_EX_APPWINDOW;
    } else {
      ex &= ~(WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW);
      ex |= WS_EX_APPWINDOW;
    }
    SetWindowLongPtr(window_, GWL_EXSTYLE, ex);
    SetWindowPos(window_, on ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_FRAMECHANGED);
    result->Success();
  } else {
    result->NotImplemented();
  }
}
