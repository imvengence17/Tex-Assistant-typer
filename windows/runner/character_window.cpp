#include "character_window.h"

#include <gdiplus.h>
#include <windowsx.h>

#include <algorithm>
#include <cmath>

namespace {
constexpr wchar_t kCharacterClassName[] = L"VOXPILOT_CHARACTER_OVERLAY";
constexpr UINT_PTR kAnimTimerId = 1;
constexpr double kPi = 3.14159265358979323846;

std::wstring Utf8ToWide(const std::string& str) {
  if (str.empty()) return L"";
  const int needed = MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, nullptr, 0);
  if (needed <= 0) return L"";
  std::wstring out(needed - 1, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, str.c_str(), -1, out.data(), needed);
  return out;
}
}  // namespace

CharacterOverlayWindow::CharacterOverlayWindow() {
  Gdiplus::GdiplusStartupInput startup_input;
  Gdiplus::GdiplusStartup(&gdiplus_token_, &startup_input, nullptr);
}

CharacterOverlayWindow::~CharacterOverlayWindow() {
  Destroy();
  if (gdiplus_token_ != 0) {
    Gdiplus::GdiplusShutdown(gdiplus_token_);
    gdiplus_token_ = 0;
  }
}

void CharacterOverlayWindow::SetCallbacks(
    std::function<void()> on_click,
    std::function<void()> on_double_click,
    std::function<void()> on_hover,
    std::function<void(int)> on_resize) {
  on_click_ = std::move(on_click);
  on_double_click_ = std::move(on_double_click);
  on_hover_ = std::move(on_hover);
  on_resize_ = std::move(on_resize);
}

void CharacterOverlayWindow::EnsureCreated() {
  if (hwnd_ != nullptr) return;

  WNDCLASSEXW wc = {};
  wc.cbSize = sizeof(WNDCLASSEXW);
  wc.style = CS_DBLCLKS;
  wc.lpfnWndProc = CharacterOverlayWindow::WndProc;
  wc.hInstance = GetModuleHandle(nullptr);
  wc.lpszClassName = kCharacterClassName;
  wc.hCursor = LoadCursor(nullptr, IDC_HAND);
  RegisterClassExW(&wc);

  const int work_right = GetSystemMetrics(SM_CXSCREEN);
  const int work_bottom = GetSystemMetrics(SM_CYSCREEN);
  const int canvas = size_ + 36;
  const int start_x = work_right - canvas - 32;
  const int start_y = work_bottom - canvas - 90;

  const DWORD ex_style =
      WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE |
      (always_on_top_ ? WS_EX_TOPMOST : 0);

  hwnd_ = CreateWindowExW(ex_style, kCharacterClassName, L"VoxPilot Companion",
                          WS_POPUP, start_x, start_y, canvas, canvas, nullptr,
                          nullptr, GetModuleHandle(nullptr), this);
}

void CharacterOverlayWindow::Configure(bool visible,
                                       int size,
                                       bool always_on_top,
                                       bool floating_animation,
                                       double animation_speed,
                                       const std::string& state,
                                       const std::string& image_path,
                                       bool show_offline_indicator,
                                       bool is_offline,
                                       bool is_speaking,
                                       double speech_level) {
  size_ = std::clamp(size, 64, 240);
  always_on_top_ = always_on_top;
  floating_animation_ = floating_animation;
  animation_speed_ = animation_speed;
  state_ = state;
  show_offline_indicator_ = show_offline_indicator;
  is_offline_ = is_offline;
  is_speaking_ = is_speaking;
  speech_level_ = std::clamp(speech_level, 0.0, 1.0);

  if (!visible) {
    visible_ = false;
    if (hwnd_ != nullptr) {
      KillTimer(hwnd_, kAnimTimerId);
      ShowWindow(hwnd_, SW_HIDE);
    }
    return;
  }

  EnsureCreated();
  visible_ = true;
  LoadImageFromPath(image_path);

  if (hwnd_ != nullptr) {
    const int canvas = size_ + 36;
    SetWindowPos(hwnd_, always_on_top_ ? HWND_TOPMOST : HWND_NOTOPMOST, 0, 0,
                 canvas, canvas, SWP_NOMOVE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
    UpdateTimer();
    RenderFrame();
  }
}

void CharacterOverlayWindow::LoadImageFromPath(const std::string& utf8_path) {
  if (utf8_path == loaded_image_path_) return;
  loaded_image_path_ = utf8_path;
  image_.reset();
  if (utf8_path.empty()) return;

  const std::wstring wide = Utf8ToWide(utf8_path);
  if (wide.empty()) return;
  auto loaded = std::make_unique<Gdiplus::Image>(wide.c_str());
  if (loaded->GetLastStatus() == Gdiplus::Ok) {
    image_ = std::move(loaded);
  }
}

void CharacterOverlayWindow::UpdateTimer() {
  if (hwnd_ == nullptr) return;
  KillTimer(hwnd_, kAnimTimerId);
  if (visible_ && (animation_speed_ > 0.0 || is_speaking_)) {
    SetTimer(hwnd_, kAnimTimerId, 33, nullptr);
  }
}

void CharacterOverlayWindow::TriggerJiggle(double strength) {
  if (animation_speed_ <= 0.0) return;
  jiggle_t_ = 0.0;
  jiggle_amp_ = std::clamp(strength, 0.3, 1.5);
}

void CharacterOverlayWindow::RenderFrame() {
  if (hwnd_ == nullptr || !visible_) return;

  const int canvas_w = size_ + 36;
  const int canvas_h = size_ + 36;

  HDC screen_dc = GetDC(nullptr);
  HDC mem_dc = CreateCompatibleDC(screen_dc);

  BITMAPINFO bmi = {};
  bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bmi.bmiHeader.biWidth = canvas_w;
  bmi.bmiHeader.biHeight = -canvas_h;
  bmi.bmiHeader.biPlanes = 1;
  bmi.bmiHeader.biBitCount = 32;
  bmi.bmiHeader.biCompression = BI_RGB;

  void* bits = nullptr;
  HBITMAP dib = CreateDIBSection(screen_dc, &bmi, DIB_RGB_COLORS, &bits, nullptr, 0);
  HGDIOBJ old_bmp = SelectObject(mem_dc, dib);

  {
    Gdiplus::Graphics g(mem_dc);
    g.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
    g.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBicubic);
    g.Clear(Gdiplus::Color(0, 0, 0, 0));

    const float bob_y = (floating_animation_ && animation_speed_ > 0.0)
                            ? static_cast<float>(std::sin(phase_) * 4.5)
                            : 0.0f;

    const double decay = std::exp(-5.0 * jiggle_t_);
    const double jiggle_wave =
        (jiggle_t_ < 1.0)
            ? std::sin(jiggle_t_ * kPi * 4.5) * decay * jiggle_amp_
            : 0.0;

    float scale_x = 1.0f + static_cast<float>(jiggle_wave * 0.08);
    float scale_y = 1.0f - static_cast<float>(jiggle_wave * 0.07);
    float rot_deg = static_cast<float>(drag_tilt_ * 14.0 + jiggle_wave * 8.0);
    float offset_x = 0.0f;
    float offset_y = bob_y;

    if (is_hovering_) {
      rot_deg += static_cast<float>(hover_x_ * 7.5);
      offset_x += static_cast<float>(hover_x_ * 4.0);
      offset_y += static_cast<float>(hover_y_ * 3.0);
    }

    if (is_speaking_) {
      scale_x += static_cast<float>(speech_level_ * 0.07);
      scale_y += static_cast<float>(speech_level_ * 0.09);
      offset_y -= static_cast<float>(speech_level_ * 5.0);
      rot_deg += static_cast<float>(std::sin(phase_ * 3.0) * speech_level_ * 2.5);
    } else if (animation_speed_ > 0.0) {
      if (state_ == "listening") {
        const float p =
            static_cast<float>(std::abs(std::sin(phase_ * 2.0)) * 0.06);
        scale_x += p;
        scale_y += p;
      } else if (state_ == "thinking" || state_ == "processing") {
        rot_deg += static_cast<float>(std::sin(phase_) * 3.0);
      } else if (state_ == "answering") {
        const float p =
            static_cast<float>(std::abs(std::sin(phase_ * 2.0)) * 0.05);
        scale_x += p;
        scale_y += p;
      } else if (state_ == "error") {
        rot_deg += static_cast<float>(std::sin(phase_ * 4.0) * 3.5);
      }
    }

    Gdiplus::Color ring_color(0, 0, 0, 0);
    if (state_ == "listening") {
      ring_color = Gdiplus::Color(255, 239, 68, 68);
    } else if (state_ == "processing" || state_ == "thinking") {
      ring_color = Gdiplus::Color(255, 79, 140, 255);
    } else if (state_ == "answering" || is_speaking_) {
      ring_color = Gdiplus::Color(255, 34, 197, 94);
    } else if (state_ == "error") {
      ring_color = Gdiplus::Color(255, 239, 68, 68);
    } else if (state_ == "offline") {
      ring_color = Gdiplus::Color(255, 245, 158, 11);
    }

    const float cx = static_cast<float>(canvas_w) / 2.0f + offset_x;
    const float cy = static_cast<float>(canvas_h) / 2.0f + offset_y;

    if (is_speaking_) {
      const float aura_size =
          static_cast<float>(size_) *
          (0.82f + static_cast<float>(speech_level_) * 0.14f);
      const BYTE alpha =
          static_cast<BYTE>(55 + static_cast<int>(speech_level_ * 90.0));
      Gdiplus::SolidBrush aura_brush(Gdiplus::Color(alpha, 79, 140, 255));
      g.FillEllipse(&aura_brush, cx - aura_size / 2.0f, cy - aura_size / 2.0f,
                    aura_size, aura_size);
    }

    Gdiplus::Matrix matrix;
    matrix.Translate(cx, cy);
    matrix.Rotate(rot_deg);
    matrix.Scale(scale_x, scale_y);
    g.SetTransform(&matrix);

    const float half = static_cast<float>(size_) / 2.0f;
    if (image_) {
      g.DrawImage(image_.get(), -half, -half, static_cast<float>(size_),
                  static_cast<float>(size_));
    } else {
      const float orb_size = static_cast<float>(size_) * 0.78f;
      const float orb_half = orb_size / 2.0f;
      Gdiplus::SolidBrush bg_brush(Gdiplus::Color(235, 27, 36, 52));
      g.FillEllipse(&bg_brush, -orb_half, -orb_half, orb_size, orb_size);

      Gdiplus::Color border_color = ring_color.GetAlpha() > 0
                                        ? ring_color
                                        : Gdiplus::Color(210, 79, 140, 255);
      Gdiplus::Pen border_pen(border_color, 3.0f);
      g.DrawEllipse(&border_pen, -orb_half, -orb_half, orb_size, orb_size);
    }

    g.ResetTransform();

    if (ring_color.GetAlpha() > 0 && state_ != "offline") {
      Gdiplus::SolidBrush badge_brush(ring_color);
      Gdiplus::Pen badge_outline(Gdiplus::Color(255, 11, 15, 23), 2.0f);
      const float bx = static_cast<float>(canvas_w) - 26.0f;
      const float by = static_cast<float>(canvas_h) - 26.0f + bob_y;
      g.FillEllipse(&badge_brush, bx, by, 14.0f, 14.0f);
      g.DrawEllipse(&badge_outline, bx, by, 14.0f, 14.0f);
    }

    if (show_offline_indicator_ && is_offline_) {
      Gdiplus::SolidBrush off_brush(Gdiplus::Color(255, 245, 158, 11));
      Gdiplus::Pen off_outline(Gdiplus::Color(255, 11, 15, 23), 2.0f);
      const float ox = 12.0f;
      const float oy = static_cast<float>(canvas_h) - 26.0f + bob_y;
      g.FillEllipse(&off_brush, ox, oy, 12.0f, 12.0f);
      g.DrawEllipse(&off_outline, ox, oy, 12.0f, 12.0f);
    }

    if (state_ == "listening") {
      const float pulse_alpha =
          185.0f + 70.0f * static_cast<float>(std::sin(phase_ * 4.5));
      Gdiplus::SolidBrush rec_bg(Gdiplus::Color(
          static_cast<BYTE>(std::clamp(pulse_alpha, 120.0f, 255.0f)), 220, 38,
          38));
      Gdiplus::Pen rec_border(Gdiplus::Color(255, 255, 255, 255), 1.5f);
      const float pill_w = 42.0f;
      const float pill_h = 18.0f;
      const float px = static_cast<float>(canvas_w) - pill_w - 8.0f;
      const float py = 8.0f + bob_y;
      g.FillRectangle(&rec_bg, px, py, pill_w, pill_h);
      g.DrawRectangle(&rec_border, px, py, pill_w, pill_h);

      Gdiplus::FontFamily font_family(L"Segoe UI");
      Gdiplus::Font rec_font(&font_family, 9.5f, Gdiplus::FontStyleBold,
                             Gdiplus::UnitPoint);
      Gdiplus::SolidBrush text_brush(Gdiplus::Color(255, 255, 255, 255));
      Gdiplus::StringFormat fmt;
      fmt.SetAlignment(Gdiplus::StringAlignmentCenter);
      fmt.SetLineAlignment(Gdiplus::StringAlignmentCenter);
      Gdiplus::RectF rect(px, py, pill_w, pill_h);
      g.DrawString(L"REC", -1, &rec_font, rect, &fmt, &text_brush);
    }
  }

  POINT src_pt = {0, 0};
  SIZE wnd_size = {canvas_w, canvas_h};
  BLENDFUNCTION blend = {};
  blend.BlendOp = AC_SRC_OVER;
  blend.SourceConstantAlpha = 255;
  blend.AlphaFormat = AC_SRC_ALPHA;

  UpdateLayeredWindow(hwnd_, screen_dc, nullptr, &wnd_size, mem_dc, &src_pt, 0,
                      &blend, ULW_ALPHA);

  SelectObject(mem_dc, old_bmp);
  DeleteObject(dib);
  DeleteDC(mem_dc);
  ReleaseDC(nullptr, screen_dc);
}

void CharacterOverlayWindow::Destroy() {
  if (hwnd_ != nullptr) {
    KillTimer(hwnd_, kAnimTimerId);
    DestroyWindow(hwnd_);
    hwnd_ = nullptr;
  }
  image_.reset();
}

LRESULT CALLBACK CharacterOverlayWindow::WndProc(HWND hwnd,
                                                 UINT message,
                                                 WPARAM wparam,
                                                 LPARAM lparam) {
  CharacterOverlayWindow* self = nullptr;
  if (message == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lparam);
    self = static_cast<CharacterOverlayWindow*>(cs->lpCreateParams);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(self));
  } else {
    self = reinterpret_cast<CharacterOverlayWindow*>(
        GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  }
  if (self != nullptr) {
    return self->HandleMessage(hwnd, message, wparam, lparam);
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

LRESULT CharacterOverlayWindow::HandleMessage(HWND hwnd,
                                              UINT message,
                                              WPARAM wparam,
                                              LPARAM lparam) {
  switch (message) {
    case WM_TIMER:
      if (wparam == kAnimTimerId) {
        const double speed = animation_speed_ > 0.0 ? animation_speed_ : 1.0;
        phase_ += 0.08 * speed;
        if (phase_ > 2.0 * kPi) phase_ -= 2.0 * kPi;
        if (jiggle_t_ < 1.0) {
          jiggle_t_ = std::min(1.0, jiggle_t_ + 0.065);
        }
        RenderFrame();
      }
      return 0;

    case WM_MOUSEMOVE: {
      if (!tracking_mouse_) {
        TRACKMOUSEEVENT tme = {};
        tme.cbSize = sizeof(TRACKMOUSEEVENT);
        tme.dwFlags = TME_LEAVE;
        tme.hwndTrack = hwnd;
        TrackMouseEvent(&tme);
        tracking_mouse_ = true;
        is_hovering_ = true;
        TriggerJiggle(0.75);
        if (on_hover_) on_hover_();
      }

      if (dragging_) {
        POINT cur = {};
        GetCursorPos(&cur);
        const int dx = cur.x - drag_start_cursor_.x;
        const int dy = cur.y - drag_start_cursor_.y;
        const int step_dx = dx - last_drag_dx_;
        last_drag_dx_ = dx;
        drag_tilt_ = std::clamp(step_dx * 0.04, -1.0, 1.0);
        if (std::abs(dx) > 4 || std::abs(dy) > 4) {
          moved_during_drag_ = true;
        }
        if (moved_during_drag_) {
          SetWindowPos(hwnd, nullptr, drag_start_window_.x + dx,
                       drag_start_window_.y + dy, 0, 0,
                       SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
        }
      } else {
        const float canvas = static_cast<float>(size_ + 36);
        const double nx = std::clamp(
            (static_cast<double>(GET_X_LPARAM(lparam)) / canvas) * 2.0 - 1.0,
            -1.0, 1.0);
        const double ny = std::clamp(
            (static_cast<double>(GET_Y_LPARAM(lparam)) / canvas) * 2.0 - 1.0,
            -1.0, 1.0);
        if (std::abs(nx - hover_x_) > 0.35) {
          TriggerJiggle(0.6);
        }
        hover_x_ = nx;
        hover_y_ = ny;
      }
      return 0;
    }

    case WM_MOUSELEAVE:
      tracking_mouse_ = false;
      is_hovering_ = false;
      hover_x_ = 0.0;
      hover_y_ = 0.0;
      RenderFrame();
      return 0;

    case WM_MOUSEWHEEL: {
      const short delta = GET_WHEEL_DELTA_WPARAM(wparam);
      const int next_size = std::clamp(size_ + (delta > 0 ? 8 : -8), 64, 240);
      if (next_size != size_) {
        TriggerJiggle(0.45);
        if (on_resize_) on_resize_(next_size);
      }
      return 0;
    }

    case WM_LBUTTONDBLCLK:
      TriggerJiggle(1.3);
      if (on_double_click_) {
        on_double_click_();
      }
      return 0;

    case WM_LBUTTONDOWN: {
      dragging_ = true;
      moved_during_drag_ = false;
      last_drag_dx_ = 0;
      GetCursorPos(&drag_start_cursor_);
      RECT rect = {};
      GetWindowRect(hwnd, &rect);
      drag_start_window_.x = rect.left;
      drag_start_window_.y = rect.top;
      SetCapture(hwnd);
      return 0;
    }

    case WM_LBUTTONUP:
      if (dragging_) {
        dragging_ = false;
        drag_tilt_ = 0.0;
        ReleaseCapture();
        TriggerJiggle(1.0);
        if (!moved_during_drag_ && on_click_) {
          on_click_();
        }
      }
      return 0;

    case WM_RBUTTONUP:
      TriggerJiggle(1.1);
      if (on_double_click_) {
        on_double_click_();
      }
      return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}
