#ifndef RUNNER_CHARACTER_WINDOW_H_
#define RUNNER_CHARACTER_WINDOW_H_

#include <windows.h>

#include <functional>
#include <memory>
#include <string>

namespace Gdiplus {
class Image;
}

// Native transparent, per-pixel alpha Win32 floating character window with
// hover jiggle, drag tilt, scroll resize, and audio-synced animation.
class CharacterOverlayWindow {
 public:
  CharacterOverlayWindow();
  ~CharacterOverlayWindow();

  void SetCallbacks(std::function<void()> on_click,
                    std::function<void()> on_double_click,
                    std::function<void()> on_hover,
                    std::function<void(int)> on_resize);

  void Configure(bool visible,
                 int size,
                 bool always_on_top,
                 bool floating_animation,
                 double animation_speed,
                 const std::string& state,
                 const std::string& image_path,
                 bool show_offline_indicator,
                 bool is_offline,
                 bool is_speaking,
                 double speech_level);

  void Destroy();
  HWND hwnd() const { return hwnd_; }

 private:
  static LRESULT CALLBACK WndProc(HWND hwnd,
                                  UINT message,
                                  WPARAM wparam,
                                  LPARAM lparam);
  LRESULT HandleMessage(HWND hwnd,
                        UINT message,
                        WPARAM wparam,
                        LPARAM lparam);

  void EnsureCreated();
  void UpdateTimer();
  void TriggerJiggle(double strength);
  void RenderFrame();
  void LoadImageFromPath(const std::string& utf8_path);

  HWND hwnd_ = nullptr;
  ULONG_PTR gdiplus_token_ = 0;
  std::unique_ptr<Gdiplus::Image> image_;
  std::string loaded_image_path_;

  bool visible_ = false;
  int size_ = 112;
  bool always_on_top_ = true;
  bool floating_animation_ = true;
  double animation_speed_ = 1.0;
  std::string state_ = "idle";
  bool show_offline_indicator_ = true;
  bool is_offline_ = false;
  bool is_speaking_ = false;
  double speech_level_ = 0.0;

  double phase_ = 0.0;
  double jiggle_t_ = 1.0;
  double jiggle_amp_ = 0.0;
  double hover_x_ = 0.0;
  double hover_y_ = 0.0;
  bool is_hovering_ = false;
  bool tracking_mouse_ = false;
  double drag_tilt_ = 0.0;

  bool dragging_ = false;
  bool moved_during_drag_ = false;
  POINT drag_start_cursor_ = {0, 0};
  POINT drag_start_window_ = {0, 0};
  int last_drag_dx_ = 0;

  std::function<void()> on_click_;
  std::function<void()> on_double_click_;
  std::function<void()> on_hover_;
  std::function<void(int)> on_resize_;
};

#endif  // RUNNER_CHARACTER_WINDOW_H_
