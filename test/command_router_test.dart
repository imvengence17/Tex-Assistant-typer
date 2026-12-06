import 'package:flutter_test/flutter_test.dart';
import 'package:vox_pilot/ai/prompt_manager.dart';
import 'package:vox_pilot/routing/command_models.dart';
import 'package:vox_pilot/routing/command_router.dart';

void main() {
  const router = CommandRouter();

  group('CommandRouter', () {
    test('routes dictation, correction, rewrite styles, and summary', () {
      expect(router.route('dictate: hello world').intent, CommandIntent.dictation);
      expect(router.route('correct: helo wrld').intent, CommandIntent.correction);

      final rewrite = router.route('rewrite concise: this is very long text');
      expect(rewrite.intent, CommandIntent.rewrite);
      expect(rewrite.rewriteTask, TextTransformTask.rewriteConcise);
      expect(rewrite.payload, 'this is very long text');

      expect(router.route('summarize: long paragraph').intent, CommandIntent.summary);
    });

    test('routes local questions and share text', () {
      expect(
        router.route('What is offline speech recognition?').intent,
        CommandIntent.localQuestion,
      );
      expect(router.route('ask: define local-first').intent, CommandIntent.localQuestion);
      expect(router.route('share text').intent, CommandIntent.shareText);
    });

    test('routes online browser and YouTube searches with confirmation', () {
      final web = router.route('search chrome for flutter desktop');
      expect(web.intent, CommandIntent.browserSearch);
      expect(web.payload, 'flutter desktop');
      expect(web.requiresOnline, isTrue);
      expect(web.requiresConfirmation, isTrue);

      final yt = router.route('search youtube for whisper cpp');
      expect(yt.intent, CommandIntent.youtubeSearch);
      expect(yt.payload, 'whisper cpp');
      expect(yt.requiresOnline, isTrue);
      expect(yt.requiresConfirmation, isTrue);
    });

    test('enforces strict allowlist for openApp and fails safely otherwise', () {
      final allowed = router.route('open chrome');
      expect(allowed.intent, CommandIntent.openApp);
      expect(allowed.appTarget, AllowedAppTarget.chrome);
      expect(allowed.requiresConfirmation, isTrue);

      final disallowed = router.route('open powershell');
      expect(disallowed.intent, CommandIntent.unsupported);
      expect(disallowed.isSupported, isFalse);

      final unknown = router.route('delete all files on disk');
      expect(unknown.intent, CommandIntent.unsupported);
      expect(unknown.isSupported, isFalse);
    });
  });
}
