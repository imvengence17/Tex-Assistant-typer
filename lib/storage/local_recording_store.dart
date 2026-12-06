import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../audio/recording_models.dart';

/// Manages local-only WAV recordings stored inside the app's private directory.
class LocalRecordingStore {
  static const String _folderName = 'vox_pilot_recordings';

  Future<Directory> getRecordingsDirectory() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${baseDir.path}${Platform.pathSeparator}$_folderName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<String> createNewRecordingPath() async {
    final dir = await getRecordingsDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return '${dir.path}${Platform.pathSeparator}voxpilot_$timestamp.wav';
  }

  Future<void> deleteClip(AudioRecordingClip clip) async {
    final file = File(clip.filePath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<int> deleteAllRecordings() async {
    final dir = await getRecordingsDirectory();
    if (!await dir.exists()) return 0;

    var deletedCount = 0;
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.wav')) {
        await entity.delete();
        deletedCount++;
      }
    }
    return deletedCount;
  }

  Future<int> getFileSize(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) return 0;
    return file.length();
  }
}
