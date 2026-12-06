import 'package:flutter/foundation.dart';

import '../storage/local_database_service.dart';
import 'character_state.dart';

/// User-configurable appearance, animation, voice, and positioning settings
/// for the floating character companion.
class CharacterSettings extends ChangeNotifier {
  CharacterSettings({LocalDatabaseService? database}) : _database = database;

  final LocalDatabaseService? _database;

  bool _enabled = true;
  double _size = 112.0;
  double _animationSpeed = 1.0;
  bool _floatingAnimation = true;
  bool _alwaysOnTop = true;
  bool _desktopFloatingWindow = true;
  double _positionX = 24.0;
  double _positionY = 120.0;
  bool _idleAnimation = true;
  bool _listeningAnimation = true;
  bool _thinkingAnimation = true;
  bool _answeringAnimation = true;
  bool _showOfflineIndicator = true;
  bool _voiceEnabled = true;
  bool _interactionSoundsEnabled = true;
  double _voiceVolume = 1.0;
  String? _customDefaultImagePath;
  String? _customVoicePath;
  final Map<CharacterState, String> _stateImagePaths = {};

  bool get enabled => _enabled;
  double get size => _size;
  double get animationSpeed => _animationSpeed;
  bool get floatingAnimation => _floatingAnimation;
  bool get alwaysOnTop => _alwaysOnTop;
  bool get desktopFloatingWindow => _desktopFloatingWindow;
  double get positionX => _positionX;
  double get positionY => _positionY;
  bool get idleAnimation => _idleAnimation;
  bool get listeningAnimation => _listeningAnimation;
  bool get thinkingAnimation => _thinkingAnimation;
  bool get answeringAnimation => _answeringAnimation;
  bool get showOfflineIndicator => _showOfflineIndicator;
  bool get voiceEnabled => _voiceEnabled;
  bool get interactionSoundsEnabled => _interactionSoundsEnabled;
  double get voiceVolume => _voiceVolume;
  String? get customDefaultImagePath => _customDefaultImagePath;
  String? get customVoicePath => _customVoicePath;
  Map<CharacterState, String> get stateImagePaths =>
      Map.unmodifiable(_stateImagePaths);

  Future<void> initialize() async {
    final db = _database;
    if (db == null) return;
    await db.initialize();
    final map = await db.loadAllSettings();

    _enabled = _parseBool(map['char_enabled'], fallback: true);
    _size = (double.tryParse(map['char_size'] ?? '') ?? 112.0).clamp(64.0, 240.0);
    _animationSpeed =
        (double.tryParse(map['char_anim_speed'] ?? '') ?? 1.0).clamp(0.0, 2.5);
    _floatingAnimation = _parseBool(map['char_floating'], fallback: true);
    _alwaysOnTop = _parseBool(map['char_always_on_top'], fallback: true);
    _desktopFloatingWindow =
        _parseBool(map['char_desktop_window'], fallback: true);
    _positionX = double.tryParse(map['char_pos_x'] ?? '') ?? 24.0;
    _positionY = double.tryParse(map['char_pos_y'] ?? '') ?? 120.0;
    _idleAnimation = _parseBool(map['char_idle_anim'], fallback: true);
    _listeningAnimation =
        _parseBool(map['char_listening_anim'], fallback: true);
    _thinkingAnimation = _parseBool(map['char_thinking_anim'], fallback: true);
    _answeringAnimation =
        _parseBool(map['char_answering_anim'], fallback: true);
    _showOfflineIndicator =
        _parseBool(map['char_offline_indicator'], fallback: true);
    _voiceEnabled = _parseBool(map['char_voice_enabled'], fallback: true);
    _interactionSoundsEnabled =
        _parseBool(map['char_sfx_enabled'], fallback: true);
    _voiceVolume =
        (double.tryParse(map['char_voice_volume'] ?? '') ?? 1.0).clamp(0.0, 1.0);

    final defPath = map['char_default_image'];
    _customDefaultImagePath =
        (defPath != null && defPath.isNotEmpty) ? defPath : null;

    final voicePath = map['char_voice_path'];
    _customVoicePath =
        (voicePath != null && voicePath.isNotEmpty) ? voicePath : null;

    for (final state in CharacterState.values) {
      final path = map['char_image_${state.name}'];
      if (path != null && path.isNotEmpty) {
        _stateImagePaths[state] = path;
      }
    }
    notifyListeners();
  }

  void setEnabled(bool value) {
    if (_enabled == value) return;
    _enabled = value;
    _persist('char_enabled', value.toString());
    notifyListeners();
  }

  void setSize(double value) {
    final clamped = value.clamp(64.0, 240.0);
    if (_size == clamped) return;
    _size = clamped;
    _persist('char_size', clamped.toStringAsFixed(1));
    notifyListeners();
  }

  void setAnimationSpeed(double value) {
    final clamped = value.clamp(0.0, 2.5);
    if (_animationSpeed == clamped) return;
    _animationSpeed = clamped;
    _persist('char_anim_speed', clamped.toStringAsFixed(2));
    notifyListeners();
  }

  void setFloatingAnimation(bool value) {
    if (_floatingAnimation == value) return;
    _floatingAnimation = value;
    _persist('char_floating', value.toString());
    notifyListeners();
  }

  void setAlwaysOnTop(bool value) {
    if (_alwaysOnTop == value) return;
    _alwaysOnTop = value;
    _persist('char_always_on_top', value.toString());
    notifyListeners();
  }

  void setDesktopFloatingWindow(bool value) {
    if (_desktopFloatingWindow == value) return;
    _desktopFloatingWindow = value;
    _persist('char_desktop_window', value.toString());
    notifyListeners();
  }

  void setPosition(double x, double y) {
    _positionX = x;
    _positionY = y;
    _persist('char_pos_x', x.toStringAsFixed(1));
    _persist('char_pos_y', y.toStringAsFixed(1));
    notifyListeners();
  }

  void setIdleAnimation(bool value) {
    if (_idleAnimation == value) return;
    _idleAnimation = value;
    _persist('char_idle_anim', value.toString());
    notifyListeners();
  }

  void setListeningAnimation(bool value) {
    if (_listeningAnimation == value) return;
    _listeningAnimation = value;
    _persist('char_listening_anim', value.toString());
    notifyListeners();
  }

  void setThinkingAnimation(bool value) {
    if (_thinkingAnimation == value) return;
    _thinkingAnimation = value;
    _persist('char_thinking_anim', value.toString());
    notifyListeners();
  }

  void setAnsweringAnimation(bool value) {
    if (_answeringAnimation == value) return;
    _answeringAnimation = value;
    _persist('char_answering_anim', value.toString());
    notifyListeners();
  }

  void setShowOfflineIndicator(bool value) {
    if (_showOfflineIndicator == value) return;
    _showOfflineIndicator = value;
    _persist('char_offline_indicator', value.toString());
    notifyListeners();
  }

  void setVoiceEnabled(bool value) {
    if (_voiceEnabled == value) return;
    _voiceEnabled = value;
    _persist('char_voice_enabled', value.toString());
    notifyListeners();
  }

  void setInteractionSoundsEnabled(bool value) {
    if (_interactionSoundsEnabled == value) return;
    _interactionSoundsEnabled = value;
    _persist('char_sfx_enabled', value.toString());
    notifyListeners();
  }

  void setVoiceVolume(double value) {
    final clamped = value.clamp(0.0, 1.0);
    if (_voiceVolume == clamped) return;
    _voiceVolume = clamped;
    _persist('char_voice_volume', clamped.toStringAsFixed(2));
    notifyListeners();
  }

  void setCustomDefaultImagePath(String? path) {
    final trimmed = path?.trim();
    _customDefaultImagePath =
        (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    _persist('char_default_image', _customDefaultImagePath ?? '');
    notifyListeners();
  }

  void setCustomVoicePath(String? path) {
    final trimmed = path?.trim();
    _customVoicePath = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    _persist('char_voice_path', _customVoicePath ?? '');
    notifyListeners();
  }

  void setStateImagePath(CharacterState state, String? path) {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _stateImagePaths.remove(state);
      _persist('char_image_${state.name}', '');
    } else {
      _stateImagePaths[state] = trimmed;
      _persist('char_image_${state.name}', trimmed);
    }
    notifyListeners();
  }

  bool isAnimationEnabledFor(CharacterState state) {
    if (_animationSpeed <= 0.0) return false;
    return switch (state) {
      CharacterState.idle || CharacterState.offline => _idleAnimation,
      CharacterState.listening => _listeningAnimation,
      CharacterState.processing || CharacterState.thinking => _thinkingAnimation,
      CharacterState.answering => _answeringAnimation,
      CharacterState.error => true,
    };
  }

  void _persist(String key, String value) {
    _database?.saveSetting(key, value);
  }

  bool _parseBool(String? raw, {required bool fallback}) {
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return fallback;
  }
}
