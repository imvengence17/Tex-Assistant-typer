import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../audio/recording_models.dart';

/// Microphone capture controls, live duration, level meter, and permission prompt.
class RecordControls extends StatelessWidget {
  const RecordControls({
    super.key,
    required this.permissionState,
    required this.recordingState,
    required this.elapsed,
    required this.normalizedLevel,
    required this.errorMessage,
    required this.onRecordOrStop,
    required this.onPauseOrResume,
    required this.onRequestPermission,
    required this.onOpenSettings,
  });

  final MicPermissionState permissionState;
  final RecordingState recordingState;
  final Duration elapsed;
  final double normalizedLevel;
  final String? errorMessage;
  final VoidCallback onRecordOrStop;
  final VoidCallback onPauseOrResume;
  final VoidCallback onRequestPermission;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final isRecording = recordingState == RecordingState.recording;
    final isPaused = recordingState == RecordingState.paused;
    final isActive = isRecording || isPaused;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isRecording
                      ? 'Listening Locally...'
                      : (isPaused ? 'Recording Paused' : 'Voice Capture'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _formatDuration(elapsed),
                  style: TextStyle(
                    fontSize: 15,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w600,
                    color: isRecording
                        ? VoxPilotTheme.recordingRed
                        : VoxPilotTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: isRecording ? normalizedLevel.clamp(0.05, 1.0) : 0.0,
                minHeight: 8,
                backgroundColor: VoxPilotTheme.surfaceElevated,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isRecording
                      ? VoxPilotTheme.recordingRed
                      : VoxPilotTheme.accent,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: onRecordOrStop,
                  style: FilledButton.styleFrom(
                    backgroundColor: isActive
                        ? VoxPilotTheme.recordingRed
                        : VoxPilotTheme.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: Icon(
                    isActive ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 22,
                  ),
                  label: Text(
                    isActive ? 'Stop Recording' : 'Record',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isActive) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: onPauseOrResume,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: Icon(
                      isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                    ),
                    label: Text(isPaused ? 'Resume' : 'Pause'),
                  ),
                ],
              ],
            ),
            if (!permissionState.isGranted) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: VoxPilotTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: VoxPilotTheme.warningAmber.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: VoxPilotTheme.warningAmber,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        permissionState == MicPermissionState.permanentlyDenied
                            ? 'Microphone access is blocked. Enable it in system settings.'
                            : 'Microphone permission is required for local audio capture.',
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: permissionState ==
                              MicPermissionState.permanentlyDenied
                          ? onOpenSettings
                          : onRequestPermission,
                      child: Text(
                        permissionState == MicPermissionState.permanentlyDenied
                            ? 'Settings'
                            : 'Allow Mic',
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                errorMessage!,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: VoxPilotTheme.recordingRed,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
