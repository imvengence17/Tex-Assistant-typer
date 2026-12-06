import '../ai/prompt_manager.dart';
import 'command_models.dart';

/// Deterministic, allowlist-enforced command router for Assistant Mode.
class CommandRouter {
  const CommandRouter();

  RoutedCommand route(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const RoutedCommand(
        intent: CommandIntent.unsupported,
        rawInput: '',
        validationMessage: 'Enter or dictate a command first.',
      );
    }

    final lower = trimmed.toLowerCase();

    final ytQuery = _extractAfterPrefixes(trimmed, lower, const [
      'search youtube for ',
      'youtube search ',
      'youtube ',
    ]);
    if (ytQuery != null) {
      if (ytQuery.isEmpty) {
        return RoutedCommand(
          intent: CommandIntent.unsupported,
          rawInput: trimmed,
          validationMessage: 'Specify a search query for YouTube.',
        );
      }
      return RoutedCommand(
        intent: CommandIntent.youtubeSearch,
        rawInput: trimmed,
        payload: ytQuery,
        requiresOnline: true,
        requiresConfirmation: true,
      );
    }

    final webQuery = _extractAfterPrefixes(trimmed, lower, const [
      'search chrome for ',
      'search web for ',
      'search browser for ',
      'search google for ',
      'google ',
      'search ',
    ]);
    if (webQuery != null) {
      if (webQuery.isEmpty) {
        return RoutedCommand(
          intent: CommandIntent.unsupported,
          rawInput: trimmed,
          validationMessage: 'Specify a search query for the browser.',
        );
      }
      return RoutedCommand(
        intent: CommandIntent.browserSearch,
        rawInput: trimmed,
        payload: webQuery,
        requiresOnline: true,
        requiresConfirmation: true,
      );
    }

    final appName = _extractAfterPrefixes(trimmed, lower, const [
      'open ',
      'launch ',
    ]);
    if (appName != null) {
      final target = AllowedAppTarget.match(appName);
      if (target == null) {
        return RoutedCommand(
          intent: CommandIntent.unsupported,
          rawInput: trimmed,
          validationMessage:
              '"$appName" is not in the VoxPilot allowed app list.',
        );
      }
      return RoutedCommand(
        intent: CommandIntent.openApp,
        rawInput: trimmed,
        payload: target.displayName,
        appTarget: target,
        requiresOnline: target.requiresOnline,
        requiresConfirmation: true,
      );
    }

    if (lower == 'share' || lower == 'share text') {
      return RoutedCommand(
        intent: CommandIntent.shareText,
        rawInput: trimmed,
      );
    }
    final sharePayload = _extractAfterPrefixes(trimmed, lower, const [
      'share ',
    ]);
    if (sharePayload != null) {
      return RoutedCommand(
        intent: CommandIntent.shareText,
        rawInput: trimmed,
        payload: sharePayload,
      );
    }

    final dictatePayload = _extractAfterPrefixes(trimmed, lower, const [
      'dictate: ',
      'dictate ',
      'dictation: ',
    ]);
    if (dictatePayload != null) {
      return RoutedCommand(
        intent: CommandIntent.dictation,
        rawInput: trimmed,
        payload: dictatePayload,
      );
    }

    final correctPayload = _extractAfterPrefixes(trimmed, lower, const [
      'correct: ',
      'correct ',
      'fix grammar: ',
      'fix grammar ',
    ]);
    if (correctPayload != null) {
      return RoutedCommand(
        intent: CommandIntent.correction,
        rawInput: trimmed,
        payload: correctPayload,
      );
    }

    final rewriteMatch = _matchRewrite(trimmed, lower);
    if (rewriteMatch != null) {
      return rewriteMatch;
    }

    final summaryPayload = _extractAfterPrefixes(trimmed, lower, const [
      'summarize: ',
      'summarize ',
      'summary: ',
      'summary ',
    ]);
    if (summaryPayload != null) {
      return RoutedCommand(
        intent: CommandIntent.summary,
        rawInput: trimmed,
        payload: summaryPayload,
      );
    }

    final explicitAsk = _extractAfterPrefixes(trimmed, lower, const [
      'ask: ',
      'ask ',
    ]);
    if (explicitAsk != null) {
      return RoutedCommand(
        intent: CommandIntent.localQuestion,
        rawInput: trimmed,
        payload: explicitAsk,
      );
    }

    if (_looksLikeQuestion(lower)) {
      return RoutedCommand(
        intent: CommandIntent.localQuestion,
        rawInput: trimmed,
        payload: trimmed,
      );
    }

    return RoutedCommand(
      intent: CommandIntent.unsupported,
      rawInput: trimmed,
      validationMessage:
          'Unrecognized command. Try "correct: ...", "rewrite concise: ...", '
          '"summarize: ...", "search chrome for ...", "search youtube for ...", '
          '"open chrome", or ask a question ending with "?".',
    );
  }

  RoutedCommand? _matchRewrite(String original, String lower) {
    const styles = <(String, TextTransformTask)>[
      ('rewrite professional: ', TextTransformTask.rewriteProfessional),
      ('rewrite professional ', TextTransformTask.rewriteProfessional),
      ('rewrite casual: ', TextTransformTask.rewriteCasual),
      ('rewrite casual ', TextTransformTask.rewriteCasual),
      ('rewrite concise: ', TextTransformTask.rewriteConcise),
      ('rewrite concise ', TextTransformTask.rewriteConcise),
      ('rewrite expanded: ', TextTransformTask.rewriteExpanded),
      ('rewrite expanded ', TextTransformTask.rewriteExpanded),
      ('rewrite: ', TextTransformTask.rewriteProfessional),
      ('rewrite ', TextTransformTask.rewriteProfessional),
    ];

    for (final (prefix, task) in styles) {
      if (lower.startsWith(prefix)) {
        final payload = original.substring(prefix.length).trim();
        return RoutedCommand(
          intent: CommandIntent.rewrite,
          rawInput: original,
          payload: payload,
          rewriteTask: task,
        );
      }
    }
    return null;
  }

  String? _extractAfterPrefixes(
    String original,
    String lower,
    List<String> prefixes,
  ) {
    for (final prefix in prefixes) {
      if (lower.startsWith(prefix)) {
        return original.substring(prefix.length).trim();
      }
    }
    return null;
  }

  bool _looksLikeQuestion(String lower) {
    if (lower.endsWith('?')) return true;
    const starters = [
      'what ',
      'why ',
      'how ',
      'who ',
      'when ',
      'where ',
      'explain ',
      'define ',
    ];
    return starters.any(lower.startsWith);
  }
}
