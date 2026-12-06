/// Represents the active interaction mode of VoxPilot.
enum AssistantMode {
  dictation(
    label: 'Dictation',
    description: 'Capture speech locally, review raw transcript, edit, and export.',
  ),
  assistant(
    label: 'Assistant',
    description:
        'Route validated commands (correct, rewrite, summarize, ask AI, allowlisted apps, and labeled online searches).',
  );

  const AssistantMode({
    required this.label,
    required this.description,
  });

  final String label;
  final String description;
}
