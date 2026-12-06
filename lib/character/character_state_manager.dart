import 'dart:async';

import 'package:flutter/foundation.dart';

import '../ai/ai_status.dart';
import '../ai/local_llm_service.dart';
import '../audio/audio_recorder_service.dart';
import '../audio/recording_models.dart';
import '../platform/connectivity_service.dart';
import '../settings/app_settings.dart';
import '../speech/speech_status.dart';
import '../speech/whisper_speech_service.dart';
import 'character_state.dart';

/// Observes VoxPilot's audio, speech, AI, and connectivity services to drive
/// [CharacterState] transitions without embedding animation logic inside AI modules.
class CharacterStateManager extends ChangeNotifier {
  CharacterStateManager({
    required AudioRecorderService recorderService,
    required WhisperSpeechService speechService,
    required LocalLlmService llmService,
    required ConnectivityService connectivityService,
    required AppSettings appSettings,
    Duration answerDisplayDuration = const Duration(seconds: 3),
  })  : _recorderService = recorderService,
        _speechService = speechService,
        _llmService = llmService,
        _connectivityService = connectivityService,
        _appSettings = appSettings,
        _answerDisplayDuration = answerDisplayDuration {
    _recorderService.addListener(_recomputeState);
    _speechService.addListener(_recomputeState);
    _llmService.addListener(_recomputeState);
    _connectivityService.addListener(_recomputeState);
    _appSettings.addListener(_recomputeState);
    _recomputeState();
  }

  final AudioRecorderService _recorderService;
  final WhisperSpeechService _speechService;
  final LocalLlmService _llmService;
  final ConnectivityService _connectivityService;
  final AppSettings _appSettings;
  final Duration _answerDisplayDuration;

  CharacterState _state = CharacterState.idle;
  bool _showingAnswer = false;
  bool _isVoiceSpeaking = false;
  double _speechLevel = 0.0;
  Timer? _answerTimer;

  CharacterState get state => _state;
  double get audioLevel => _recorderService.normalizedLevel;
  double get speechLevel => _speechLevel;
  bool get isVoiceSpeaking => _isVoiceSpeaking;
  bool get isOffline =>
      _appSettings.offlineOnlyMode || !_connectivityService.isOnline;

  void updateVoicePlayback({
    required bool isSpeaking,
    required double speechLevel,
  }) {
    final changed =
        _isVoiceSpeaking != isSpeaking || _speechLevel != speechLevel;
    _isVoiceSpeaking = isSpeaking;
    _speechLevel = isSpeaking ? speechLevel : 0.0;
    if (changed) {
      _recomputeState();
      notifyListeners();
    }
  }

  void notifyAnswerReady() {
    _answerTimer?.cancel();
    _showingAnswer = true;
    _recomputeState();
    _answerTimer = Timer(_answerDisplayDuration, () {
      _showingAnswer = false;
      _recomputeState();
    });
  }

  void _recomputeState() {
    final CharacterState next;

    if (_recorderService.recordingState == RecordingState.recording) {
      _showingAnswer = false;
      next = CharacterState.listening;
    } else if (_speechService.status.state == SpeechEngineState.transcribing) {
      _showingAnswer = false;
      next = CharacterState.processing;
    } else if (_llmService.status.state == LocalLlmState.loading ||
        _llmService.status.state == LocalLlmState.generating) {
      _showingAnswer = false;
      next = CharacterState.thinking;
    } else if (_recorderService.recordingState == RecordingState.error ||
        _speechService.status.state == SpeechEngineState.error ||
        _llmService.status.state == LocalLlmState.error) {
      _showingAnswer = false;
      next = CharacterState.error;
    } else if (_showingAnswer || _isVoiceSpeaking) {
      next = CharacterState.answering;
    } else if (isOffline) {
      next = CharacterState.offline;
    } else {
      next = CharacterState.idle;
    }

    if (_state != next) {
      _state = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _answerTimer?.cancel();
    _recorderService.removeListener(_recomputeState);
    _speechService.removeListener(_recomputeState);
    _llmService.removeListener(_recomputeState);
    _connectivityService.removeListener(_recomputeState);
    _appSettings.removeListener(_recomputeState);
    super.dispose();
  }
}
