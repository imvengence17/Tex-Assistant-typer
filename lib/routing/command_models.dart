import '../ai/prompt_manager.dart';

/// All validated command categories supported by VoxPilot's router.
enum CommandIntent {
  dictation('Dictation'),
  correction('Correction'),
  rewrite('Rewrite'),
  localQuestion('Local AI Question'),
  summary('Summary'),
  openApp('Open App'),
  browserSearch('Browser Search'),
  youtubeSearch('YouTube Search'),
  shareText('Share Text'),
  unsupported('Unsupported Command');

  const CommandIntent(this.label);
  final String label;
}

/// Restricted allowlist of applications/services VoxPilot is permitted to open.
enum AllowedAppTarget {
  chrome(
    id: 'chrome',
    displayName: 'Chrome / Web Browser',
    aliases: ['chrome', 'google chrome', 'browser'],
    requiresOnline: true,
    webUrl: 'https://www.google.com',
  ),
  youtube(
    id: 'youtube',
    displayName: 'YouTube',
    aliases: ['youtube', 'yt'],
    requiresOnline: true,
    webUrl: 'https://www.youtube.com',
  ),
  chatgpt(
    id: 'chatgpt',
    displayName: 'ChatGPT (Online)',
    aliases: ['chatgpt', 'chat gpt'],
    requiresOnline: true,
    webUrl: 'https://chatgpt.com',
  ),
  notepad(
    id: 'notepad',
    displayName: 'Notes / Notepad',
    aliases: ['notepad', 'notes'],
    requiresOnline: false,
  ),
  calculator(
    id: 'calculator',
    displayName: 'Calculator',
    aliases: ['calculator', 'calc'],
    requiresOnline: false,
  );

  const AllowedAppTarget({
    required this.id,
    required this.displayName,
    required this.aliases,
    required this.requiresOnline,
    this.webUrl,
  });

  final String id;
  final String displayName;
  final List<String> aliases;
  final bool requiresOnline;
  final String? webUrl;

  static AllowedAppTarget? match(String rawName) {
    final normalized = rawName.trim().toLowerCase();
    for (final target in AllowedAppTarget.values) {
      if (target.aliases.contains(normalized)) {
        return target;
      }
    }
    return null;
  }
}

/// Structured, validated command produced by [CommandRouter].
class RoutedCommand {
  const RoutedCommand({
    required this.intent,
    required this.rawInput,
    this.payload = '',
    this.rewriteTask,
    this.appTarget,
    this.requiresOnline = false,
    this.requiresConfirmation = false,
    this.validationMessage,
  });

  final CommandIntent intent;
  final String rawInput;
  final String payload;
  final TextTransformTask? rewriteTask;
  final AllowedAppTarget? appTarget;
  final bool requiresOnline;
  final bool requiresConfirmation;
  final String? validationMessage;

  bool get isSupported => intent != CommandIntent.unsupported;
}
