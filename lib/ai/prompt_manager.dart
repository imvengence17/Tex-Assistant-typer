/// Supported local AI text-processing and Q&A tasks.
enum TextTransformTask {
  correct(
    label: 'Correct Grammar & Spelling',
    shortLabel: 'Correct',
  ),
  rewriteProfessional(
    label: 'Rewrite • Professional',
    shortLabel: 'Professional',
  ),
  rewriteCasual(
    label: 'Rewrite • Casual',
    shortLabel: 'Casual',
  ),
  rewriteConcise(
    label: 'Rewrite • Concise',
    shortLabel: 'Concise',
  ),
  rewriteExpanded(
    label: 'Rewrite • Expanded',
    shortLabel: 'Expanded',
  ),
  summarize(
    label: 'Summarize',
    shortLabel: 'Summarize',
  ),
  answerQuestion(
    label: 'Local Q&A Answer',
    shortLabel: 'Ask AI',
  );

  const TextTransformTask({
    required this.label,
    required this.shortLabel,
  });

  final String label;
  final String shortLabel;
}

/// Builds deterministic, meaning-preserving prompts for local LLM inference.
class PromptManager {
  const PromptManager();

  String systemPromptFor(TextTransformTask task) {
    const baseRule =
        'You are VoxPilot, an offline writing assistant. '
        'Preserve the original meaning strictly. Do not invent facts, names, '
        'or details that are not present in the input. '
        'Return only the resulting text without explanations or markdown wrappers.';

    return switch (task) {
      TextTransformTask.correct =>
        '$baseRule Fix spelling, grammar, and punctuation errors while keeping '
            'the original tone and wording as close as possible.',
      TextTransformTask.rewriteProfessional =>
        '$baseRule Rewrite the text in a clear, polite, professional tone.',
      TextTransformTask.rewriteCasual =>
        '$baseRule Rewrite the text in a natural, friendly, casual tone.',
      TextTransformTask.rewriteConcise =>
        '$baseRule Rewrite the text to be brief and direct while keeping all '
            'key points.',
      TextTransformTask.rewriteExpanded =>
        '$baseRule Expand the text slightly for clarity and completeness '
            'without adding any fabricated facts.',
      TextTransformTask.summarize =>
        '$baseRule Summarize the text clearly and concisely, capturing only '
            'the facts stated in the input.',
      TextTransformTask.answerQuestion =>
        'You are VoxPilot, an offline local AI assistant. Answer the user\'s '
            'question clearly and concisely in written form. If you are unsure '
            'or need live/real-time information you do not have offline, state '
            'that honestly instead of guessing or inventing facts.',
    };
  }

  String userPromptFor(TextTransformTask task, String inputText) {
    final trimmed = inputText.trim();
    return switch (task) {
      TextTransformTask.correct =>
        'Correct grammar, spelling, and punctuation:\n\n$trimmed',
      TextTransformTask.rewriteProfessional =>
        'Rewrite in a professional style:\n\n$trimmed',
      TextTransformTask.rewriteCasual =>
        'Rewrite in a casual style:\n\n$trimmed',
      TextTransformTask.rewriteConcise =>
        'Rewrite concisely:\n\n$trimmed',
      TextTransformTask.rewriteExpanded =>
        'Expand for clarity:\n\n$trimmed',
      TextTransformTask.summarize =>
        'Summarize the following text:\n\n$trimmed',
      TextTransformTask.answerQuestion =>
        'Answer this question in written form:\n\n$trimmed',
    };
  }
}
