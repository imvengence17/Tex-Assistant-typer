import 'package:flutter/material.dart';

import '../../ai/ai_status.dart';
import '../../app/theme.dart';
import '../../audio/recording_models.dart';
import '../../speech/speech_status.dart';

/// Top status bar displaying connectivity, microphone, model, and utility controls.
class VoxStatusBar extends StatelessWidget {
  const VoxStatusBar({
    super.key,
    required this.isDeviceOnline,
    required this.offlineOnlyMode,
    required this.permissionState,
    required this.recordingState,
    required this.speechStatus,
    required this.aiStatus,
    required this.clipCount,
    required this.showDesktopControls,
    required this.isAlwaysOnTop,
    required this.isCompactMode,
    required this.onToggleAlwaysOnTop,
    required this.onToggleCompactMode,
    required this.onMicStatusTap,
    required this.onSpeechStatusTap,
    required this.onLlmStatusTap,
    required this.onOpenHistory,
    required this.onOpenCharacterSettings,
    required this.onOpenSettings,
  });

  final bool isDeviceOnline;
  final bool offlineOnlyMode;
  final MicPermissionState permissionState;
  final RecordingState recordingState;
  final SpeechEngineStatus speechStatus;
  final LocalAiStatus aiStatus;
  final int clipCount;
  final bool showDesktopControls;
  final bool isAlwaysOnTop;
  final bool isCompactMode;
  final VoidCallback onToggleAlwaysOnTop;
  final VoidCallback onToggleCompactMode;
  final VoidCallback onMicStatusTap;
  final VoidCallback onSpeechStatusTap;
  final VoidCallback onLlmStatusTap;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenCharacterSettings;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final effectiveOnline = isDeviceOnline && !offlineOnlyMode;
    final speechColor = switch (speechStatus.state) {
      SpeechEngineState.ready => VoxPilotTheme.successGreen,
      SpeechEngineState.downloading ||
      SpeechEngineState.transcribing => VoxPilotTheme.accent,
      SpeechEngineState.error => VoxPilotTheme.recordingRed,
      _ => VoxPilotTheme.warningAmber,
    };

    final llmColor = switch (aiStatus.state) {
      LocalLlmState.ready => VoxPilotTheme.successGreen,
      LocalLlmState.downloading ||
      LocalLlmState.loading ||
      LocalLlmState.generating => VoxPilotTheme.accent,
      LocalLlmState.error => VoxPilotTheme.recordingRed,
      _ => VoxPilotTheme.warningAmber,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: VoxPilotTheme.surface,
        border: Border(bottom: BorderSide(color: VoxPilotTheme.border)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.graphic_eq_rounded,
                color: VoxPilotTheme.accent,
                size: 22,
              ),
              const SizedBox(width: 8),
              const Text(
                'VoxPilot',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: VoxPilotTheme.accentSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'v1.0',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: VoxPilotTheme.accent,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _StatusPill(
                icon: effectiveOnline ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                label: offlineOnlyMode
                    ? 'Offline-Only'
                    : (isDeviceOnline ? 'Online (Local-First)' : 'Offline'),
                color: effectiveOnline
                    ? VoxPilotTheme.successGreen
                    : VoxPilotTheme.textSecondary,
              ),
              InkWell(
                onTap: onMicStatusTap,
                borderRadius: BorderRadius.circular(999),
                child: _StatusPill(
                  icon: recordingState == RecordingState.recording
                      ? Icons.mic_rounded
                      : (permissionState.isGranted
                          ? Icons.mic_none_rounded
                          : Icons.mic_off_rounded),
                  label: recordingState == RecordingState.recording
                      ? 'Recording'
                      : permissionState.label,
                  color: recordingState == RecordingState.recording
                      ? VoxPilotTheme.recordingRed
                      : (permissionState.isGranted
                          ? VoxPilotTheme.successGreen
                          : VoxPilotTheme.warningAmber),
                ),
              ),
              InkWell(
                onTap: onSpeechStatusTap,
                borderRadius: BorderRadius.circular(999),
                child: Tooltip(
                  message: 'Tap to manage local Whisper GGML model',
                  child: _StatusPill(
                    icon: Icons.record_voice_over_rounded,
                    label: 'STT: ${speechStatus.preset.displayName}',
                    color: speechColor,
                  ),
                ),
              ),
              InkWell(
                onTap: onLlmStatusTap,
                borderRadius: BorderRadius.circular(999),
                child: Tooltip(
                  message: 'Tap to manage local LLM GGUF model',
                  child: _StatusPill(
                    icon: Icons.memory_rounded,
                    label: aiStatus.customModelPath != null
                        ? 'LLM: Custom'
                        : 'LLM: ${aiStatus.preset.displayName}',
                    color: llmColor,
                  ),
                ),
              ),
              if (showDesktopControls) ...[
                IconButton(
                  tooltip: isCompactMode ? 'Standard Size' : 'Compact Window',
                  onPressed: onToggleCompactMode,
                  icon: Icon(
                    isCompactMode
                        ? Icons.open_in_full_rounded
                        : Icons.close_fullscreen_rounded,
                    size: 19,
                    color: isCompactMode ? VoxPilotTheme.accent : null,
                  ),
                ),
                IconButton(
                  tooltip: isAlwaysOnTop ? 'Unpin Window' : 'Float Always-on-Top',
                  onPressed: onToggleAlwaysOnTop,
                  icon: Icon(
                    isAlwaysOnTop
                        ? Icons.push_pin_rounded
                        : Icons.push_pin_outlined,
                    size: 19,
                    color: isAlwaysOnTop ? VoxPilotTheme.accent : null,
                  ),
                ),
              ],
              IconButton(
                tooltip: 'Local Recordings ($clipCount)',
                onPressed: onOpenHistory,
                icon: Badge(
                  isLabelVisible: clipCount > 0,
                  label: Text('$clipCount'),
                  child: const Icon(Icons.history_rounded, size: 20),
                ),
              ),
              IconButton(
                tooltip: 'Floating Character',
                onPressed: onOpenCharacterSettings,
                icon: const Icon(Icons.face_retouching_natural_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Settings & Privacy',
                onPressed: onOpenSettings,
                icon: const Icon(Icons.tune_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: VoxPilotTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: VoxPilotTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
