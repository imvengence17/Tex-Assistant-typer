import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:llamadart/llamadart.dart';
import 'package:path_provider/path_provider.dart';

import 'ai_status.dart';
import 'prompt_manager.dart';

/// Abstraction over local LLM inference for clean unit and widget testing.
abstract class LlmBackend {
  Future<String> getModelDirectory();
  Future<bool> modelExists(String modelPath);
  Future<void> loadModel(String modelPath);
  Stream<String> generate({
    required String systemPrompt,
    required String userPrompt,
  });
  Future<void> dispose();
}

/// Default `llama.cpp` GGUF backend powered by `llamadart`.
class LlamadartBackend implements LlmBackend {
  LlamaEngine? _engine;
  String? _loadedPath;

  @override
  Future<String> getModelDirectory() async {
    final baseDir = await getApplicationSupportDirectory();
    final dir = Directory('${baseDir.path}${Platform.pathSeparator}vox_pilot_llm');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  @override
  Future<bool> modelExists(String modelPath) => File(modelPath).exists();

  @override
  Future<void> loadModel(String modelPath) async {
    if (_engine != null && _loadedPath == modelPath) return;
    await _engine?.dispose();
    _engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(modelPath)),
    );
    _loadedPath = modelPath;
  }

  @override
  Stream<String> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async* {
    final engine = _engine;
    if (engine == null) {
      throw StateError('Local LLM engine is not loaded.');
    }
    final messages = [
      LlamaChatMessage.fromText(
        role: LlamaChatRole.system,
        text: systemPrompt,
      ),
      LlamaChatMessage.fromText(
        role: LlamaChatRole.user,
        text: userPrompt,
      ),
    ];

    await for (final chunk in engine.create(messages)) {
      final token = chunk.choices.firstOrNull?.delta.content;
      if (token != null && token.isNotEmpty) {
        yield token;
      }
    }
  }

  @override
  Future<void> dispose() async {
    await _engine?.dispose();
    _engine = null;
    _loadedPath = null;
  }
}

/// Manages local GGUF models and offline text correction, rewriting, and summaries.
class LocalLlmService extends ChangeNotifier {
  LocalLlmService({
    LlmBackend? backend,
    PromptManager? promptManager,
  })  : _backend = backend ?? LlamadartBackend(),
        _promptManager = promptManager ?? const PromptManager();

  final LlmBackend _backend;
  final PromptManager _promptManager;

  LocalAiStatus _status = LocalAiStatus(
    preset: LocalLlmPreset.recommendedForPlatform(),
  );
  LocalAiStatus get status => _status;

  Future<void> initialize() async {
    await _refreshModelState(
      preset: _status.preset,
      customPath: _status.customModelPath,
    );
  }

  Future<void> selectPreset(LocalLlmPreset preset) async {
    if (_status.isBusy) return;
    await _refreshModelState(preset: preset, customPath: null);
  }

  Future<void> setCustomModelPath(String path) async {
    if (_status.isBusy) return;
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      await _refreshModelState(preset: _status.preset, customPath: null);
      return;
    }
    await _refreshModelState(preset: _status.preset, customPath: trimmed);
  }

  Future<void> _refreshModelState({
    required LocalLlmPreset preset,
    required String? customPath,
  }) async {
    try {
      final dir = await _backend.getModelDirectory();
      final targetPath =
          customPath ?? '$dir${Platform.pathSeparator}${preset.fileName}';
      final exists = await _backend.modelExists(targetPath);

      _status = LocalAiStatus(
        state: exists ? LocalLlmState.ready : LocalLlmState.modelMissing,
        preset: preset,
        modelDirectory: dir,
        modelFilePath: targetPath,
        customModelPath: customPath,
        errorMessage: customPath != null && !exists
            ? 'Custom GGUF file not found at: $customPath'
            : null,
      );
    } catch (error) {
      _status = LocalAiStatus(
        state: LocalLlmState.error,
        preset: preset,
        customModelPath: customPath,
        errorMessage: 'Local LLM unavailable: $error',
      );
    }
    notifyListeners();
  }

  Future<bool> downloadSelectedModel({required bool offlineOnlyMode}) async {
    if (_status.isBusy) return false;
    if (offlineOnlyMode) {
      _status = LocalAiStatus(
        state: LocalLlmState.modelMissing,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: _status.modelFilePath,
        errorMessage:
            'Offline-Only Mode is enabled. Disable it in Settings to download '
            'the GGUF model, or copy ${_status.preset.fileName} into the local '
            'LLM directory.',
      );
      notifyListeners();
      return false;
    }

    final targetPath = _status.modelFilePath;
    if (targetPath == null) return false;

    _status = LocalAiStatus(
      state: LocalLlmState.downloading,
      preset: _status.preset,
      modelDirectory: _status.modelDirectory,
      modelFilePath: targetPath,
      downloadProgress: 0,
    );
    notifyListeners();

    final tempFile = File('$targetPath.part');
    final client = HttpClient();
    try {
      final request = await client.getUrl(Uri.parse(_status.preset.downloadUrl));
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('HTTP ${response.statusCode}');
      }

      final totalBytes = response.contentLength;
      var receivedBytes = 0;
      final sink = tempFile.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (totalBytes > 0) {
            final pct =
                ((receivedBytes / totalBytes) * 100).round().clamp(0, 100);
            if (pct != _status.downloadProgress) {
              _status = LocalAiStatus(
                state: LocalLlmState.downloading,
                preset: _status.preset,
                modelDirectory: _status.modelDirectory,
                modelFilePath: targetPath,
                downloadProgress: pct,
              );
              notifyListeners();
            }
          }
        }
      } finally {
        await sink.close();
      }

      await tempFile.rename(targetPath);
      _status = LocalAiStatus(
        state: LocalLlmState.ready,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: targetPath,
      );
      notifyListeners();
      return true;
    } catch (error) {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      _status = LocalAiStatus(
        state: LocalLlmState.error,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: targetPath,
        errorMessage: 'Failed to download GGUF model: $error',
      );
      notifyListeners();
      return false;
    } finally {
      client.close(force: true);
    }
  }

  Future<void> deleteSelectedModel() async {
    if (_status.isBusy || _status.customModelPath != null) return;
    await _backend.dispose();
    final path = _status.modelFilePath;
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await _refreshModelState(preset: _status.preset, customPath: null);
  }

  Future<String?> processText({
    required TextTransformTask task,
    required String inputText,
    void Function(String partial)? onToken,
  }) async {
    final trimmed = inputText.trim();
    if (trimmed.isEmpty || _status.isBusy) return null;

    final modelPath = _status.modelFilePath;
    if (!_status.isReady || modelPath == null) {
      _status = LocalAiStatus(
        state: _status.state == LocalLlmState.error
            ? LocalLlmState.error
            : LocalLlmState.modelMissing,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: modelPath,
        customModelPath: _status.customModelPath,
        errorMessage:
            'Local LLM (${_status.preset.displayName}) is not available yet. '
            'Open the LLM Model manager to download or select a local GGUF file.',
      );
      notifyListeners();
      return null;
    }

    _status = LocalAiStatus(
      state: LocalLlmState.loading,
      preset: _status.preset,
      modelDirectory: _status.modelDirectory,
      modelFilePath: modelPath,
      customModelPath: _status.customModelPath,
    );
    notifyListeners();

    try {
      await _backend.loadModel(modelPath);

      _status = LocalAiStatus(
        state: LocalLlmState.generating,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: modelPath,
        customModelPath: _status.customModelPath,
      );
      notifyListeners();

      final buffer = StringBuffer();
      final stream = _backend.generate(
        systemPrompt: _promptManager.systemPromptFor(task),
        userPrompt: _promptManager.userPromptFor(task, trimmed),
      );

      await for (final token in stream) {
        buffer.write(token);
        onToken?.call(buffer.toString());
      }

      _status = LocalAiStatus(
        state: LocalLlmState.ready,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: modelPath,
        customModelPath: _status.customModelPath,
      );
      notifyListeners();
      return buffer.toString().trim();
    } catch (error) {
      _status = LocalAiStatus(
        state: LocalLlmState.error,
        preset: _status.preset,
        modelDirectory: _status.modelDirectory,
        modelFilePath: modelPath,
        customModelPath: _status.customModelPath,
        errorMessage: 'Local LLM inference failed: $error',
      );
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _backend.dispose();
    super.dispose();
  }
}
