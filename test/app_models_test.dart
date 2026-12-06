import 'package:flutter_test/flutter_test.dart';
import 'package:vox_pilot/audio/recording_models.dart';
import 'package:vox_pilot/settings/app_settings.dart';

void main() {
  group('AudioRecordingClip', () {
    test('formats duration and file size accurately', () {
      final clip = AudioRecordingClip(
        id: '1',
        filePath: '/tmp/test.wav',
        createdAt: DateTime(2026, 1, 1, 10, 0),
        duration: const Duration(minutes: 1, seconds: 5),
        fileSizeBytes: 2048,
      );

      expect(clip.formattedDuration, '01:05');
      expect(clip.formattedSize, '2.0 KB');
    });
  });

  group('AppSettings', () {
    test('defaults to local-first privacy settings and notifies on change', () {
      final settings = AppSettings();
      expect(settings.offlineOnlyMode, isTrue);
      expect(settings.saveRecordingsLocally, isTrue);
      expect(settings.saveTextHistory, isFalse);
      expect(settings.minimalLogging, isTrue);
      expect(settings.systemWideVoiceTyping, isTrue);
      expect(settings.autoCorrectBeforeTyping, isTrue);

      var notified = 0;
      settings.addListener(() => notified++);

      settings.setOfflineOnlyMode(false);
      expect(settings.offlineOnlyMode, isFalse);
      expect(notified, 1);

      settings.setSaveRecordingsLocally(false);
      expect(settings.saveRecordingsLocally, isFalse);
      expect(notified, 2);

      settings.setMinimalLogging(false);
      expect(settings.minimalLogging, isFalse);
      expect(notified, 3);

      settings.setSystemWideVoiceTyping(false);
      expect(settings.systemWideVoiceTyping, isFalse);
      expect(notified, 4);
    });
  });
}
