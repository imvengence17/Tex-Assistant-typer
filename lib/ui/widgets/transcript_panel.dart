import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../audio/recording_models.dart';
import '../../routing/assistant_mode.dart';
import '../../speech/speech_status.dart';

/// Displays the preserved raw transcript, local Whisper status, and editable output.
class TranscriptPanel extends StatelessWidget {
  const TranscriptPanel({
    super.key,
    required this.mode,
    required this.latestClip,
    required this.speechStatus,
    required this.rawTranscript,
    required this.outputController,
    required this.onTranscribeLatest,
    required this.onManageSpeechModel,
    required this.onUseRawAsOutput,
    required this.onAppendRawToOutput,
    required this.onClearOutput,
  });

  final AssistantMode mode;
  final AudioRecordingClip? latestClip;
  final SpeechEngineStatus speechStatus;
  final String rawTranscript;
  final TextEditingController outputController;
  final VoidCallback onTranscribeLatest;
  final VoidCallback onManageSpeechModel;
  final VoidCallback onUseRawAsOutput;
  final VoidCallback onAppendRawToOutput;
  final VoidCallback onClearOutput;

  @override
  Widget build(BuildContext context) {
    final isTranscribing = speechStatus.state == SpeechEngineState.transcribing;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Transcript & Editable Output',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: outputController,
                  builder: (context, value, _) {
                    final hasText = value.text.isNotEmpty;
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${value.text.length} chars',
                          style: const TextStyle(
                            fontSize: 12,
                            color: VoxPilotTheme.textSecondary,
                          ),
                        ),
                        if (hasText) ...[
                          const SizedBox(width: 4),
                          TextButton(
                            onPressed: onClearOutput,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            child: const Text('Clear'),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: VoxPilotTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VoxPilotTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.subtitles_outlined,
                        size: 16,
                        color: VoxPilotTheme.accent,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Raw Transcript (Preserved)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!speechStatus.isReady && !isTranscribing)
                        TextButton(
                          onPressed: onManageSpeechModel,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Setup Whisper'),
                        )
                      else if (latestClip != null && !isTranscribing)
                        TextButton(
                          onPressed: onTranscribeLatest,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text('Transcribe'),
                        ),
                    ],
                  ),
                  if (isTranscribing) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: speechStatus.progressPercent > 0
                          ? speechStatus.progressPercent / 100.0
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Transcribing locally with ${speechStatus.preset.displayName} (${speechStatus.progressPercent}%)...',
                      style: const TextStyle(
                        fontSize: 12,
                        color: VoxPilotTheme.textSecondary,
                      ),
                    ),
                  ] else if (rawTranscript.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SelectableText(
                      rawTranscript,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: onUseRawAsOutput,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.edit_note_rounded, size: 16),
                          label: const Text('Replace Output'),
                        ),
                        TextButton.icon(
                          onPressed: onAppendRawToOutput,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Append'),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Text(
                      !speechStatus.isReady
                          ? 'Local Whisper model (${speechStatus.preset.displayName}) is not installed yet. Tap "Setup Whisper" to download or load it offline.'
                          : (latestClip == null
                              ? 'Record audio to transcribe locally with ${speechStatus.preset.displayName}.'
                              : 'Latest clip (${latestClip!.formattedDuration}, ${latestClip!.formattedSize}) ready. Tap "Transcribe" to run local Whisper.'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VoxPilotTheme.textSecondary,
                      ),
                    ),
                  ],
                  if (speechStatus.errorMessage != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      speechStatus.errorMessage!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: VoxPilotTheme.recordingRed,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: outputController,
              maxLines: 8,
              minLines: 4,
              decoration: InputDecoration(
                hintText: mode == AssistantMode.dictation
                    ? 'Editable output: transcripts appear here when output is empty, and your manual edits are never silently overwritten.'
                    : 'Editable output: review or edit your transcribed command or note.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
