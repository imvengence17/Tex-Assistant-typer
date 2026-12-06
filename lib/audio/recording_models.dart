/// Represents the current microphone permission state.
enum MicPermissionState {
  unknown('Checking...'),
  granted('Mic Ready'),
  denied('Permission Needed'),
  permanentlyDenied('Blocked in Settings'),
  unsupported('Unsupported');

  const MicPermissionState(this.label);
  final String label;

  bool get isGranted => this == MicPermissionState.granted;
}

/// Represents the current audio capture state.
enum RecordingState {
  idle,
  recording,
  paused,
  error,
}

/// Metadata for a locally captured audio recording.
class AudioRecordingClip {
  const AudioRecordingClip({
    required this.id,
    required this.filePath,
    required this.createdAt,
    required this.duration,
    required this.fileSizeBytes,
  });

  final String id;
  final String filePath;
  final DateTime createdAt;
  final Duration duration;
  final int fileSizeBytes;

  String get formattedDuration {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get formattedSize {
    if (fileSizeBytes < 1024) return '$fileSizeBytes B';
    if (fileSizeBytes < 1024 * 1024) {
      return '${(fileSizeBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}
