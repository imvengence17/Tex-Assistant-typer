import 'package:flutter/material.dart';

import '../../ai/ai_status.dart';
import '../../ai/local_llm_service.dart';
import '../../app/theme.dart';
import '../../settings/app_settings.dart';

/// Modal sheet for selecting, downloading, or pointing to a local GGUF LLM.
class LlmModelSheet extends StatefulWidget {
  const LlmModelSheet({
    super.key,
    required this.llmService,
    required this.settings,
  });

  final LocalLlmService llmService;
  final AppSettings settings;

  @override
  State<LlmModelSheet> createState() => _LlmModelSheetState();
}

class _LlmModelSheetState extends State<LlmModelSheet> {
  late final TextEditingController _customPathController;

  @override
  void initState() {
    super.initState();
    _customPathController = TextEditingController(
      text: widget.llmService.status.customModelPath ?? '',
    );
  }

  @override
  void dispose() {
    _customPathController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.llmService, widget.settings]),
      builder: (context, _) {
        final status = widget.llmService.status;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Local LLM Models (llama.cpp GGUF)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Automatic tiers pick Small (Qwen 2.5 1.5B) on mobile and '
                    'Medium (Llama 3.2 3B) on Windows desktop. Runs 100% locally.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final preset in LocalLlmPreset.values) ...[
                    _PresetTile(
                      preset: preset,
                      isSelected: status.customModelPath == null &&
                          status.preset == preset,
                      enabled: !status.isBusy,
                      onTap: () => widget.llmService.selectPreset(preset),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 6),
                  TextField(
                    controller: _customPathController,
                    enabled: !status.isBusy,
                    decoration: InputDecoration(
                      labelText: 'Optional custom .gguf file path',
                      hintText: r'e.g. C:\models\qwen2.5-1.5b-q4_k_m.gguf',
                      suffixIcon: IconButton(
                        tooltip: 'Use custom GGUF path',
                        onPressed: status.isBusy
                            ? null
                            : () => widget.llmService.setCustomModelPath(
                                  _customPathController.text,
                                ),
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ),
                    onSubmitted: widget.llmService.setCustomModelPath,
                  ),
                  if (status.modelDirectory != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: VoxPilotTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: VoxPilotTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Local LLM Directory',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: VoxPilotTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            status.modelDirectory!,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (status.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      status.errorMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VoxPilotTheme.recordingRed,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (status.state == LocalLlmState.downloading) ...[
                    LinearProgressIndicator(
                      value: status.downloadProgress > 0
                          ? status.downloadProgress / 100.0
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Downloading ${status.preset.displayName} (${status.downloadProgress}%)...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: VoxPilotTheme.textSecondary,
                      ),
                    ),
                  ] else if (status.isReady &&
                      status.customModelPath == null) ...[
                    OutlinedButton.icon(
                      onPressed: status.isBusy
                          ? null
                          : widget.llmService.deleteSelectedModel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: VoxPilotTheme.recordingRed,
                        side: const BorderSide(
                          color: VoxPilotTheme.recordingRed,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text('Remove ${status.preset.displayName}'),
                    ),
                  ] else if (status.customModelPath == null) ...[
                    FilledButton.icon(
                      onPressed: status.isBusy
                          ? null
                          : () => widget.llmService.downloadSelectedModel(
                                offlineOnlyMode:
                                    widget.settings.offlineOnlyMode,
                              ),
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        'Download ${status.preset.displayName} (${status.preset.approxSize})',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  final LocalLlmPreset preset;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? VoxPilotTheme.accentSoft.withValues(alpha: 0.45)
              : VoxPilotTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? VoxPilotTheme.accent : VoxPilotTheme.border,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected
                  ? VoxPilotTheme.accent
                  : VoxPilotTheme.textSecondary,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        preset.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        preset.approxSize,
                        style: const TextStyle(
                          fontSize: 12,
                          color: VoxPilotTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preset.hardwareNote,
                    style: const TextStyle(
                      fontSize: 12,
                      color: VoxPilotTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
