import 'dart:io';

import 'package:flutter/foundation.dart';

/// Automatic hardware-tiered GGUF presets for llama.cpp via llamadart.
enum LocalLlmPreset {
  qwen25_15b(
    id: 'qwen2.5-1.5b-instruct-q4_k_m',
    displayName: 'Qwen 2.5 1.5B (Small)',
    fileName: 'qwen2.5-1.5b-instruct-q4_k_m.gguf',
    approxSize: '~1.0 GB',
    hardwareNote: 'Small tier; recommended automatically for Android/iOS (4-6 GB RAM).',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf',
  ),
  llama32_3b(
    id: 'llama-3.2-3b-instruct-q4_k_m',
    displayName: 'Llama 3.2 3B (Medium)',
    fileName: 'Llama-3.2-3B-Instruct-Q4_K_M.gguf',
    approxSize: '~2.0 GB',
    hardwareNote: 'Medium tier; recommended automatically for Windows desktop (8+ GB RAM).',
    downloadUrl:
        'https://huggingface.co/bartowski/Llama-3.2-3B-Instruct-GGUF/resolve/main/Llama-3.2-3B-Instruct-Q4_K_M.gguf',
  ),
  qwen25_7b(
    id: 'qwen2.5-7b-instruct-q4_k_m',
    displayName: 'Qwen 2.5 7B (Large)',
    fileName: 'qwen2.5-7b-instruct-q4_k_m.gguf',
    approxSize: '~4.7 GB',
    hardwareNote: 'Large tier; best on high-RAM Windows desktop (16+ GB RAM).',
    downloadUrl:
        'https://huggingface.co/Qwen/Qwen2.5-7B-Instruct-GGUF/resolve/main/qwen2.5-7b-instruct-q4_k_m.gguf',
  );

  const LocalLlmPreset({
    required this.id,
    required this.displayName,
    required this.fileName,
    required this.approxSize,
    required this.hardwareNote,
    required this.downloadUrl,
  });

  final String id;
  final String displayName;
  final String fileName;
  final String approxSize;
  final String hardwareNote;
  final String downloadUrl;

  /// Selects an appropriate default GGUF tier for the host platform.
  static LocalLlmPreset recommendedForPlatform() {
    if (!kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux)) {
      return LocalLlmPreset.llama32_3b;
    }
    return LocalLlmPreset.qwen25_15b;
  }
}

/// Lifecycle state of the local LLM runtime.
enum LocalLlmState {
  checking('Checking...'),
  modelMissing('Model Needed'),
  downloading('Downloading...'),
  loading('Loading...'),
  ready('LLM Ready'),
  generating('Generating...'),
  error('Error');

  const LocalLlmState(this.label);
  final String label;
}

/// Snapshot of local LLM availability and progress.
class LocalAiStatus {
  const LocalAiStatus({
    this.state = LocalLlmState.checking,
    this.preset = LocalLlmPreset.qwen25_15b,
    this.modelDirectory,
    this.modelFilePath,
    this.customModelPath,
    this.downloadProgress = 0,
    this.errorMessage,
  });

  final LocalLlmState state;
  final LocalLlmPreset preset;
  final String? modelDirectory;
  final String? modelFilePath;
  final String? customModelPath;
  final int downloadProgress;
  final String? errorMessage;

  bool get isReady => state == LocalLlmState.ready;
  bool get isBusy =>
      state == LocalLlmState.downloading ||
      state == LocalLlmState.loading ||
      state == LocalLlmState.generating;
  bool get isAvailable => isReady;
  String get modelName => customModelPath != null
      ? 'Custom GGUF (${state.label})'
      : '${preset.displayName} (${state.label})';
}
