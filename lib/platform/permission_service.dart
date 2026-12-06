import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../audio/recording_models.dart';

/// Handles microphone permission checks and requests across Windows, Android, and iOS.
class PermissionService {
  PermissionService({AudioRecorder? recorder})
      : _recorder = recorder ?? AudioRecorder();

  final AudioRecorder _recorder;

  Future<MicPermissionState> checkMicrophonePermission() async {
    if (kIsWeb) return MicPermissionState.unsupported;

    if (Platform.isAndroid || Platform.isIOS) {
      final status = await Permission.microphone.status;
      return _mapPermissionStatus(status);
    }

    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      try {
        final hasPerm = await _recorder.hasPermission();
        return hasPerm ? MicPermissionState.granted : MicPermissionState.denied;
      } catch (_) {
        return MicPermissionState.unsupported;
      }
    }

    return MicPermissionState.unsupported;
  }

  Future<MicPermissionState> requestMicrophonePermission() async {
    if (kIsWeb) return MicPermissionState.unsupported;

    if (Platform.isAndroid || Platform.isIOS) {
      final status = await Permission.microphone.request();
      return _mapPermissionStatus(status);
    }

    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      try {
        final hasPerm = await _recorder.hasPermission();
        return hasPerm ? MicPermissionState.granted : MicPermissionState.denied;
      } catch (_) {
        return MicPermissionState.unsupported;
      }
    }

    return MicPermissionState.unsupported;
  }

  Future<bool> openSystemSettings() async {
    if (kIsWeb) return false;
    return openAppSettings();
  }

  MicPermissionState _mapPermissionStatus(PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return MicPermissionState.granted;
    }
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermissionState.permanentlyDenied;
    }
    return MicPermissionState.denied;
  }
}
