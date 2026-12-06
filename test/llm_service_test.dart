import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vox_pilot/ai/ai_status.dart';
import 'package:vox_pilot/ai/local_llm_service.dart';
import 'package:vox_pilot/ai/prompt_manager.dart';

class _FakeLlmBackend implements LlmBackend {
  _FakeLlmBackend(this.tempDir);

  final Directory tempDir;
  String? loadedPath;
  List<String> tokens = ['Corrected ', 'sentence.'];

  @override
  Future<String> getModelDirectory() async => tempDir.path;

  @override
  Future<bool> modelExists(String modelPath) => File(modelPath).exists();

  @override
  Future<void> loadModel(String modelPath) async {
    loadedPath = modelPath;
  }

  @override
  Stream<String> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async* {
    for (final token in tokens) {
      yield token;
    }
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  late Directory tempDir;
  late _FakeLlmBackend backend;
  late LocalLlmService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('vox_pilot_llm_test_');
    backend = _FakeLlmBackend(tempDir);
    service = LocalLlmService(backend: backend);
  });

  tearDown(() async {
    service.dispose();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('PromptManager enforces meaning preservation and honest Q&A', () {
    const prompts = PromptManager();
    for (final task in TextTransformTask.values) {
      if (task == TextTransformTask.answerQuestion) {
        expect(
          prompts.systemPromptFor(task),
          contains('do not have offline'),
        );
      } else {
        expect(
          prompts.systemPromptFor(task),
          contains('Preserve the original meaning strictly'),
        );
      }
      expect(prompts.userPromptFor(task, 'Sample text'), contains('Sample text'));
    }
  });

  test('detects missing GGUF model and blocks download in offline-only mode', () async {
    await service.initialize();
    expect(service.status.state, LocalLlmState.modelMissing);
    expect(service.status.isReady, isFalse);

    final blocked = await service.downloadSelectedModel(offlineOnlyMode: true);
    expect(blocked, isFalse);
    expect(service.status.errorMessage, contains('Offline-Only Mode'));
  });

  test('loads custom GGUF file and streams local text transformation', () async {
    final customFile = File('${tempDir.path}${Platform.pathSeparator}custom.gguf');
    await customFile.writeAsBytes([1, 2, 3]);

    await service.initialize();
    await service.setCustomModelPath(customFile.path);
    expect(service.status.state, LocalLlmState.ready);

    final partials = <String>[];
    final result = await service.processText(
      task: TextTransformTask.correct,
      inputText: 'helo wrld',
      onToken: partials.add,
    );

    expect(backend.loadedPath, customFile.path);
    expect(partials, ['Corrected ', 'Corrected sentence.']);
    expect(result, 'Corrected sentence.');
    expect(service.status.state, LocalLlmState.ready);
  });

  test('refuses inference gracefully when GGUF model is missing', () async {
    await service.initialize();
    final result = await service.processText(
      task: TextTransformTask.summarize,
      inputText: 'Some text to summarize.',
    );

    expect(result, isNull);
    expect(service.status.errorMessage, contains('not available yet'));
  });
}
