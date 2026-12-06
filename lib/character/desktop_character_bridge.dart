import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'character_asset_manager.dart';
import 'character_settings.dart';
import 'character_state_manager.dart';

/// Synchronizes [CharacterStateManager] and [CharacterSettings] with the
/// native transparent floating character window on Windows desktop.
class DesktopCharacterBridge {
  DesktopCharacterBridge({
    required CharacterStateManager stateManager,
    required CharacterSettings settings,
    required CharacterAssetManager assetManager,
    required VoidCallback onCharacterClicked,
    required VoidCallback onCharacterToggleMic,
    required VoidCallback onCharacterHover,
    MethodChannel? channel,
  })  : _stateManager = stateManager,
        _settings = settings,
        _assetManager = assetManager,
        _onCharacterClicked = onCharacterClicked,
        _onCharacterToggleMic = onCharacterToggleMic,
        _onCharacterHover = onCharacterHover,
        _channel = channel ?? const MethodChannel('com.voxpilot/character');

  final CharacterStateManager _stateManager;
  final CharacterSettings _settings;
  final CharacterAssetManager _assetManager;
  final VoidCallback _onCharacterClicked;
  final VoidCallback _onCharacterToggleMic;
  final VoidCallback _onCharacterHover;
  final MethodChannel _channel;

  bool _started = false;

  bool get isSupported => !kIsWeb && Platform.isWindows;

  void start() {
    if (!isSupported || _started) return;
    _started = true;

    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onCharacterClicked':
          _onCharacterClicked();
        case 'onCharacterToggleMic':
          _onCharacterToggleMic();
        case 'onCharacterHover':
          _onCharacterHover();
        case 'onCharacterResized':
          final size = call.arguments as num?;
          if (size != null) {
            _settings.setSize(size.toDouble());
          }
      }
    });

    _stateManager.addListener(_sync);
    _settings.addListener(_sync);
    _sync();
  }

  Future<String> _resolveWindowsImagePath(ResolvedCharacterAsset resolved) async {
    if (resolved.filePath != null) return resolved.filePath!;
    if (resolved.assetPath != null) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final normalized =
          resolved.assetPath!.replaceAll('/', Platform.pathSeparator);
      final bundledPath =
          '$exeDir${Platform.pathSeparator}data${Platform.pathSeparator}flutter_assets${Platform.pathSeparator}$normalized';
      if (await File(bundledPath).exists()) {
        return bundledPath;
      }
    }
    return '';
  }

  Future<void> _sync() async {
    if (!isSupported) return;
    final state = _stateManager.state;
    final resolved = await _assetManager.resolveForState(state, _settings);
    final imagePath = await _resolveWindowsImagePath(resolved);

    try {
      await _channel.invokeMethod('updateCharacterWindow', {
        'visible': _settings.enabled && _settings.desktopFloatingWindow,
        'size': _settings.size.round(),
        'alwaysOnTop': _settings.alwaysOnTop,
        'floatingAnimation': _settings.floatingAnimation,
        'animationSpeed': _settings.isAnimationEnabledFor(state)
            ? _settings.animationSpeed
            : 0.0,
        'state': state.name,
        'imagePath': imagePath,
        'showOfflineIndicator': _settings.showOfflineIndicator,
        'isOffline': _stateManager.isOffline,
        'isSpeaking': _stateManager.isVoiceSpeaking,
        'speechLevel': _stateManager.speechLevel,
      });
    } on MissingPluginException {
      // Ignored in tests or hosts without the channel.
    } on PlatformException {
      // Keep app responsive even if window update fails.
    }
  }

  void dispose() {
    if (!_started) return;
    _stateManager.removeListener(_sync);
    _settings.removeListener(_sync);
    _channel.setMethodCallHandler(null);
    _started = false;
  }
}
