# VoxPilot — Cross-Platform Offline-First AI Voice Assistant

VoxPilot is a local-first, cross-platform voice-powered AI assistant built with **Flutter** and **Dart** for **Windows**, **Android**, and **iOS** (unsigned iOS source ready for macOS/Xcode signing).

---

## Key Capabilities

- **Local Audio Capture**: 16 kHz mono WAV recording with live amplitude meter, pause/resume/stop, and cross-platform microphone permissions.
- **Offline Speech Recognition (`whisper_ggml`)**: Local `whisper.cpp` transcription with automatic platform tiers (`tiny.en` on mobile, `base.en` on desktop, `small.en` optional) and non-destructive **Raw Transcript (Preserved)** + **Editable Output**.
- **Local AI Text Processing (`llamadart` / `llama.cpp` GGUF)**:
  - Automatic model tiers: `Qwen 2.5 1.5B` (Small), `Llama 3.2 3B` (Medium), `Qwen 2.5 7B` (Large)
  - Meaning-preserving **Grammar/Spelling Correction**, **Rewriting** (`Professional`, `Casual`, `Concise`, `Expanded`), **Summarization**, and **Local Q&A (`Ask AI`)** in a streaming **AI Preview**.
- **Validated Command Router**: Supports `dictation`, `correction`, `rewrite`, `localQuestion`, `summary`, `openApp` (strict allowlist), `browserSearch` (online), `youtubeSearch` (online), `shareText`, and safe `unsupported` fallback with confirmation dialogs.
- **Privacy & Storage**:
  - `Offline-Only Mode` enabled by default
  - Local-first **SQLite** database (`sqflite` / `sqflite_common_ffi`) for settings and opt-in text history (off by default)
  - Retention controls (`Session only`, `7 days`, `30 days`, `90 days`) and **Optional PostgreSQL Sync** (`postgres`, opt-in only)
- **Interactive Floating Character Companion (`lib/character/`)**:
  - Cleaned transparent PNG + 5 state variants (`idle.png`, `listening.png`, `thinking.png`, `answering.png`, `error.png`) in `assets/character/`
  - Audio-synced voice sample (`voice_sample.mp3`) + 7 synthesized interaction sound WAVs (`hover`, `poke`, `listen_start`, `listen_stop`, `thinking`, `answer_ready`, `error`) in `assets/character/sounds/`
  - Interactive hover side-to-side jiggle, click poke-bounce, double-click mic toggle, drag tilt, scroll-wheel resize, and independent transparent Win32 desktop window (`windows/runner/character_window.cpp`)

---

## Building & Testing

```bash
# Offline dependency resolution (or `flutter pub get` when online)
flutter pub get --offline

# Static analysis & tests
flutter analyze
flutter test

# Windows desktop release
flutter build windows --release

# Android release APK
flutter build apk --release

# iOS (requires macOS + Xcode)
cd ios && pod install && cd ..
flutter build ipa
```
