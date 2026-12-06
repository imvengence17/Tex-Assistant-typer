import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../routing/command_models.dart';
import 'browser_workflow_service.dart';

/// Handles platform-scoped native integrations across Android, Windows, and iOS.
class PlatformIntegrationService {
  PlatformIntegrationService({
    BrowserWorkflowService? browserWorkflowService,
    MethodChannel? channel,
  })  : _browserWorkflowService =
            browserWorkflowService ?? BrowserWorkflowService(),
        _channel = channel ?? const MethodChannel('com.voxpilot/platform');

  final BrowserWorkflowService _browserWorkflowService;
  final MethodChannel _channel;

  bool get supportsDesktopWindowControls => !kIsWeb && Platform.isWindows;

  Future<bool> launchAllowedApp(AllowedAppTarget target) async {
    if (!kIsWeb &&
        (Platform.isAndroid || Platform.isWindows || Platform.isIOS)) {
      try {
        final launched = await _channel.invokeMethod<bool>(
          'launchAllowlistedApp',
          {'appId': target.id},
        );
        if (launched == true) return true;
      } on PlatformException {
        // Fall through to web fallback if available.
      } on MissingPluginException {
        // Unit tests or unsupported hosts without the channel.
      }
    }

    return _browserWorkflowService.openAllowedTarget(target);
  }

  Future<bool> setAlwaysOnTop(bool enabled) async {
    if (!supportsDesktopWindowControls) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setAlwaysOnTop',
        {'enabled': enabled},
      );
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> setCompactMode(bool compact) async {
    if (!supportsDesktopWindowControls) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setCompactMode',
        {'compact': compact},
      );
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Types [text] directly into the currently focused external application on
  /// Windows (via Win32 SendInput) when available.
  Future<bool> insertTextToActiveApp(String text) async {
    if (text.trim().isEmpty || !supportsDesktopWindowControls) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'insertTextToActiveApp',
        {'text': text},
      );
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android's On-Screen Keyboard settings so the user can enable
  /// VoxPilot Voice Keyboard.
  Future<bool> openInputMethodSettings() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openInputMethodSettings');
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens Android's system keyboard picker dialog.
  Future<bool> showInputMethodPicker() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('showInputMethodPicker');
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Returns true on Android if VoxPilot Voice Keyboard is enabled in system settings.
  Future<bool> isVoxPilotImeEnabled() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('isVoxPilotImeEnabled');
      return ok == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
