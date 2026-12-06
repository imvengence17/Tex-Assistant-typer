import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'character_settings.dart';
import 'character_state.dart';

/// Resolved character visual source for a given [CharacterState].
class ResolvedCharacterAsset {
  const ResolvedCharacterAsset({
    this.filePath,
    this.assetPath,
    this.isSingleImageFallback = true,
  });

  final String? filePath;
  final String? assetPath;
  final bool isSingleImageFallback;

  bool get hasImage => filePath != null || assetPath != null;

  ImageProvider? toImageProvider() {
    if (filePath != null) return FileImage(File(filePath!));
    if (assetPath != null) return AssetImage(assetPath!);
    return null;
  }
}

/// Resolves replaceable user-provided PNG character assets without hardcoded art.
class CharacterAssetManager {
  const CharacterAssetManager();

  static const String assetDirectory = 'assets/character';

  Future<ResolvedCharacterAsset> resolveForState(
    CharacterState state,
    CharacterSettings settings,
  ) async {
    final perStateFile = settings.stateImagePaths[state];
    if (perStateFile != null && await File(perStateFile).exists()) {
      return ResolvedCharacterAsset(
        filePath: perStateFile,
        isSingleImageFallback: false,
      );
    }

    final perStateAsset = '$assetDirectory/${state.assetStem}.png';
    if (await _assetExists(perStateAsset)) {
      return ResolvedCharacterAsset(
        assetPath: perStateAsset,
        isSingleImageFallback: false,
      );
    }

    final defaultFile = settings.customDefaultImagePath;
    if (defaultFile != null && await File(defaultFile).exists()) {
      return ResolvedCharacterAsset(
        filePath: defaultFile,
        isSingleImageFallback: true,
      );
    }

    const defaultAsset = '$assetDirectory/default.png';
    if (await _assetExists(defaultAsset)) {
      return const ResolvedCharacterAsset(
        assetPath: defaultAsset,
        isSingleImageFallback: true,
      );
    }

    return const ResolvedCharacterAsset(isSingleImageFallback: true);
  }

  Future<bool> _assetExists(String assetPath) async {
    try {
      await rootBundle.load(assetPath);
      return true;
    } catch (_) {
      return false;
    }
  }
}
