import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vox_pilot/ai/local_llm_service.dart';
import 'package:vox_pilot/audio/audio_recorder_service.dart';
import 'package:vox_pilot/character/character_asset_manager.dart';
import 'package:vox_pilot/character/character_settings.dart';
import 'package:vox_pilot/character/character_state.dart';
import 'package:vox_pilot/character/character_state_manager.dart';
import 'package:vox_pilot/character/character_voice_service.dart';
import 'package:vox_pilot/platform/connectivity_service.dart';
import 'package:vox_pilot/settings/app_settings.dart';
import 'package:vox_pilot/speech/whisper_speech_service.dart';
import 'package:vox_pilot/storage/local_database_service.dart';

class _FakeConnectivity extends ConnectivityService {
  bool online = true;

  @override
  bool get isOnline => online;

  @override
  Future<void> initialize() async {}
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.record/messages'),
      (call) async => null,
    );
  });

  test('CharacterSettings persists size, speed, position, and PNG paths', () async {
    final db = LocalDatabaseService(
      databaseFactory: databaseFactoryFfi,
      dbPathOverride: inMemoryDatabasePath,
    );
    await db.initialize();

    final settings = CharacterSettings(database: db);
    await settings.initialize();
    settings.setSize(150);
    settings.setAnimationSpeed(1.5);
    settings.setPosition(40, 80);
    settings.setCustomDefaultImagePath('/tmp/companion.png');
    settings.setStateImagePath(CharacterState.listening, '/tmp/listen.png');

    final reloaded = CharacterSettings(database: db);
    await reloaded.initialize();
    expect(reloaded.size, 150);
    expect(reloaded.animationSpeed, 1.5);
    expect(reloaded.positionX, 40);
    expect(reloaded.positionY, 80);
    expect(reloaded.customDefaultImagePath, '/tmp/companion.png');
    expect(
      reloaded.stateImagePaths[CharacterState.listening],
      '/tmp/listen.png',
    );

    await db.close();
  });

  test('CharacterAssetManager resolves bundled states and custom overrides', () async {
    final tempDir = await Directory.systemTemp.createTemp('vox_char_test_');
    try {
      final defaultPng = File('${tempDir.path}${Platform.pathSeparator}def.png');
      final listenPng = File('${tempDir.path}${Platform.pathSeparator}lis.png');
      await defaultPng.writeAsBytes([1, 2, 3]);
      await listenPng.writeAsBytes([4, 5, 6]);

      const manager = CharacterAssetManager();
      final settings = CharacterSettings();

      // Bundled state variant idle.png when no custom path is set
      final bundledIdle =
          await manager.resolveForState(CharacterState.idle, settings);
      expect(bundledIdle.hasImage, isTrue);
      expect(bundledIdle.assetPath, 'assets/character/idle.png');
      expect(bundledIdle.isSingleImageFallback, isFalse);

      // Bundled default.png fallback for states without dedicated PNG (offline)
      final bundledOffline =
          await manager.resolveForState(CharacterState.offline, settings);
      expect(bundledOffline.hasImage, isTrue);
      expect(bundledOffline.assetPath, 'assets/character/default.png');
      expect(bundledOffline.isSingleImageFallback, isTrue);

      // Custom disk fallback for states without bundled per-state PNG
      settings.setCustomDefaultImagePath(defaultPng.path);
      final customFallback =
          await manager.resolveForState(CharacterState.offline, settings);
      expect(customFallback.hasImage, isTrue);
      expect(customFallback.filePath, defaultPng.path);

      // Custom per-state override takes top priority
      settings.setStateImagePath(CharacterState.listening, listenPng.path);
      final specific =
          await manager.resolveForState(CharacterState.listening, settings);
      expect(specific.hasImage, isTrue);
      expect(specific.isSingleImageFallback, isFalse);
      expect(specific.filePath, listenPng.path);
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('CharacterStateManager reflects offline, idle, and answering states', () async {
    final appSettings = AppSettings();
    final connectivity = _FakeConnectivity();
    final recorder = AudioRecorderService(settings: appSettings);
    final speech = WhisperSpeechService();
    final llm = LocalLlmService();

    final manager = CharacterStateManager(
      recorderService: recorder,
      speechService: speech,
      llmService: llm,
      connectivityService: connectivity,
      appSettings: appSettings,
      answerDisplayDuration: const Duration(milliseconds: 30),
    );

    expect(manager.state, CharacterState.offline);

    appSettings.setOfflineOnlyMode(false);
    expect(manager.state, CharacterState.idle);

    manager.notifyAnswerReady();
    expect(manager.state, CharacterState.answering);

    manager.updateVoicePlayback(isSpeaking: true, speechLevel: 0.8);
    expect(manager.state, CharacterState.answering);
    expect(manager.speechLevel, 0.8);

    manager.updateVoicePlayback(isSpeaking: false, speechLevel: 0.0);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(manager.state, CharacterState.idle);

    manager.dispose();
    recorder.dispose();
    speech.dispose();
    llm.dispose();
  });

  test('CharacterVoiceService maps behavioral states to distinct voice clips', () {
    final mapped = {
      CharacterVoiceService.assetForState(CharacterState.idle),
      CharacterVoiceService.assetForState(CharacterState.listening),
      CharacterVoiceService.assetForState(CharacterState.thinking),
      CharacterVoiceService.assetForState(CharacterState.answering),
      CharacterVoiceService.assetForState(CharacterState.error),
    };
    expect(mapped.length, 5);
    expect(
      CharacterVoiceService.assetForState(CharacterState.processing),
      CharacterVoiceService.assetForState(CharacterState.thinking),
    );
    expect(
      CharacterVoiceService.assetForState(CharacterState.offline),
      CharacterVoiceService.assetForState(CharacterState.idle),
    );
    for (final asset in mapped) {
      expect(File('assets/$asset').existsSync(), isTrue);
    }
  });
}
