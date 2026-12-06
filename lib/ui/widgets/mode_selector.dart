import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../routing/assistant_mode.dart';

/// Allows switching explicitly between Dictation and Assistant modes.
class ModeSelector extends StatelessWidget {
  const ModeSelector({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
  });

  final AssistantMode selectedMode;
  final ValueChanged<AssistantMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<AssistantMode>(
              segments: const [
                ButtonSegment<AssistantMode>(
                  value: AssistantMode.dictation,
                  icon: Icon(Icons.record_voice_over_rounded, size: 18),
                  label: Text('Dictation Mode'),
                ),
                ButtonSegment<AssistantMode>(
                  value: AssistantMode.assistant,
                  icon: Icon(Icons.assistant_rounded, size: 18),
                  label: Text('Assistant Mode'),
                ),
              ],
              selected: {selectedMode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  onModeChanged(selection.first);
                }
              },
            ),
            const SizedBox(height: 10),
            Text(
              selectedMode.description,
              style: const TextStyle(
                fontSize: 12.5,
                color: VoxPilotTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
