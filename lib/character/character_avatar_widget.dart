import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'character_asset_manager.dart';
import 'character_settings.dart';
import 'character_state.dart';
import 'character_state_manager.dart';

/// Interactive, audio-synced, draggable in-app floating character companion.
class CharacterAvatarOverlay extends StatefulWidget {
  const CharacterAvatarOverlay({
    super.key,
    required this.stateManager,
    required this.settings,
    required this.assetManager,
    required this.isRecording,
    required this.onHoverJiggle,
    required this.onToggleVoice,
    required this.onToggleRecord,
    required this.onToggleAssistant,
    required this.onOpenCharacterSettings,
  });

  final CharacterStateManager stateManager;
  final CharacterSettings settings;
  final CharacterAssetManager assetManager;
  final bool isRecording;
  final VoidCallback onHoverJiggle;
  final VoidCallback onToggleVoice;
  final VoidCallback onToggleRecord;
  final VoidCallback onToggleAssistant;
  final VoidCallback onOpenCharacterSettings;

  @override
  State<CharacterAvatarOverlay> createState() => _CharacterAvatarOverlayState();
}

class _CharacterAvatarOverlayState extends State<CharacterAvatarOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _loopController;
  late final AnimationController _jiggleController;

  ResolvedCharacterAsset _resolvedAsset = const ResolvedCharacterAsset();
  CharacterState? _lastAssetState;
  String? _lastDefaultPath;
  String? _lastStatePath;

  Offset _hoverNormalized = Offset.zero;
  bool _isHovering = false;
  double _dragTilt = 0.0;
  double _jiggleAmplitude = 0.0;

  @override
  void initState() {
    super.initState();
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _jiggleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _resolveAssetIfNeeded();
  }

  @override
  void dispose() {
    _loopController.dispose();
    _jiggleController.dispose();
    super.dispose();
  }

  void _triggerJiggle({double strength = 1.0}) {
    if (widget.settings.animationSpeed <= 0.0) return;
    _jiggleAmplitude = strength.clamp(0.3, 1.5);
    _jiggleController.forward(from: 0.0);
  }

  Future<void> _resolveAssetIfNeeded() async {
    final state = widget.stateManager.state;
    final defaultPath = widget.settings.customDefaultImagePath;
    final statePath = widget.settings.stateImagePaths[state];

    if (_lastAssetState == state &&
        _lastDefaultPath == defaultPath &&
        _lastStatePath == statePath) {
      return;
    }

    _lastAssetState = state;
    _lastDefaultPath = defaultPath;
    _lastStatePath = statePath;

    final resolved = await widget.assetManager.resolveForState(
      state,
      widget.settings,
    );
    if (mounted) {
      setState(() => _resolvedAsset = resolved);
    }
  }

  Future<void> _showContextMenu(BuildContext context, Offset globalPos) async {
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPos.dx,
        globalPos.dy,
        globalPos.dx + 1,
        globalPos.dy + 1,
      ),
      items: [
        PopupMenuItem(
          value: 'voice',
          child: Row(
            children: [
              Icon(
                widget.stateManager.isVoiceSpeaking
                    ? Icons.volume_off_rounded
                    : Icons.volume_up_rounded,
                size: 18,
                color: VoxPilotTheme.accent,
              ),
              const SizedBox(width: 8),
              Text(
                widget.stateManager.isVoiceSpeaking
                    ? 'Stop Voice'
                    : 'Play Voice Sample',
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'record',
          child: Row(
            children: [
              Icon(
                widget.isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                size: 18,
                color: widget.isRecording
                    ? VoxPilotTheme.recordingRed
                    : VoxPilotTheme.accent,
              ),
              const SizedBox(width: 8),
              Text(widget.isRecording ? 'Stop Recording' : 'Start Mic'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'assistant',
          child: Row(
            children: [
              Icon(Icons.assistant_rounded, size: 18),
              SizedBox(width: 8),
              Text('Switch Mode'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'settings',
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 18),
              SizedBox(width: 8),
              Text('Character Settings'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'hide',
          child: Row(
            children: [
              Icon(Icons.visibility_off_outlined, size: 18),
              SizedBox(width: 8),
              Text('Hide Character'),
            ],
          ),
        ),
      ],
    );

    if (!mounted || selected == null) return;
    switch (selected) {
      case 'voice':
        widget.onToggleVoice();
      case 'record':
        widget.onToggleRecord();
      case 'assistant':
        widget.onToggleAssistant();
      case 'settings':
        widget.onOpenCharacterSettings();
      case 'hide':
        widget.settings.setEnabled(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.stateManager, widget.settings]),
      builder: (context, _) {
        if (!widget.settings.enabled) {
          return const SizedBox.shrink();
        }

        _resolveAssetIfNeeded();

        final state = widget.stateManager.state;
        final size = widget.settings.size;
        final speed = widget.settings.animationSpeed;
        final animateState = widget.settings.isAnimationEnabledFor(state);

        if (!animateState && !widget.settings.floatingAnimation) {
          if (_loopController.isAnimating) _loopController.stop();
        } else {
          final targetMs = (2400 / speed.clamp(0.25, 2.5)).round();
          if (_loopController.duration?.inMilliseconds != targetMs) {
            _loopController.duration = Duration(milliseconds: targetMs);
          }
          if (!_loopController.isAnimating) {
            _loopController.repeat();
          }
        }

        final screenSize = MediaQuery.sizeOf(context);
        final clampedX = widget.settings.positionX
            .clamp(8.0, math.max(8.0, screenSize.width - size - 8.0))
            .toDouble();
        final clampedY = widget.settings.positionY
            .clamp(56.0, math.max(56.0, screenSize.height - size - 8.0))
            .toDouble();

        return Positioned(
          left: clampedX,
          top: clampedY,
          child: Listener(
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                final delta = event.scrollDelta.dy > 0 ? -8.0 : 8.0;
                widget.settings.setSize(widget.settings.size + delta);
                _triggerJiggle(strength: 0.45);
              }
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) {
                setState(() => _isHovering = true);
                _triggerJiggle(strength: 0.75);
                widget.onHoverJiggle();
              },
              onHover: (event) {
                final nx =
                    ((event.localPosition.dx / size) * 2.0 - 1.0).clamp(-1.0, 1.0);
                final ny =
                    ((event.localPosition.dy / size) * 2.0 - 1.0).clamp(-1.0, 1.0);
                if ((nx - _hoverNormalized.dx).abs() > 0.35) {
                  _triggerJiggle(strength: 0.6);
                  widget.onHoverJiggle();
                }
                setState(() => _hoverNormalized = Offset(nx, ny));
              },
              onExit: (_) {
                setState(() {
                  _isHovering = false;
                  _hoverNormalized = Offset.zero;
                });
              },
              child: GestureDetector(
                onTap: () {
                  _triggerJiggle(strength: 1.15);
                  widget.onToggleVoice();
                },
                onDoubleTap: () {
                  _triggerJiggle(strength: 1.3);
                  widget.onToggleRecord();
                },
                onLongPressStart: (details) =>
                    _showContextMenu(context, details.globalPosition),
                onSecondaryTapUp: (details) =>
                    _showContextMenu(context, details.globalPosition),
                onPanUpdate: (details) {
                  setState(() {
                    _dragTilt = (details.delta.dx * 0.03).clamp(-0.22, 0.22);
                  });
                  widget.settings.setPosition(
                    (clampedX + details.delta.dx).clamp(
                      8.0,
                      math.max(8.0, screenSize.width - size - 8.0),
                    ),
                    (clampedY + details.delta.dy).clamp(
                      56.0,
                      math.max(56.0, screenSize.height - size - 8.0),
                    ),
                  );
                },
                onPanEnd: (_) {
                  setState(() => _dragTilt = 0.0);
                  _triggerJiggle(strength: 0.9);
                },
                child: AnimatedBuilder(
                  animation: Listenable.merge([_loopController, _jiggleController]),
                  builder: (context, child) {
                    final t = _loopController.value * 2 * math.pi;
                    final speechLevel = widget.stateManager.speechLevel;
                    final isSpeaking = widget.stateManager.isVoiceSpeaking;

                    final floatOffset =
                        (widget.settings.floatingAnimation && animateState)
                            ? math.sin(t) * 5.0
                            : 0.0;

                    final jt = _jiggleController.value;
                    final decay = math.exp(-5.0 * jt);
                    final jiggleWave =
                        math.sin(jt * math.pi * 4.5) * decay * _jiggleAmplitude;

                    var scaleX = 1.0 + (jiggleWave * 0.08);
                    var scaleY = 1.0 - (jiggleWave * 0.07);
                    var rotation = _dragTilt +
                        (jiggleWave * 0.14) +
                        (_isHovering ? _hoverNormalized.dx * 0.12 : 0.0);
                    var offsetX = _isHovering ? _hoverNormalized.dx * 4.0 : 0.0;
                    var offsetY =
                        floatOffset + (_isHovering ? _hoverNormalized.dy * 3.0 : 0.0);

                    if (animateState) {
                      if (isSpeaking) {
                        scaleX += speechLevel * 0.07;
                        scaleY += speechLevel * 0.09;
                        offsetY -= speechLevel * 4.5;
                        rotation += math.sin(t * 3.0) * speechLevel * 0.04;
                      } else {
                        switch (state) {
                          case CharacterState.listening:
                            final pulse = (math.sin(t * 2).abs() * 0.04) +
                                (widget.stateManager.audioLevel * 0.08);
                            scaleX += pulse;
                            scaleY += pulse;
                          case CharacterState.thinking ||
                              CharacterState.processing:
                            rotation += math.sin(t) * 0.05;
                          case CharacterState.answering:
                            final pop = math.sin(t * 2).abs() * 0.06;
                            scaleX += pop;
                            scaleY += pop;
                          case CharacterState.error:
                            rotation += math.sin(t * 4) * 0.05;
                          case CharacterState.idle || CharacterState.offline:
                            break;
                        }
                      }
                    }

                    return Transform.translate(
                      offset: Offset(offsetX, offsetY),
                      child: Transform.rotate(
                        angle: rotation,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: _CharacterVisual(
                    size: size,
                    state: state,
                    resolvedAsset: _resolvedAsset,
                    showOfflineIndicator: widget.settings.showOfflineIndicator,
                    isOffline: widget.stateManager.isOffline,
                    isSpeaking: widget.stateManager.isVoiceSpeaking,
                    speechLevel: widget.stateManager.speechLevel,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CharacterVisual extends StatelessWidget {
  const _CharacterVisual({
    required this.size,
    required this.state,
    required this.resolvedAsset,
    required this.showOfflineIndicator,
    required this.isOffline,
    required this.isSpeaking,
    required this.speechLevel,
  });

  final double size;
  final CharacterState state;
  final ResolvedCharacterAsset resolvedAsset;
  final bool showOfflineIndicator;
  final bool isOffline;
  final bool isSpeaking;
  final double speechLevel;

  @override
  Widget build(BuildContext context) {
    final indicatorColor = switch (state) {
      CharacterState.listening => VoxPilotTheme.recordingRed,
      CharacterState.processing || CharacterState.thinking => VoxPilotTheme.accent,
      CharacterState.answering => VoxPilotTheme.successGreen,
      CharacterState.error => VoxPilotTheme.recordingRed,
      CharacterState.offline => VoxPilotTheme.warningAmber,
      CharacterState.idle => Colors.transparent,
    };

    final imageProvider = resolvedAsset.toImageProvider();

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (isSpeaking)
            Container(
              width: size * (0.76 + speechLevel * 0.14),
              height: size * (0.76 + speechLevel * 0.14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: VoxPilotTheme.accent.withValues(
                      alpha: 0.25 + speechLevel * 0.35,
                    ),
                    blurRadius: 18 + speechLevel * 12,
                  ),
                ],
              ),
            ),
          if (imageProvider != null)
            Image(
              image: imageProvider,
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => _NeutralPlaceholder(
                size: size,
                ringColor: indicatorColor,
              ),
            )
          else
            _NeutralPlaceholder(
              size: size,
              ringColor: indicatorColor,
            ),
          if (state == CharacterState.listening ||
              state == CharacterState.processing ||
              state == CharacterState.thinking ||
              state == CharacterState.answering ||
              state == CharacterState.error)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: indicatorColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: VoxPilotTheme.background,
                    width: 2,
                  ),
                ),
                child: Icon(
                  switch (state) {
                    CharacterState.listening => Icons.mic_rounded,
                    CharacterState.processing ||
                    CharacterState.thinking => Icons.hourglass_top_rounded,
                    CharacterState.answering =>
                      isSpeaking ? Icons.volume_up_rounded : Icons.check_rounded,
                    CharacterState.error => Icons.priority_high_rounded,
                    _ => Icons.circle,
                  },
                  size: 11,
                  color: Colors.white,
                ),
              ),
            ),
          if (showOfflineIndicator && isOffline)
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: VoxPilotTheme.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: VoxPilotTheme.warningAmber),
                ),
                child: const Icon(
                  Icons.wifi_off_rounded,
                  size: 11,
                  color: VoxPilotTheme.warningAmber,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NeutralPlaceholder extends StatelessWidget {
  const _NeutralPlaceholder({
    required this.size,
    required this.ringColor,
  });

  final double size;
  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size * 0.78,
      height: size * 0.78,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: VoxPilotTheme.surfaceElevated.withValues(alpha: 0.92),
        border: Border.all(
          color: ringColor == Colors.transparent
              ? VoxPilotTheme.accent.withValues(alpha: 0.7)
              : ringColor,
          width: 2.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (ringColor == Colors.transparent
                    ? VoxPilotTheme.accent
                    : ringColor)
                .withValues(alpha: 0.28),
            blurRadius: 16,
          ),
        ],
      ),
      child: Icon(
        Icons.graphic_eq_rounded,
        size: size * 0.34,
        color: VoxPilotTheme.accent,
      ),
    );
  }
}
