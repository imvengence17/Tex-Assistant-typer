import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

/// Supported local Whisper GGML model presets with automatic tier selection.
enum WhisperModelPreset {
  tinyEn(
    whisperModel: WhisperModel.tinyEn,
    displayName: 'tiny.en (Small)',
    approxSize: '~75 MB',
    hardwareNote: 'Fastest; recommended automatically for Android/iOS.',
  ),
  baseEn(
    whisperModel: WhisperModel.baseEn,
    displayName: 'base.en (Medium)',
    approxSize: '~142 MB',
    hardwareNote: 'Balanced accuracy and speed; recommended for Windows desktop.',
  ),
  smallEn(
    whisperModel: WhisperModel.smallEn,
    displayName: 'small.en (Large)',
    approxSize: '~466 MB',
    hardwareNote: 'Higher accuracy; best on desktop with 8+ GB RAM.',
  );

  const WhisperModelPreset({
    required this.whisperModel,
    required this.displayName,
    required this.approxSize,
    required this.hardwareNote,
  });

  final WhisperModel whisperModel;
  final String displayName;
  final String approxSize;
  final String hardwareNote;

  /// Selects an appropriate default Whisper tier for the host platform.
  static WhisperModelPreset recommendedForPlatform() {
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      return WhisperModelPreset.baseEn;
    }
    return WhisperModelPreset.tinyEn;
  }
}

/// Lifecycle state of the local Whisper speech recognition engine.
enum SpeechEngineState {
  checking('Checking...'),
  modelMissing('Model Needed'),
  downloading('Downloading...'),
  ready('Whisper Ready'),
  transcribing('Transcribing...'),
  error('Error');

  const SpeechEngineState(this.label);
  final String label;
}

/// Snapshot of local speech recognition readiness.
class SpeechEngineStatus {
  const SpeechEngineStatus({
    this.state = SpeechEngineState.checking,
    this.preset = WhisperModelPreset.tinyEn,
    this.modelDirectory,
    this.modelFilePath,
    this.progressPercent = 0,
    this.errorMessage,
  });

  final SpeechEngineState state;
  final WhisperModelPreset preset;
  final String? modelDirectory;
  final String? modelFilePath;
  final int progressPercent;
  final String? errorMessage;

  bool get isReady => state == SpeechEngineState.ready;
  bool get isBusy =>
      state == SpeechEngineState.downloading ||
      state == SpeechEngineState.transcribing;
  String get modelName => '${preset.displayName} (${state.label})';
}
