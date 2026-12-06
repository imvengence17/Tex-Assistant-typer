import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import 'speech_status.dart';

/// Abstraction over WhisperController for clean unit and widget testing.
abstract class WhisperBackend {
  Future<String> getModelDirectory();
  Future<String> getModelPath(WhisperModel model);
  Future<bool> modelExists(String modelPath);
  Future<String> downloadModel(WhisperModel model);
  Future<String?> transcribe({
    required WhisperModel model,
    required String audioPath,
    void Function(int percent)? onProgress,
  });
}

/// Default local whisper.cpp FFI backend powered by `whisper_ggml`.
class WhisperGgmlBackend implements WhisperBackend {
  WhisperGgmlBackend({WhisperController? controller})
      : _controller = controller ?? WhisperController();

  final WhisperController _controller;

  @override
  Future<String> getModelDirectory() => WhisperController.getModelDir();

  @override
  Future<String> getModelPath(WhisperModel model) => _controller.getPath(model);

  @override
  Future<bool> modelExists(String modelPath) => File(modelPath).exists();

  @override
  Future<String> downloadModel(WhisperModel model) =>
      _controller.downloadModel(model);

  @override
  Future<String?> transcribe({
    required WhisperModel model,
    required String audioPath,
    void Function(int percent)? onProgress,
  }) async {
    final result = await _controller.transcribe(
      model: model,
      audioPath: audioPath,
      lang: 'en',
      onProgress: onProgress,
    );
    return result?.transcription.text.trim();
  }
}

/// Manages local Whisper GGML model availability and offline transcription.
class WhisperSpeechService extends ChangeNotifier {
  WhisperSpeechService({WhisperBackend? backend})
      : _backend = backend ?? WhisperGgmlBackend();

  final WhisperBackend _backend;

  SpeechEngineStatus _status = SpeechEngineStatus(
    preset: WhisperModelPreset.recommendedForPlatform(),
  );
  SpeechEngineStatus get status => _status;

  Future<void> initialize() async {
    await _refreshModelState(_status.preset);
  }

  Future<void> selectModel(WhisperModelPreset preset) async {
    if (_status.isBusy) return;
    await _refreshModelState(preset);
  }

  Future<void> _refreshModelState(WhisperModelPreset preset) async {
    try {
      final dir = await _backend.getModelDirectory();
      final path = await _backend.getModelPath(preset.whisperModel);
      final exists = await _backend.modelExists(path);
      _status = SpeechEngineStatus(
        state: exists ? SpeechEngineState.ready : SpeechEngineState.modelMissing,
        preset: preset,
        modelDirectory: dir,
        modelFilePath: path,
      );
    } catch (error) {
      _status = SpeechEngineStatus(
        state: SpeechEngineState.error,
        preset: preset,
        errorMessage: 'Speech engine unavailable on this platform: $error',
      );
    }
    notifyListeners();
  }

  Future<bool> downloadSelectedModel({required bool offlineOnlyMode}) async {
    if (_status.isBusy) return false;
    if (offlineOnlyMode) {
      _status = SpeechEngineStatus(
        state: SpeechEngineState.modelMissing,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
        errorMessage:
            'Offline-Only Mode is enabled. Disable it in Settings to download '
            'the model, or copy ggml-${_status.preset.whisperModel.modelName}.bin '
            'into the local model folder.',
      );
      notifyListeners();
      return false;
    }

    _status = SpeechEngineStatus(
      state: SpeechEngineState.downloading,
      preset: _status.preset,
      modelDirectory: _status.modelDirectory,
      modelFilePath: _status.modelFilePath,
    );
    notifyListeners();

    try {
      final path = await _backend.downloadModel(_status.preset.whisperModel);
      _status = SpeechEngineStatus(
        state: SpeechEngineState.ready,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: path,
      );
      notifyListeners();
      return true;
    } catch (error) {
      _status = SpeechEngineStatus(
        state: SpeechEngineState.error,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
        errorMessage: 'Failed to download model: $error',
      );
      notifyListeners();
      return false;
    }
  }

  Future<void> deleteSelectedModel() async {
    if (_status.isBusy) return;
    final path = _status.modelFilePath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await _refreshModelState(_status.preset);
  }

  Future<String?> transcribeFile(String audioPath) async {
    if (_status.isBusy) return null;
    if (!_status.isReady) {
      _status = SpeechEngineStatus(
        state: _status.state == SpeechEngineState.error
            ? SpeechEngineState.error
            : SpeechEngineState.modelMissing,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
        errorMessage:
            'Local Whisper model (${_status.preset.displayName}) is not '
            'downloaded yet. Open the Speech Model manager to set it up.',
      );
      notifyListeners();
      return null;
    }

    _status = SpeechEngineStatus(
      state: SpeechEngineState.transcribing,
      preset: _status.preset,
      modelDirectory: _status.modelDirectory,
      modelFilePath: _status.modelFilePath,
      progressPercent: 0,
    );
    notifyListeners();

    try {
      final transcript = await _backend.transcribe(
        model: _status.preset.whisperModel,
        audioPath: audioPath,
        onProgress: (percent) {
          _status = SpeechEngineStatus(
            state: SpeechEngineState.transcribing,
            preset: _status.preset,
            modelDirectory: _status.modelDirectory,
            modelFilePath: _status.modelFilePath,
            progressPercent: percent,
          );
          notifyListeners();
        },
      );

      _status = SpeechEngineStatus(
        state: SpeechEngineState.ready,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
      );
      notifyListeners();
      return transcript;
    } catch (error) {
      _status = SpeechEngineStatus(
        state: SpeechEngineState.error,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
        errorMessage: 'Local transcription failed: $error',
      );
      notifyListeners();
      return null;
    }
  }
}
