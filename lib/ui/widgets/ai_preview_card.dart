import 'package:flutter/material.dart';

import '../../ai/prompt_manager.dart';
import '../../app/theme.dart';

/// Displays local AI output in a preview before replacing the user's editable text.
class AiPreviewCard extends StatelessWidget {
  const AiPreviewCard({
    super.key,
    required this.task,
    required this.previewText,
    required this.isGenerating,
    required this.onApplyReplace,
    required this.onCopyPreview,
    required this.onDiscard,
  });

  final TextTransformTask task;
  final String previewText;
  final bool isGenerating;
  final VoidCallback onApplyReplace;
  final VoidCallback onCopyPreview;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 18,
                  color: VoxPilotTheme.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'AI Preview • ${task.label}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (!isGenerating)
                  IconButton(
                    tooltip: 'Discard preview',
                    onPressed: onDiscard,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
            if (isGenerating) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: VoxPilotTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: VoxPilotTheme.border),
              ),
              child: SelectableText(
                previewText.isEmpty && isGenerating
                    ? 'Generating locally...'
                    : previewText,
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            if (!isGenerating && previewText.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: onApplyReplace,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Apply to Output'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onCopyPreview,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('Copy Preview'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
