import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vox_pilot/ai/local_llm_service.dart';
import 'package:vox_pilot/app/vox_pilot_app.dart';
import 'package:vox_pilot/audio/audio_recorder_service.dart';
import 'package:vox_pilot/audio/recording_models.dart';
import 'package:vox_pilot/character/character_settings.dart';
import 'package:vox_pilot/character/character_state.dart';
import 'package:vox_pilot/character/character_voice_service.dart';
import 'package:vox_pilot/platform/browser_workflow_service.dart';
import 'package:vox_pilot/platform/clipboard_share_service.dart';
import 'package:vox_pilot/platform/connectivity_service.dart';
import 'package:vox_pilot/platform/permission_service.dart';
import 'package:vox_pilot/settings/app_settings.dart';
import 'package:vox_pilot/speech/speech_status.dart';
import 'package:vox_pilot/speech/whisper_speech_service.dart';
import 'package:vox_pilot/storage/history_models.dart';
import 'package:vox_pilot/storage/local_database_service.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

class _FakePermissionService extends PermissionService {
  @override
  Future<MicPermissionState> checkMicrophonePermission() async =>
      MicPermissionState.granted;

  @override
  Future<MicPermissionState> requestMicrophonePermission() async =>
      MicPermissionState.granted;
}

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({this.online = false});

  final bool online;

  @override
  bool get isOnline => online;

  @override
  Future<void> initialize() async {}
}

class _FakeClipboardShareService extends ClipboardShareService {
  String? lastCopied;

  @override
  Future<void> copyText(String text) async {
    lastCopied = text;
  }

  @override
  Future<void> shareText(String text, {String? subject}) async {}
}

class _FakeBrowserWorkflowService extends BrowserWorkflowService {
  String? lastYouTubeQuery;

  @override
  Future<bool> searchYouTube(String query) async {
    lastYouTubeQuery = query;
    return true;
  }
}

class _FakeDatabaseService extends LocalDatabaseService {
  @override
  Future<void> initialize() async {}

  @override
  Future<Map<String, String>> loadAllSettings() async => {};

  @override
  Future<void> saveSetting(String key, String value) async {}

  @override
  Future<List<HistoryEntry>> listHistory({int limit = 100}) async => [];

  @override
  Future<int> clearAllHistory() async => 0;

  @override
  Future<int> purgeExpiredHistory(int retentionDays) async => 0;

  @override
  Future<void> close() async {}
}

class _FakeCharacterVoiceService extends CharacterVoiceService {
  _FakeCharacterVoiceService(CharacterSettings settings)
      : super(settings: settings);

  @override
  Future<void> playEffect(CharacterSoundEffect effect) async {}

  @override
  Future<void> playVoiceSample({CharacterState? state}) async {}

  @override
  Future<void> stop() async {}
}

class _FakeWhisperBackend implements WhisperBackend {
  @override
  Future<String> getModelDirectory() async => '/fake/whisper';

  @override
  Future<String> getModelPath(WhisperModel model) async =>
      '/fake/whisper/ggml-${model.modelName}.bin';

  @override
  Future<bool> modelExists(String modelPath) async => false;

  @override
  Future<String> downloadModel(WhisperModel model) async =>
      '/fake/whisper/ggml-${model.modelName}.bin';

  @override
  Future<String?> transcribe({
    required WhisperModel model,
    required String audioPath,
    void Function(int percent)? onProgress,
  }) async =>
      'test transcript';
}

class _FakeLlmBackend implements LlmBackend {
  _FakeLlmBackend({this.hasModel = false});

  final bool hasModel;

  @override
  Future<String> getModelDirectory() async => '/fake/llm';

  @override
  Future<bool> modelExists(String modelPath) async => hasModel;

  @override
  Future<void> loadModel(String modelPath) async {}

  @override
  Stream<String> generate({
    required String systemPrompt,
    required String userPrompt,
  }) async* {
    yield 'Hello VoxPilot.';
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  Widget buildTestApp({
    required _FakeClipboardShareService clipboard,
    bool hasLlmModel = false,
    bool isOnline = false,
    AppSettings? settings,
    _FakeBrowserWorkflowService? browserService,
  }) {
    final appSettings = settings ?? AppSettings();
    final recorderService = AudioRecorderService(
      permissionService: _FakePermissionService(),
      settings: appSettings,
    );
    final speechService = WhisperSpeechService(backend: _FakeWhisperBackend());
    final llmService = LocalLlmService(
      backend: _FakeLlmBackend(hasModel: hasLlmModel),
    );
    final charSettings = CharacterSettings()..setAnimationSpeed(0.0);
    return VoxPilotApp(
      recorderService: recorderService,
      speechService: speechService,
      llmService: llmService,
      connectivityService: _FakeConnectivityService(online: isOnline),
      clipboardShareService: clipboard,
      browserWorkflowService: browserService ?? _FakeBrowserWorkflowService(),
      databaseService: _FakeDatabaseService(),
      settings: appSettings,
      characterSettings: charSettings,
      characterVoiceService: _FakeCharacterVoiceService(charSettings),
      initializeServices: true,
    );
  }

  testWidgets('renders mobile layout, switches modes, and copies text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final clipboard = _FakeClipboardShareService();
    await tester.pumpWidget(buildTestApp(clipboard: clipboard));
    await tester.pumpAndSettle();

    expect(find.text('VoxPilot'), findsOneWidget);
    expect(find.text('Dictation Mode'), findsOneWidget);
    expect(find.text('Assistant Mode'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Setup Whisper'), findsOneWidget);

    await tester.tap(find.text('Assistant Mode'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Route validated commands'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), 'Hello VoxPilot');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Copy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(clipboard.lastCopied, 'Hello VoxPilot');
  });

  testWidgets('runs local AI Correct preview and applies result on desktop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final clipboard = _FakeClipboardShareService();
    await tester.pumpWidget(
      buildTestApp(clipboard: clipboard, hasLlmModel: true),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'helo voxpilot');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Correct'));
    await tester.pumpAndSettle();

    expect(find.text('AI Preview • Correct Grammar & Spelling'), findsOneWidget);
    expect(find.text('Hello VoxPilot.'), findsOneWidget);

    await tester.ensureVisible(find.text('Apply to Output'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply to Output'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'Hello VoxPilot.');

    await tester.tap(find.text('Ask AI'));
    await tester.pumpAndSettle();
    expect(find.text('AI Preview • Local Q&A Answer'), findsOneWidget);
  });

  testWidgets('opens Whisper and LLM model manager sheets', (tester) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final clipboard = _FakeClipboardShareService();
    await tester.pumpWidget(buildTestApp(clipboard: clipboard));
    await tester.pumpAndSettle();

    final sttLabel =
        'STT: ${WhisperModelPreset.recommendedForPlatform().displayName}';
    await tester.tap(find.text(sttLabel));
    await tester.pumpAndSettle();
    expect(find.text('Local Whisper Speech Models'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('LLM: '));
    await tester.pumpAndSettle();
    expect(find.text('Local LLM Models (llama.cpp GGUF)'), findsOneWidget);
  });

  testWidgets('routes online YouTube command with confirmation when online', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final settings = AppSettings()..setOfflineOnlyMode(false);
    final browser = _FakeBrowserWorkflowService();
    final clipboard = _FakeClipboardShareService();
    await tester.pumpWidget(
      buildTestApp(
        clipboard: clipboard,
        isOnline: true,
        settings: settings,
        browserService: browser,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Assistant Mode'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'search youtube for flutter local ai',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run Command'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Online Action'), findsOneWidget);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(browser.lastYouTubeQuery, 'flutter local ai');
  });

  testWidgets('opens Floating Character settings sheet', (tester) async {
    tester.view.physicalSize = const Size(1100, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final clipboard = _FakeClipboardShareService();
    await tester.pumpWidget(buildTestApp(clipboard: clipboard));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Floating Character'));
    await tester.pumpAndSettle();
    expect(find.text('Floating Character Companion'), findsOneWidget);
    expect(find.text('Enable Character'), findsOneWidget);
    expect(find.text('Interaction Sound Effects'), findsOneWidget);
  });
}
