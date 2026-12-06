import 'package:flutter/material.dart';

import '../ai/local_llm_service.dart';
import '../audio/audio_recorder_service.dart';
import '../character/character_asset_manager.dart';
import '../character/character_settings.dart';
import '../character/character_state_manager.dart';
import '../character/character_voice_service.dart';
import '../platform/browser_workflow_service.dart';
import '../platform/clipboard_share_service.dart';
import '../platform/connectivity_service.dart';
import '../platform/platform_integration_service.dart';
import '../routing/command_router.dart';
import '../settings/app_settings.dart';
import '../speech/whisper_speech_service.dart';
import '../storage/local_database_service.dart';
import '../storage/postgres_sync_service.dart';
import '../ui/home_screen.dart';
import 'theme.dart';

/// Root VoxPilot application widget with injectable services for testability.
class VoxPilotApp extends StatefulWidget {
  const VoxPilotApp({
    super.key,
    this.recorderService,
    this.speechService,
    this.llmService,
    this.connectivityService,
    this.clipboardShareService,
    this.browserWorkflowService,
    this.platformIntegrationService,
    this.commandRouter,
    this.databaseService,
    this.postgresSyncService,
    this.settings,
    this.characterSettings,
    this.characterAssetManager,
    this.characterVoiceService,
    this.initializeServices = true,
  });

  final AudioRecorderService? recorderService;
  final WhisperSpeechService? speechService;
  final LocalLlmService? llmService;
  final ConnectivityService? connectivityService;
  final ClipboardShareService? clipboardShareService;
  final BrowserWorkflowService? browserWorkflowService;
  final PlatformIntegrationService? platformIntegrationService;
  final CommandRouter? commandRouter;
  final LocalDatabaseService? databaseService;
  final PostgresSyncService? postgresSyncService;
  final AppSettings? settings;
  final CharacterSettings? characterSettings;
  final CharacterAssetManager? characterAssetManager;
  final CharacterVoiceService? characterVoiceService;
  final bool initializeServices;

  @override
  State<VoxPilotApp> createState() => _VoxPilotAppState();
}

class _VoxPilotAppState extends State<VoxPilotApp> {
  late final AppSettings _settings;
  late final AudioRecorderService _recorderService;
  late final WhisperSpeechService _speechService;
  late final LocalLlmService _llmService;
  late final ConnectivityService _connectivityService;
  late final ClipboardShareService _clipboardShareService;
  late final BrowserWorkflowService _browserWorkflowService;
  late final PlatformIntegrationService _platformIntegrationService;
  late final CommandRouter _commandRouter;
  late final LocalDatabaseService _databaseService;
  late final PostgresSyncService _postgresSyncService;
  late final CharacterSettings _characterSettings;
  late final CharacterAssetManager _characterAssetManager;
  late final CharacterStateManager _characterStateManager;
  late final CharacterVoiceService _characterVoiceService;

  late final bool _ownsRecorder;
  late final bool _ownsSpeech;
  late final bool _ownsLlm;
  late final bool _ownsConnectivity;
  late final bool _ownsDatabase;
  late final bool _ownsSettings;
  late final bool _ownsCharacterSettings;
  late final bool _ownsCharacterVoice;

  @override
  void initState() {
    super.initState();
    _ownsSettings = widget.settings == null;
    _ownsCharacterSettings = widget.characterSettings == null;
    _ownsCharacterVoice = widget.characterVoiceService == null;
    _ownsRecorder = widget.recorderService == null;
    _ownsSpeech = widget.speechService == null;
    _ownsLlm = widget.llmService == null;
    _ownsConnectivity = widget.connectivityService == null;
    _ownsDatabase = widget.databaseService == null;

    _databaseService = widget.databaseService ?? LocalDatabaseService();
    _postgresSyncService = widget.postgresSyncService ?? PostgresSyncService();
    _settings = widget.settings ?? AppSettings(database: _databaseService);
    _characterSettings =
        widget.characterSettings ?? CharacterSettings(database: _databaseService);
    _characterAssetManager =
        widget.characterAssetManager ?? const CharacterAssetManager();
    _recorderService =
        widget.recorderService ?? AudioRecorderService(settings: _settings);
    _speechService = widget.speechService ?? WhisperSpeechService();
    _llmService = widget.llmService ?? LocalLlmService();
    _connectivityService = widget.connectivityService ?? ConnectivityService();
    _clipboardShareService =
        widget.clipboardShareService ?? ClipboardShareService();
    _browserWorkflowService =
        widget.browserWorkflowService ?? BrowserWorkflowService();
    _platformIntegrationService = widget.platformIntegrationService ??
        PlatformIntegrationService(
          browserWorkflowService: _browserWorkflowService,
        );
    _commandRouter = widget.commandRouter ?? const CommandRouter();
    _characterStateManager = CharacterStateManager(
      recorderService: _recorderService,
      speechService: _speechService,
      llmService: _llmService,
      connectivityService: _connectivityService,
      appSettings: _settings,
    );
    _characterVoiceService = widget.characterVoiceService ??
        CharacterVoiceService(settings: _characterSettings);
    _characterVoiceService.addListener(_syncVoiceToCharacterState);

    if (widget.initializeServices) {
      _settings.initialize();
      _characterSettings.initialize();
      _recorderService.initialize();
      _speechService.initialize();
      _llmService.initialize();
      _connectivityService.initialize();
    }
  }

  void _syncVoiceToCharacterState() {
    _characterStateManager.updateVoicePlayback(
      isSpeaking: _characterVoiceService.isSpeaking,
      speechLevel: _characterVoiceService.speechLevel,
    );
  }

  @override
  void dispose() {
    _characterVoiceService.removeListener(_syncVoiceToCharacterState);
    if (_ownsCharacterVoice) _characterVoiceService.dispose();
    _characterStateManager.dispose();
    if (_ownsCharacterSettings) _characterSettings.dispose();
    if (_ownsRecorder) _recorderService.dispose();
    if (_ownsSpeech) _speechService.dispose();
    if (_ownsLlm) _llmService.dispose();
    if (_ownsConnectivity) _connectivityService.dispose();
    if (_ownsDatabase) _databaseService.close();
    if (_ownsSettings) _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VoxPilot',
      debugShowCheckedModeBanner: false,
      theme: VoxPilotTheme.darkTheme(),
      home: HomeScreen(
        recorderService: _recorderService,
        speechService: _speechService,
        llmService: _llmService,
        connectivityService: _connectivityService,
        clipboardShareService: _clipboardShareService,
        browserWorkflowService: _browserWorkflowService,
        platformIntegrationService: _platformIntegrationService,
        commandRouter: _commandRouter,
        databaseService: _databaseService,
        postgresSyncService: _postgresSyncService,
        settings: _settings,
        characterSettings: _characterSettings,
        characterStateManager: _characterStateManager,
        characterAssetManager: _characterAssetManager,
        characterVoiceService: _characterVoiceService,
      ),
    );
  }
}
