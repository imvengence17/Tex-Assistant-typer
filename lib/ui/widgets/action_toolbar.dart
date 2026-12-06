import 'package:flutter/material.dart';

import '../../ai/prompt_manager.dart';
import '../../app/theme.dart';
import '../../routing/assistant_mode.dart';

/// Action bar with Copy/Share, local AI transforms, and Assistant command routing.
class ActionToolbar extends StatelessWidget {
  const ActionToolbar({
    super.key,
    required this.mode,
    required this.hasText,
    required this.isAiBusy,
    required this.supportsDesktopInsert,
    required this.onCopy,
    required this.onShare,
    required this.onInsertText,
    required this.onRunAiTask,
    required this.onRouteCommand,
  });

  final AssistantMode mode;
  final bool hasText;
  final bool isAiBusy;
  final bool supportsDesktopInsert;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onInsertText;
  final ValueChanged<TextTransformTask> onRunAiTask;
  final VoidCallback onRouteCommand;

  @override
  Widget build(BuildContext context) {
    final canRunAi = hasText && !isAiBusy;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (mode == AssistantMode.assistant)
              Tooltip(
                message: 'Shortcut: Ctrl+Enter',
                child: FilledButton.icon(
                  onPressed: canRunAi ? onRouteCommand : null,
                  icon: const Icon(Icons.route_rounded, size: 18),
                  label: const Text('Run Command'),
                ),
              ),
            Tooltip(
              message: 'Shortcut: Ctrl+Shift+C',
              child: FilledButton.icon(
                onPressed: hasText ? onCopy : null,
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('Copy'),
              ),
            ),
            OutlinedButton.icon(
              onPressed: hasText ? onShare : null,
              icon: const Icon(Icons.share_rounded, size: 18),
              label: const Text('Share'),
            ),
            OutlinedButton.icon(
              onPressed:
                  canRunAi ? () => onRunAiTask(TextTransformTask.correct) : null,
              icon: const Icon(Icons.spellcheck_rounded, size: 18),
              label: const Text('Correct'),
            ),
            PopupMenuButton<TextTransformTask>(
              enabled: canRunAi,
              tooltip: 'Rewrite style',
              onSelected: onRunAiTask,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: TextTransformTask.rewriteProfessional,
                  child: Text('Professional'),
                ),
                PopupMenuItem(
                  value: TextTransformTask.rewriteCasual,
                  child: Text('Casual'),
                ),
                PopupMenuItem(
                  value: TextTransformTask.rewriteConcise,
                  child: Text('Concise'),
                ),
                PopupMenuItem(
                  value: TextTransformTask.rewriteExpanded,
                  child: Text('Expanded'),
                ),
              ],
              child: IgnorePointer(
                child: OutlinedButton.icon(
                  onPressed: canRunAi ? () {} : null,
                  icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                  label: const Text('Rewrite ▾'),
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: canRunAi
                  ? () => onRunAiTask(TextTransformTask.summarize)
                  : null,
              icon: const Icon(Icons.summarize_rounded, size: 18),
              label: const Text('Summarize'),
            ),
            OutlinedButton.icon(
              onPressed: canRunAi
                  ? () => onRunAiTask(TextTransformTask.answerQuestion)
                  : null,
              icon: const Icon(Icons.question_answer_rounded, size: 18),
              label: const Text('Ask AI'),
            ),
            if (supportsDesktopInsert)
              Tooltip(
                message: 'Copy text to clipboard for safe Ctrl+V insertion',
                child: OutlinedButton.icon(
                  onPressed: hasText ? onInsertText : null,
                  icon: const Icon(Icons.input_rounded, size: 18),
                  label: const Text('Insert (Paste Ready)'),
                ),
              )
            else
              Tooltip(
                message: 'Use Share or Copy on mobile',
                child: OutlinedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.input_rounded, size: 16),
                  label: const Text('Insert (Desktop)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: VoxPilotTheme.textSecondary,
                    disabledForegroundColor:
                        VoxPilotTheme.textSecondary.withValues(alpha: 0.6),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
