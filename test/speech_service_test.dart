import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vox_pilot/speech/speech_status.dart';
import 'package:vox_pilot/speech/whisper_speech_service.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

class _FakeWhisperBackend implements WhisperBackend {
  _FakeWhisperBackend(this.tempDir);

  final Directory tempDir;
  String? nextTranscript = 'hello local whisper';

  @override
  Future<String> getModelDirectory() async => tempDir.path;

  @override
  Future<String> getModelPath(WhisperModel model) async =>
      '${tempDir.path}${Platform.pathSeparator}ggml-${model.modelName}.bin';

  @override
  Future<bool> modelExists(String modelPath) => File(modelPath).exists();

  @override
  Future<String> downloadModel(WhisperModel model) async {
    final path = await getModelPath(model);
    await File(path).writeAsBytes([1, 2, 3, 4]);
    return path;
  }

  @override
  Future<String?> transcribe({
    required WhisperModel model,
    required String audioPath,
    void Function(int percent)? onProgress,
  }) async {
    onProgress?.call(50);
    onProgress?.call(100);
    return nextTranscript;
  }
}

void main() {
  late Directory tempDir;
  late _FakeWhisperBackend backend;
  late WhisperSpeechService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('vox_pilot_speech_test_');
    backend = _FakeWhisperBackend(tempDir);
    service = WhisperSpeechService(backend: backend);
  });

  tearDown(() async {
    service.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('detects missing model and blocks download in offline-only mode', () async {
    await service.initialize();
    expect(service.status.state, SpeechEngineState.modelMissing);
    expect(service.status.isReady, isFalse);

    final blocked = await service.downloadSelectedModel(offlineOnlyMode: true);
    expect(blocked, isFalse);
    expect(service.status.errorMessage, contains('Offline-Only Mode'));
  });

  test('downloads model when allowed and transcribes locally', () async {
    await service.initialize();
    final ok = await service.downloadSelectedModel(offlineOnlyMode: false);
    expect(ok, isTrue);
    expect(service.status.state, SpeechEngineState.ready);
    expect(service.status.isReady, isTrue);

    final text = await service.transcribeFile('dummy.wav');
    expect(text, 'hello local whisper');
    expect(service.status.state, SpeechEngineState.ready);
  });

  test('refuses transcription gracefully when model is missing', () async {
    await service.initialize();
    final text = await service.transcribeFile('dummy.wav');
    expect(text, isNull);
    expect(service.status.errorMessage, contains('not downloaded yet'));
  });
}
