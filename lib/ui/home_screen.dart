import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ai/local_llm_service.dart';
import '../ai/prompt_manager.dart';
import '../audio/audio_recorder_service.dart';
import '../audio/recording_models.dart';
import '../character/character_asset_manager.dart';
import '../character/character_avatar_widget.dart';
import '../character/character_settings.dart';
import '../character/character_state_manager.dart';
import '../character/character_voice_service.dart';
import '../character/desktop_character_bridge.dart';
import '../platform/browser_workflow_service.dart';
import '../platform/clipboard_share_service.dart';
import '../platform/connectivity_service.dart';
import '../platform/platform_integration_service.dart';
import '../routing/assistant_mode.dart';
import '../routing/command_models.dart';
import '../routing/command_router.dart';
import '../settings/app_settings.dart';
import '../speech/whisper_speech_service.dart';
import '../storage/history_models.dart';
import '../storage/local_database_service.dart';
import '../storage/postgres_sync_service.dart';
import 'widgets/action_toolbar.dart';
import 'widgets/ai_preview_card.dart';
import 'widgets/character_settings_sheet.dart';
import 'widgets/llm_model_sheet.dart';
import 'widgets/mode_selector.dart';
import 'widgets/record_controls.dart';
import 'widgets/recordings_sheet.dart';
import 'widgets/settings_sheet.dart';
import 'widgets/speech_model_sheet.dart';
import 'widgets/status_bar.dart';
import 'widgets/transcript_panel.dart';

/// Main responsive workspace for VoxPilot.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.recorderService,
    required this.speechService,
    required this.llmService,
    required this.connectivityService,
    required this.clipboardShareService,
    required this.browserWorkflowService,
    required this.platformIntegrationService,
    required this.commandRouter,
    required this.databaseService,
    required this.postgresSyncService,
    required this.settings,
    required this.characterSettings,
    required this.characterStateManager,
    required this.characterAssetManager,
    required this.characterVoiceService,
  });

  final AudioRecorderService recorderService;
  final WhisperSpeechService speechService;
  final LocalLlmService llmService;
  final ConnectivityService connectivityService;
  final ClipboardShareService clipboardShareService;
  final BrowserWorkflowService browserWorkflowService;
  final PlatformIntegrationService platformIntegrationService;
  final CommandRouter commandRouter;
  final LocalDatabaseService databaseService;
  final PostgresSyncService postgresSyncService;
  final AppSettings settings;
  final CharacterSettings characterSettings;
  final CharacterStateManager characterStateManager;
  final CharacterAssetManager characterAssetManager;
  final CharacterVoiceService characterVoiceService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _outputController = TextEditingController();

  AssistantMode _mode = AssistantMode.dictation;
  String _rawTranscript = '';
  TextTransformTask? _previewTask;
  String _aiPreviewText = '';
  bool _isAlwaysOnTop = false;
  bool _isCompactMode = false;
  bool _dictateToActiveApp = false;
  DesktopCharacterBridge? _desktopCharacterBridge;

  @override
  void initState() {
    super.initState();
    _desktopCharacterBridge = DesktopCharacterBridge(
      stateManager: widget.characterStateManager,
      settings: widget.characterSettings,
      assetManager: widget.characterAssetManager,
      onCharacterClicked: () {
        widget.characterVoiceService.playEffect(CharacterSoundEffect.poke);
        widget.characterVoiceService.toggleVoiceSample(
          state: widget.characterStateManager.state,
        );
      },
      onCharacterToggleMic: _handleFloatingCharacterToggleMic,
      onCharacterHover: () {
        widget.characterVoiceService.playEffect(CharacterSoundEffect.hover);
      },
    )..start();
  }

  @override
  void dispose() {
    _desktopCharacterBridge?.dispose();
    _outputController.dispose();
    super.dispose();
  }

  void _toggleAssistantMode() {
    if (!mounted) return;
    setState(() {
      _mode = _mode == AssistantMode.dictation
          ? AssistantMode.assistant
          : AssistantMode.dictation;
    });
  }

  Future<void> _handleFloatingCharacterToggleMic() async {
    if (!widget.recorderService.isActive) {
      _dictateToActiveApp = widget.settings.systemWideVoiceTyping;
    }
    await _handleRecordOrStop();
  }

  Future<void> _handleRecordOrStop() async {
    if (widget.recorderService.isActive) {
      await widget.characterVoiceService.playEffect(
        CharacterSoundEffect.listenStop,
      );
      final clip = await widget.recorderService.stopRecording();
      if (!mounted || clip == null) return;

      if (widget.speechService.status.isReady) {
        await _transcribeClip(clip);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.settings.saveRecordingsLocally
                  ? 'Saved WAV clip (${clip.formattedDuration}). Setup Whisper to transcribe locally.'
                  : 'Recording stopped.',
            ),
          ),
        );
      }
    } else {
      final started = await widget.recorderService.startRecording();
      if (started) {
        await widget.characterVoiceService.playEffect(
          CharacterSoundEffect.listenStart,
        );
      } else {
        await widget.characterVoiceService.playEffect(
          CharacterSoundEffect.error,
        );
      }
    }
  }

  Future<void> _transcribeClip(AudioRecordingClip clip) async {
    await widget.characterVoiceService.playEffect(CharacterSoundEffect.thinking);
    final transcript = await widget.speechService.transcribeFile(clip.filePath);
    if (!mounted) return;
    if (transcript == null) {
      await widget.characterVoiceService.playEffect(CharacterSoundEffect.error);
      return;
    }

    setState(() {
      _rawTranscript = transcript;
      if (_outputController.text.trim().isEmpty && transcript.isNotEmpty) {
        _outputController.text = transcript;
      }
    });

    if (transcript.isNotEmpty) {
      widget.characterStateManager.notifyAnswerReady();
      await widget.characterVoiceService.playEffect(
        CharacterSoundEffect.answerReady,
      );
      final shouldTypeExternal = _dictateToActiveApp;
      _dictateToActiveApp = false;
      var textToInsert = transcript;
      if (shouldTypeExternal &&
          widget.settings.autoCorrectBeforeTyping &&
          widget.llmService.status.isReady) {
        final corrected = await widget.llmService.processText(
          task: TextTransformTask.correct,
          inputText: transcript,
        );
        if (corrected != null && corrected.trim().isNotEmpty) {
          textToInsert = corrected.trim();
          if (mounted) {
            setState(() => _outputController.text = textToInsert);
          }
        }
      }
      if (shouldTypeExternal) {
        final typed = await widget.platformIntegrationService
            .insertTextToActiveApp(textToInsert);
        if (mounted && typed) {
          _showInfo('Typed into your active app.');
        } else if (mounted) {
          await widget.clipboardShareService.copyText(textToInsert);
          _showInfo(
            'Target app blocked direct typing; copied text to clipboard.',
          );
        }
      }
      await _recordHistoryIfEnabled(
        intent: 'dictation',
        rawTranscript: transcript,
        outputText: _outputController.text.trim(),
      );
    } else {
      _dictateToActiveApp = false;
      _showInfo('No speech detected in the recording.');
    }
  }

  Future<void> _recordHistoryIfEnabled({
    required String intent,
    required String rawTranscript,
    required String outputText,
  }) async {
    if (!widget.settings.saveTextHistory || outputText.isEmpty) return;
    await widget.databaseService.insertHistory(
      HistoryEntry(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        mode: _mode.label,
        intent: intent,
        rawTranscript: rawTranscript,
        outputText: outputText,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _runAiTask(
    TextTransformTask task, {
    String? overrideInput,
  }) async {
    final input = (overrideInput ?? _outputController.text).trim();
    if (input.isEmpty) return;

    if (!widget.llmService.status.isReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Local LLM (${widget.llmService.status.preset.displayName}) is not '
            'loaded yet. Setup a local GGUF model to run ${task.shortLabel}.',
          ),
          action: SnackBarAction(
            label: 'Setup LLM',
            onPressed: _openLlmModelSheet,
          ),
        ),
      );
      return;
    }

    setState(() {
      _previewTask = task;
      _aiPreviewText = '';
    });
    await widget.characterVoiceService.playEffect(CharacterSoundEffect.thinking);

    final result = await widget.llmService.processText(
      task: task,
      inputText: input,
      onToken: (partial) {
        if (!mounted) return;
        setState(() => _aiPreviewText = partial);
      },
    );

    if (!mounted) return;
    if (result != null) {
      setState(() => _aiPreviewText = result);
      widget.characterStateManager.notifyAnswerReady();
      await widget.characterVoiceService.playEffect(
        CharacterSoundEffect.answerReady,
      );
      await _recordHistoryIfEnabled(
        intent: task.shortLabel,
        rawTranscript: _rawTranscript.isNotEmpty ? _rawTranscript : input,
        outputText: result,
      );
    } else if (widget.llmService.status.errorMessage != null) {
      setState(() {
        _previewTask = null;
        _aiPreviewText = '';
      });
      await widget.characterVoiceService.playEffect(CharacterSoundEffect.error);
      _showInfo(widget.llmService.status.errorMessage!);
    }
  }

  Future<void> _routeAssistantCommand() async {
    final routed = widget.commandRouter.route(_outputController.text);

    if (!routed.isSupported) {
      await widget.characterVoiceService.playEffect(CharacterSoundEffect.error);
      _showInfo(routed.validationMessage ?? 'Unsupported command.');
      return;
    }

    if (routed.requiresOnline) {
      if (widget.settings.offlineOnlyMode) {
        _showInfo(
          'Online action (${routed.intent.label}) is blocked while Offline-Only Mode is enabled.',
        );
        return;
      }
      if (!widget.connectivityService.isOnline) {
        _showInfo(
          'Online action (${routed.intent.label}) requires an active internet connection.',
        );
        return;
      }
    }

    if (routed.requiresConfirmation) {
      final confirmed = await _confirmCommand(routed);
      if (!mounted || !confirmed) return;
    }

    switch (routed.intent) {
      case CommandIntent.dictation:
        if (routed.payload.isNotEmpty) {
          _outputController.text = routed.payload;
        }
      case CommandIntent.correction:
        await _runAiTask(
          TextTransformTask.correct,
          overrideInput: routed.payload.isEmpty ? null : routed.payload,
        );
      case CommandIntent.rewrite:
        await _runAiTask(
          routed.rewriteTask ?? TextTransformTask.rewriteProfessional,
          overrideInput: routed.payload.isEmpty ? null : routed.payload,
        );
      case CommandIntent.summary:
        await _runAiTask(
          TextTransformTask.summarize,
          overrideInput: routed.payload.isEmpty ? null : routed.payload,
        );
      case CommandIntent.localQuestion:
        await _runAiTask(
          TextTransformTask.answerQuestion,
          overrideInput: routed.payload.isEmpty ? null : routed.payload,
        );
      case CommandIntent.shareText:
        final textToShare = routed.payload.isNotEmpty
            ? routed.payload
            : _outputController.text.trim();
        if (textToShare.isNotEmpty) {
          await widget.clipboardShareService.shareText(textToShare);
        }
      case CommandIntent.browserSearch:
        final ok = await widget.browserWorkflowService.searchBrowser(
          routed.payload,
        );
        if (mounted && !ok) {
          _showInfo('Could not launch browser search.');
        }
      case CommandIntent.youtubeSearch:
        final ok = await widget.browserWorkflowService.searchYouTube(
          routed.payload,
        );
        if (mounted && !ok) {
          _showInfo('Could not launch YouTube search.');
        }
      case CommandIntent.openApp:
        final target = routed.appTarget;
        if (target == null) return;
        final ok = await widget.platformIntegrationService.launchAllowedApp(
          target,
        );
        if (mounted && !ok) {
          _showInfo(
            'Could not open ${target.displayName} on this platform yet.',
          );
        }
      case CommandIntent.unsupported:
        _showInfo(routed.validationMessage ?? 'Unsupported command.');
    }
  }

  Future<bool> _confirmCommand(RoutedCommand command) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          command.requiresOnline ? 'Confirm Online Action' : 'Confirm Action',
        ),
        content: Text(
          '${command.requiresOnline ? '[Online Action] ' : ''}'
          '${command.intent.label}: "${command.payload}"\n\n'
          'Proceed with this allowlisted action?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showInfo(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _handlePauseOrResume() async {
    if (widget.recorderService.isPaused) {
      await widget.recorderService.resumeRecording();
    } else {
      await widget.recorderService.pauseRecording();
    }
  }

  Future<void> _handleMicStatusTap() async {
    final state = widget.recorderService.permissionState;
    if (state == MicPermissionState.permanentlyDenied) {
      await widget.recorderService.openPermissionSettings();
    } else if (!state.isGranted) {
      await widget.recorderService.requestPermission();
    }
  }

  Future<void> _handleCopy(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await widget.clipboardShareService.copyText(trimmed);
    if (mounted) {
      _showInfo('Copied text to clipboard.');
    }
  }

  Future<void> _handleShare() async {
    final text = _outputController.text.trim();
    if (text.isEmpty) return;
    await widget.clipboardShareService.shareText(text);
  }

  Future<void> _handleDesktopInsert() async {
    final text = _outputController.text.trim();
    if (text.isEmpty) return;
    final typed =
        await widget.platformIntegrationService.insertTextToActiveApp(text);
    if (typed) {
      if (mounted) {
        _showInfo('Typed into your active app.');
      }
      return;
    }
    await widget.clipboardShareService.copyText(text);
    if (mounted) {
      _showInfo(
        'Ready to insert: copied to clipboard. Switch to your target window and press Ctrl+V.',
      );
    }
  }

  Future<void> _toggleAlwaysOnTop() async {
    final next = !_isAlwaysOnTop;
    final ok = await widget.platformIntegrationService.setAlwaysOnTop(next);
    if (mounted && ok) {
      setState(() => _isAlwaysOnTop = next);
    }
  }

  Future<void> _toggleCompactMode() async {
    final next = !_isCompactMode;
    final ok = await widget.platformIntegrationService.setCompactMode(next);
    if (mounted && ok) {
      setState(() => _isCompactMode = next);
    }
  }

  void _useRawAsOutput() {
    if (_rawTranscript.isEmpty) return;
    _outputController.text = _rawTranscript;
  }

  void _appendRawToOutput() {
    if (_rawTranscript.isEmpty) return;
    final current = _outputController.text.trimRight();
    _outputController.text =
        current.isEmpty ? _rawTranscript : '$current\n$_rawTranscript';
  }

  void _openSpeechModelSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SpeechModelSheet(
        speechService: widget.speechService,
        settings: widget.settings,
      ),
    );
  }

  void _openLlmModelSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LlmModelSheet(
        llmService: widget.llmService,
        settings: widget.settings,
      ),
    );
  }

  void _openHistorySheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecordingsSheet(
        recorderService: widget.recorderService,
        databaseService: widget.databaseService,
        canTranscribe: widget.speechService.status.isReady,
        canSyncPostgres: widget.settings.postgresConfig.enabled &&
            !widget.settings.offlineOnlyMode &&
            widget.connectivityService.isOnline,
        onTranscribeClip: _transcribeClip,
        onRestoreHistoryText: (text) => _outputController.text = text,
        onSyncPostgres: (entries) async {
          final (count, error) = await widget.postgresSyncService.syncHistory(
            config: widget.settings.postgresConfig,
            password: widget.settings.postgresPassword,
            offlineOnlyMode: widget.settings.offlineOnlyMode,
            isOnline: widget.connectivityService.isOnline,
            entries: entries,
          );
          return error ?? 'Synced $count entry(ies) to PostgreSQL.';
        },
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SettingsSheet(
        settings: widget.settings,
        recorderService: widget.recorderService,
        databaseService: widget.databaseService,
        postgresSyncService: widget.postgresSyncService,
        platformIntegrationService: widget.platformIntegrationService,
      ),
    );
  }

  void _openCharacterSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => CharacterSettingsSheet(
        settings: widget.characterSettings,
        voiceService: widget.characterVoiceService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge([
      widget.recorderService,
      widget.speechService,
      widget.llmService,
      widget.connectivityService,
      widget.settings,
      widget.characterSettings,
      widget.characterStateManager,
    ]);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(
          LogicalKeyboardKey.keyR,
          control: true,
          shift: true,
        ): _handleRecordOrStop,
        const SingleActivator(
          LogicalKeyboardKey.keyC,
          control: true,
          shift: true,
        ): () => _handleCopy(_outputController.text),
        const SingleActivator(LogicalKeyboardKey.keyM, control: true):
            _toggleAssistantMode,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
          if (_mode == AssistantMode.assistant &&
              _outputController.text.trim().isNotEmpty &&
              !widget.llmService.status.isBusy) {
            _routeAssistantCommand();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: ListenableBuilder(
              listenable: listenable,
              builder: (context, _) {
                final showInAppCharacter = !widget
                        .platformIntegrationService
                        .supportsDesktopWindowControls ||
                    !widget.characterSettings.desktopFloatingWindow;

                return Stack(
                  children: [
                    Column(
                      children: [
                        VoxStatusBar(
                          isDeviceOnline: widget.connectivityService.isOnline,
                          offlineOnlyMode: widget.settings.offlineOnlyMode,
                          permissionState:
                              widget.recorderService.permissionState,
                          recordingState: widget.recorderService.recordingState,
                          speechStatus: widget.speechService.status,
                          aiStatus: widget.llmService.status,
                          clipCount: widget.recorderService.clips.length,
                          showDesktopControls: widget
                              .platformIntegrationService
                              .supportsDesktopWindowControls,
                          isAlwaysOnTop: _isAlwaysOnTop,
                          isCompactMode: _isCompactMode,
                          onToggleAlwaysOnTop: _toggleAlwaysOnTop,
                          onToggleCompactMode: _toggleCompactMode,
                          onMicStatusTap: _handleMicStatusTap,
                          onSpeechStatusTap: _openSpeechModelSheet,
                          onLlmStatusTap: _openLlmModelSheet,
                          onOpenHistory: _openHistorySheet,
                          onOpenCharacterSettings: _openCharacterSettingsSheet,
                          onOpenSettings: _openSettingsSheet,
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final isWide = constraints.maxWidth >= 760;
                              return SingleChildScrollView(
                                padding: EdgeInsets.all(isWide ? 20 : 14),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 1120),
                                    child: isWide
                                        ? _buildDesktopLayout()
                                        : _buildMobileLayout(),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    if (showInAppCharacter)
                      CharacterAvatarOverlay(
                        stateManager: widget.characterStateManager,
                        settings: widget.characterSettings,
                        assetManager: widget.characterAssetManager,
                        isRecording: widget.recorderService.isActive,
                        onHoverJiggle: () {
                          widget.characterVoiceService.playEffect(
                            CharacterSoundEffect.hover,
                          );
                        },
                        onToggleVoice: () {
                          widget.characterVoiceService.playEffect(
                            CharacterSoundEffect.poke,
                          );
                          widget.characterVoiceService.toggleVoiceSample(
                            state: widget.characterStateManager.state,
                          );
                        },
                        onToggleRecord: _handleRecordOrStop,
                        onToggleAssistant: _toggleAssistantMode,
                        onOpenCharacterSettings: _openCharacterSettingsSheet,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            children: [
              ModeSelector(
                selectedMode: _mode,
                onModeChanged: (mode) => setState(() => _mode = mode),
              ),
              const SizedBox(height: 14),
              _buildRecordControls(),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          flex: 7,
          child: Column(
            children: [
              _buildTranscriptPanel(),
              const SizedBox(height: 14),
              _buildActionToolbar(),
              if (_previewTask != null) ...[
                const SizedBox(height: 14),
                _buildAiPreviewCard(),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModeSelector(
          selectedMode: _mode,
          onModeChanged: (mode) => setState(() => _mode = mode),
        ),
        const SizedBox(height: 12),
        _buildRecordControls(),
        const SizedBox(height: 12),
        _buildTranscriptPanel(),
        const SizedBox(height: 12),
        _buildActionToolbar(),
        if (_previewTask != null) ...[
          const SizedBox(height: 12),
          _buildAiPreviewCard(),
        ],
      ],
    );
  }

  Widget _buildRecordControls() {
    return RecordControls(
      permissionState: widget.recorderService.permissionState,
      recordingState: widget.recorderService.recordingState,
      elapsed: widget.recorderService.elapsed,
      normalizedLevel: widget.recorderService.normalizedLevel,
      errorMessage: widget.recorderService.errorMessage,
      onRecordOrStop: _handleRecordOrStop,
      onPauseOrResume: _handlePauseOrResume,
      onRequestPermission: widget.recorderService.requestPermission,
      onOpenSettings: widget.recorderService.openPermissionSettings,
    );
  }

  Widget _buildTranscriptPanel() {
    return TranscriptPanel(
      mode: _mode,
      latestClip: widget.recorderService.latestClip,
      speechStatus: widget.speechService.status,
      rawTranscript: _rawTranscript,
      outputController: _outputController,
      onTranscribeLatest: () {
        final clip = widget.recorderService.latestClip;
        if (clip != null) {
          _transcribeClip(clip);
        }
      },
      onManageSpeechModel: _openSpeechModelSheet,
      onUseRawAsOutput: _useRawAsOutput,
      onAppendRawToOutput: _appendRawToOutput,
      onClearOutput: () => _outputController.clear(),
    );
  }

  Widget _buildActionToolbar() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _outputController,
      builder: (context, value, _) {
        return ActionToolbar(
          mode: _mode,
          hasText: value.text.trim().isNotEmpty,
          isAiBusy: widget.llmService.status.isBusy,
          supportsDesktopInsert:
              widget.platformIntegrationService.supportsDesktopWindowControls,
          onCopy: () => _handleCopy(_outputController.text),
          onShare: _handleShare,
          onInsertText: _handleDesktopInsert,
          onRunAiTask: _runAiTask,
          onRouteCommand: _routeAssistantCommand,
        );
      },
    );
  }

  Widget _buildAiPreviewCard() {
    return AiPreviewCard(
      task: _previewTask!,
      previewText: _aiPreviewText,
      isGenerating: widget.llmService.status.isBusy,
      onApplyReplace: () {
        _outputController.text = _aiPreviewText;
        setState(() {
          _previewTask = null;
          _aiPreviewText = '';
        });
      },
      onCopyPreview: () => _handleCopy(_aiPreviewText),
      onDiscard: () {
        setState(() {
          _previewTask = null;
          _aiPreviewText = '';
        });
      },
    );
  }
}
