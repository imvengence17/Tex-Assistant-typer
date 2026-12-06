import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../platform/permission_service.dart';
import '../settings/app_settings.dart';
import '../storage/local_recording_store.dart';
import 'recording_models.dart';

/// Coordinates local-only audio capture, permissions, and clip history.
class AudioRecorderService extends ChangeNotifier {
  AudioRecorderService({
    AudioRecorder? recorder,
    PermissionService? permissionService,
    LocalRecordingStore? recordingStore,
    AppSettings? settings,
  })  : _recorder = recorder ?? AudioRecorder(),
        _permissionService = permissionService ?? PermissionService(),
        _recordingStore = recordingStore ?? LocalRecordingStore(),
        _settings = settings ?? AppSettings();

  final AudioRecorder _recorder;
  final PermissionService _permissionService;
  final LocalRecordingStore _recordingStore;
  final AppSettings _settings;

  MicPermissionState _permissionState = MicPermissionState.unknown;
  RecordingState _recordingState = RecordingState.idle;
  Duration _elapsed = Duration.zero;
  double _normalizedLevel = 0.0;
  String? _errorMessage;
  String? _activeFilePath;
  final List<AudioRecordingClip> _clips = [];

  Timer? _durationTimer;
  Timer? _amplitudeTimer;

  MicPermissionState get permissionState => _permissionState;
  RecordingState get recordingState => _recordingState;
  Duration get elapsed => _elapsed;
  double get normalizedLevel => _normalizedLevel;
  String? get errorMessage => _errorMessage;
  List<AudioRecordingClip> get clips => List.unmodifiable(_clips);
  AudioRecordingClip? get latestClip => _clips.isEmpty ? null : _clips.first;

  bool get isRecording => _recordingState == RecordingState.recording;
  bool get isPaused => _recordingState == RecordingState.paused;
  bool get isActive => isRecording || isPaused;

  Future<void> initialize() async {
    _permissionState = await _permissionService.checkMicrophonePermission();
    notifyListeners();
  }

  Future<MicPermissionState> requestPermission() async {
    _errorMessage = null;
    _permissionState = await _permissionService.requestMicrophonePermission();
    notifyListeners();
    return _permissionState;
  }

  Future<bool> openPermissionSettings() {
    return _permissionService.openSystemSettings();
  }

  Future<bool> startRecording() async {
    _errorMessage = null;

    if (!_permissionState.isGranted) {
      await requestPermission();
    }

    if (!_permissionState.isGranted) {
      _errorMessage = _permissionState == MicPermissionState.permanentlyDenied
          ? 'Microphone permission is blocked. Open system settings to enable it.'
          : 'Microphone permission is required to record audio.';
      notifyListeners();
      return false;
    }

    try {
      final filePath = await _recordingStore.createNewRecordingPath();
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          sampleRate: 16000,
          numChannels: 1,
        ),
        path: filePath,
      );

      _activeFilePath = filePath;
      _elapsed = Duration.zero;
      _normalizedLevel = 0.0;
      _recordingState = RecordingState.recording;
      _startTimers();
      notifyListeners();
      return true;
    } catch (error) {
      _recordingState = RecordingState.error;
      _errorMessage = 'Failed to start recording: $error';
      notifyListeners();
      return false;
    }
  }

  Future<void> pauseRecording() async {
    if (!isRecording) return;
    try {
      await _recorder.pause();
      _recordingState = RecordingState.paused;
      _normalizedLevel = 0.0;
      _stopTimers();
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Failed to pause recording: $error';
      notifyListeners();
    }
  }

  Future<void> resumeRecording() async {
    if (!isPaused) return;
    try {
      await _recorder.resume();
      _recordingState = RecordingState.recording;
      _startTimers();
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Failed to resume recording: $error';
      notifyListeners();
    }
  }

  Future<AudioRecordingClip?> stopRecording() async {
    if (!isActive) return null;

    _stopTimers();
    try {
      final path = await _recorder.stop() ?? _activeFilePath;
      final recordedDuration = _elapsed;
      _recordingState = RecordingState.idle;
      _normalizedLevel = 0.0;
      _activeFilePath = null;

      if (path == null) {
        notifyListeners();
        return null;
      }

      final size = await _recordingStore.getFileSize(path);
      final clip = AudioRecordingClip(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        filePath: path,
        createdAt: DateTime.now(),
        duration: recordedDuration,
        fileSizeBytes: size,
      );

      if (_settings.saveRecordingsLocally) {
        _clips.insert(0, clip);
      } else {
        await _recordingStore.deleteClip(clip);
      }

      notifyListeners();
      return clip;
    } catch (error) {
      _recordingState = RecordingState.error;
      _errorMessage = 'Failed to stop recording: $error';
      notifyListeners();
      return null;
    }
  }

  Future<void> deleteClip(AudioRecordingClip clip) async {
    await _recordingStore.deleteClip(clip);
    _clips.removeWhere((item) => item.id == clip.id);
    notifyListeners();
  }

  Future<int> clearAllClips() async {
    final count = await _recordingStore.deleteAllRecordings();
    _clips.clear();
    notifyListeners();
    return count;
  }

  void _startTimers() {
    _stopTimers();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _elapsed += const Duration(seconds: 1);
      notifyListeners();
    });

    _amplitudeTimer = Timer.periodic(
      const Duration(milliseconds: 120),
      (_) async {
        try {
          final amp = await _recorder.getAmplitude();
          final clampedDb = amp.current.clamp(-60.0, 0.0);
          _normalizedLevel = math.max(0.0, (clampedDb + 60.0) / 60.0);
          notifyListeners();
        } catch (_) {}
      },
    );
  }

  void _stopTimers() {
    _durationTimer?.cancel();
    _durationTimer = null;
    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;
  }

  @override
  void dispose() {
    _stopTimers();
    _recorder.dispose();
    super.dispose();
  }
}
