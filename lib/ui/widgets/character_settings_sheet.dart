import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../character/character_settings.dart';
import '../../character/character_state.dart';
import '../../character/character_voice_service.dart';

/// Modal sheet for configuring the floating character companion, PNG assets,
/// voice & interaction sounds, animations, and platform overlay behavior.
class CharacterSettingsSheet extends StatefulWidget {
  const CharacterSettingsSheet({
    super.key,
    required this.settings,
    this.voiceService,
  });

  final CharacterSettings settings;
  final CharacterVoiceService? voiceService;

  @override
  State<CharacterSettingsSheet> createState() => _CharacterSettingsSheetState();
}

class _CharacterSettingsSheetState extends State<CharacterSettingsSheet> {
  late final TextEditingController _defaultImageController;
  late final TextEditingController _voicePathController;

  @override
  void initState() {
    super.initState();
    _defaultImageController = TextEditingController(
      text: widget.settings.customDefaultImagePath ?? '',
    );
    _voicePathController = TextEditingController(
      text: widget.settings.customVoicePath ?? '',
    );
  }

  @override
  void dispose() {
    _defaultImageController.dispose();
    _voicePathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isWindows = !kIsWeb && Platform.isWindows;
    final isAndroid = !kIsWeb && Platform.isAndroid;

    return ListenableBuilder(
      listenable: widget.settings,
      builder: (context, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Floating Character Companion',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Includes cleaned transparent PNG states (idle, listening, '
                    'thinking, answering, error) and replaceable assets in assets/character/.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Character'),
                    value: widget.settings.enabled,
                    onChanged: widget.settings.setEnabled,
                  ),
                  if (isWindows) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Transparent Desktop Window (Windows)'),
                      subtitle: const Text(
                        'Independent floating character above other windows.',
                      ),
                      value: widget.settings.desktopFloatingWindow,
                      onChanged: widget.settings.setDesktopFloatingWindow,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Always-on-Top'),
                      value: widget.settings.alwaysOnTop,
                      onChanged: widget.settings.setAlwaysOnTop,
                    ),
                  ],
                  if (isAndroid)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: VoxPilotTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: VoxPilotTheme.border),
                      ),
                      child: const Text(
                        'Android: In-app floating character is always active. '
                        'System-wide overlay above other apps requires explicit '
                        'SYSTEM_ALERT_WINDOW permission and battery exemption.',
                        style: TextStyle(
                          fontSize: 12,
                          color: VoxPilotTheme.textSecondary,
                        ),
                      ),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Character Size (${widget.settings.size.round()} px)',
                    ),
                    subtitle: Slider(
                      min: 64,
                      max: 240,
                      divisions: 11,
                      value: widget.settings.size,
                      onChanged: widget.settings.setSize,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      widget.settings.animationSpeed == 0
                          ? 'Animations Disabled (0.0x)'
                          : 'Animation Speed (${widget.settings.animationSpeed.toStringAsFixed(1)}x)',
                    ),
                    subtitle: Slider(
                      min: 0.0,
                      max: 2.5,
                      divisions: 10,
                      value: widget.settings.animationSpeed,
                      onChanged: widget.settings.setAnimationSpeed,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Floating Animation'),
                    value: widget.settings.floatingAnimation,
                    onChanged: widget.settings.setFloatingAnimation,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Idle Animation'),
                    value: widget.settings.idleAnimation,
                    onChanged: widget.settings.setIdleAnimation,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Listening Animation'),
                    value: widget.settings.listeningAnimation,
                    onChanged: widget.settings.setListeningAnimation,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Thinking / Processing Animation'),
                    value: widget.settings.thinkingAnimation,
                    onChanged: widget.settings.setThinkingAnimation,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Answering Animation'),
                    value: widget.settings.answeringAnimation,
                    onChanged: widget.settings.setAnsweringAnimation,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Offline Indicator'),
                    value: widget.settings.showOfflineIndicator,
                    onChanged: widget.settings.setShowOfflineIndicator,
                  ),
                  const Divider(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Character Voice'),
                    subtitle: const Text(
                      'Syncs character animation with voice sample playback.',
                    ),
                    value: widget.settings.voiceEnabled,
                    onChanged: widget.settings.setVoiceEnabled,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Interaction Sound Effects'),
                    subtitle: const Text(
                      'Play subtle sounds on hover, poke, mic, thinking, and answer.',
                    ),
                    value: widget.settings.interactionSoundsEnabled,
                    onChanged: widget.settings.setInteractionSoundsEnabled,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Voice & SFX Volume (${(widget.settings.voiceVolume * 100).round()}%)',
                    ),
                    subtitle: Slider(
                      min: 0.0,
                      max: 1.0,
                      divisions: 10,
                      value: widget.settings.voiceVolume,
                      onChanged: widget.settings.setVoiceVolume,
                    ),
                  ),
                  if (widget.voiceService != null)
                    ListenableBuilder(
                      listenable: widget.voiceService!,
                      builder: (context, _) {
                        final speaking = widget.voiceService!.isSpeaking;
                        return OutlinedButton.icon(
                          onPressed: widget.settings.voiceEnabled
                              ? widget.voiceService!.toggleVoiceSample
                              : null,
                          icon: Icon(
                            speaking
                                ? Icons.stop_rounded
                                : Icons.volume_up_rounded,
                          ),
                          label: Text(
                            speaking
                                ? 'Stop Voice Sample'
                                : 'Test Voice Sample (Audio-Synced)',
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _voicePathController,
                    decoration: InputDecoration(
                      labelText: 'Custom Voice Audio Path (.mp3 / .wav)',
                      hintText: r'Leave empty for bundled voice_sample.mp3',
                      suffixIcon: IconButton(
                        tooltip: 'Apply voice path',
                        onPressed: () => widget.settings.setCustomVoicePath(
                          _voicePathController.text,
                        ),
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ),
                    onSubmitted: widget.settings.setCustomVoicePath,
                  ),
                  const Divider(height: 20),
                  TextField(
                    controller: _defaultImageController,
                    decoration: InputDecoration(
                      labelText: 'Custom Character PNG Path (Fallback)',
                      hintText: r'e.g. C:\Users\you\Pictures\companion.png',
                      suffixIcon: IconButton(
                        tooltip: 'Apply PNG path',
                        onPressed: () =>
                            widget.settings.setCustomDefaultImagePath(
                          _defaultImageController.text,
                        ),
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ),
                    onSubmitted: widget.settings.setCustomDefaultImagePath,
                  ),
                  const SizedBox(height: 8),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Per-State PNG Overrides (Optional)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    children: [
                      for (final state in CharacterState.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _StateImageField(
                            state: state,
                            initialValue:
                                widget.settings.stateImagePaths[state] ?? '',
                            onSaved: (path) =>
                                widget.settings.setStateImagePath(state, path),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StateImageField extends StatefulWidget {
  const _StateImageField({
    required this.state,
    required this.initialValue,
    required this.onSaved,
  });

  final CharacterState state;
  final String initialValue;
  final ValueChanged<String> onSaved;

  @override
  State<_StateImageField> createState() => _StateImageFieldState();
}

class _StateImageFieldState extends State<_StateImageField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        labelText: '${widget.state.label} PNG path',
        suffixIcon: IconButton(
          tooltip: 'Save ${widget.state.label} image',
          onPressed: () => widget.onSaved(_controller.text),
          icon: const Icon(Icons.check_rounded, size: 18),
        ),
      ),
      onSubmitted: widget.onSaved,
    );
  }
}
