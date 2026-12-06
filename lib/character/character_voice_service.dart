import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'character_settings.dart';
import 'character_state.dart';

/// Synthesized interaction sound effects generated for character actions.
enum CharacterSoundEffect {
  hover('character/sounds/hover.wav'),
  poke('character/sounds/poke.wav'),
  listenStart('character/sounds/listen_start.wav'),
  listenStop('character/sounds/listen_stop.wav'),
  thinking('character/sounds/thinking.wav'),
  answerReady('character/sounds/answer_ready.wav'),
  error('character/sounds/error.wav');

  const CharacterSoundEffect(this.assetPath);
  final String assetPath;
}

/// Plays the character's voice sample (with real-time audio-sync envelope)
/// and synthesized interaction sound effects.
class CharacterVoiceService extends ChangeNotifier {
  CharacterVoiceService({
    required CharacterSettings settings,
    AudioPlayer? voicePlayer,
    AudioPlayer? sfxPlayer,
  })  : _settings = settings,
        _player = voicePlayer ?? AudioPlayer(),
        _sfxPlayer = sfxPlayer ?? AudioPlayer() {
    _positionSub = _player.onPositionChanged.listen(_onPositionChanged);
    _completeSub = _player.onPlayerComplete.listen((_) => _handleComplete());
    _stateSub = _player.onPlayerStateChanged.listen((state) {
      if (state == PlayerState.stopped || state == PlayerState.completed) {
        _handleComplete();
      }
    });
  }

  static const String defaultVoiceAsset = 'character/voice_sample.mp3';

  static const Map<CharacterState, String> stateVoiceAssets = {
    CharacterState.idle: 'character/voice_idle.wav',
    CharacterState.listening: 'character/voice_listening.wav',
    CharacterState.processing: 'character/voice_thinking.wav',
    CharacterState.thinking: 'character/voice_thinking.wav',
    CharacterState.answering: 'character/voice_answering.wav',
    CharacterState.error: 'character/voice_error.wav',
    CharacterState.offline: 'character/voice_idle.wav',
  };

  /// Returns the state-specific voice asset derived from the character voice sample.
  static String assetForState(CharacterState state) {
    return stateVoiceAssets[state] ?? defaultVoiceAsset;
  }

  final CharacterSettings _settings;
  final AudioPlayer _player;
  final AudioPlayer _sfxPlayer;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<void>? _completeSub;
  StreamSubscription<PlayerState>? _stateSub;
  Timer? _syncTimer;
  DateTime _lastHoverSound = DateTime.fromMillisecondsSinceEpoch(0);

  bool _isSpeaking = false;
  double _speechLevel = 0.0;
  Duration _position = Duration.zero;

  bool get isSpeaking => _isSpeaking;
  double get speechLevel => _speechLevel;
  Duration get position => _position;

  /// Plays a subtle synthesized interaction sound effect if enabled.
  Future<void> playEffect(CharacterSoundEffect effect) async {
    if (!_settings.interactionSoundsEnabled) return;
    if (effect == CharacterSoundEffect.hover) {
      final now = DateTime.now();
      if (now.difference(_lastHoverSound).inMilliseconds < 400) return;
      _lastHoverSound = now;
    }

    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume((_settings.voiceVolume * 0.65).clamp(0.0, 1.0));
      await _sfxPlayer.play(AssetSource(effect.assetPath));
    } catch (error) {
      debugPrint('CharacterVoiceService SFX error: $error');
    }
  }

  Future<void> toggleVoiceSample({CharacterState? state}) async {
    if (_isSpeaking) {
      await stop();
    } else {
      await playVoiceSample(state: state);
    }
  }

  Future<void> playVoiceSample({CharacterState? state}) async {
    if (!_settings.voiceEnabled) return;

    try {
      await _player.stop();
      await _player.setVolume(_settings.voiceVolume.clamp(0.0, 1.0));

      final customPath = _settings.customVoicePath;
      if (customPath != null && customPath.isNotEmpty) {
        await _player.play(DeviceFileSource(customPath));
      } else {
        final asset = state != null ? assetForState(state) : defaultVoiceAsset;
        await _player.play(AssetSource(asset));
      }

      _isSpeaking = true;
      _position = Duration.zero;
      _startSyncTimer(state: state);
      notifyListeners();
    } catch (error) {
      debugPrint('CharacterVoiceService playback error: $error');
      _handleComplete();
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
    _handleComplete();
  }

  void _onPositionChanged(Duration pos) {
    _position = pos;
  }

  void _startSyncTimer({CharacterState? state}) {
    _syncTimer?.cancel();
    final cadence = switch (state) {
      CharacterState.listening => 22.0,
      CharacterState.answering => 20.0,
      CharacterState.thinking || CharacterState.processing => 13.0,
      CharacterState.error => 11.0,
      _ => 18.0,
    };
    _syncTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!_isSpeaking) return;
      _position += const Duration(milliseconds: 33);
      final sec = _position.inMilliseconds / 1000.0;
      final syllable = (math.sin(sec * cadence) * 0.5 + 0.5);
      final phrase = (math.sin(sec * 5.2 + 0.7) * 0.35 + 0.65);
      _speechLevel = (syllable * phrase).clamp(0.15, 1.0);
      notifyListeners();
    });
  }

  void _handleComplete() {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (_isSpeaking || _speechLevel != 0.0) {
      _isSpeaking = false;
      _speechLevel = 0.0;
      _position = Duration.zero;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _positionSub?.cancel();
    _completeSub?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    _sfxPlayer.dispose();
    super.dispose();
  }
}
