// TEMPORÁRIO (só para devs): botão no hub que entra em qualquer fase, mesmo bloqueada. Remover antes de publicar.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../phases/phase_registry.dart';
import '../../settings/settings_widgets.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/progression/progression_service.dart';
import '../../sobre/sobre_assets.dart';
import '../hub_game.dart';

const bool kDevPhasePicker = kDebugMode || bool.fromEnvironment('DEV_TOOLS');

bool get kIsDesktopDebug =>
    kDevPhasePicker &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

sealed class _DevPickResult {
  const _DevPickResult();
}

class _DevPickPhase extends _DevPickResult {
  const _DevPickPhase(this.phase);
  final PhaseDefinition phase;
}

class _DevPickGraduation extends _DevPickResult {
  const _DevPickGraduation();
}

class DevPhaseButton extends StatelessWidget {
  const DevPhaseButton({
    super.key,
    required this.game,
    required this.onPick,
    this.onTriggerGraduation,
  });

  final HubGame game;
  final void Function(PhaseDefinition phase) onPick;
  final VoidCallback? onTriggerGraduation;

  @override
  Widget build(BuildContext context) {
    if (!kDevPhasePicker) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([game.mapView, game.achievementsOpen, game.cinematic]),
      builder: (context, _) {
        if (game.mapView.value != null || game.achievementsOpen.value || game.cinematic.value != null) {
          return const SizedBox.shrink();
        }
        return Tooltip(
          message: 'Debug: escolher fase',
          child: PixelButton(
            key: const Key('hub-dev-phase-picker'),
            label: 'Debug: escolher fase',
            onTap: () => _open(context),
            builder: (context, highlighted) => SizedBox.square(
              dimension: 48,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PixelNineSlice(
                    image: highlighted ? SobreAssets.avatarFrameSelected : SobreAssets.avatarFrame,
                    centerSlice: const Rect.fromLTWH(16, 16, 64, 64),
                    spriteScale: 0.5,
                    fill: const Color(0xE63A0A0A),
                  ),
                  Center(
                    child: Text('DEV', style: pixelText(9, highlighted ? SettingsColors.accent : SettingsColors.warning)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _open(BuildContext context) async {
    game.keysPressed.clear();
    game.pauseEngine();
    final picked = await showDialog<_DevPickResult>(
      context: context,
      barrierColor: SettingsColors.dim,
      builder: (context) => _DevPhaseDialog(
        showGraduationHack: kIsDesktopDebug && onTriggerGraduation != null,
      ),
    );
    if (picked == null) {
      game.resumeEngine();
      return;
    }
    switch (picked) {
      case _DevPickPhase(:final phase):
        onPick(phase);
      case _DevPickGraduation():
        game.resumeEngine();
        onTriggerGraduation?.call();
    }
  }
}

class _DevPhaseDialog extends StatelessWidget {
  const _DevPhaseDialog({this.showGraduationHack = false});

  final bool showGraduationHack;

  @override
  Widget build(BuildContext context) {
    final campanha = ProgressionService.instance;
    return Dialog(
      backgroundColor: const Color(0xF20A1736),
      shape: const RoundedRectangleBorder(side: BorderSide(color: SettingsColors.warning, width: 2)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('DEBUG: ENTRAR NA FASE', textAlign: TextAlign.center, style: pixelText(13, SettingsColors.warning)),
              const SizedBox(height: 8),
              Text(
                'IGNORA O BLOQUEIO. SÓ PARA DEVS.',
                textAlign: TextAlign.center,
                style: pixelText(8, SettingsColors.muted, height: 1.4),
              ),
              const SizedBox(height: 18),
              for (final (i, phase) in phaseRegistry.indexed) ...[
                if (i > 0) const SizedBox(height: 8),
                PixelButton(
                  key: Key('dev-phase-${phase.id}'),
                  label: phase.title,
                  onTap: () => Navigator.of(context).pop(_DevPickPhase(phase)),
                  builder: (context, highlighted) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: highlighted ? const Color(0x33FFFFFF) : const Color(0x22000000),
                      border: Border.all(color: highlighted ? SettingsColors.accent : SettingsColors.blockEdge, width: 2),
                    ),
                    child: Row(
                      children: [
                        Text('${i + 1}.', style: pixelText(10, SettingsColors.muted)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            phase.title.toUpperCase(),
                            style: pixelText(10, highlighted ? SettingsColors.accent : SettingsColors.text),
                          ),
                        ),
                        Text(
                          campanha.desbloqueada(phase.faseId) ? 'LIVRE' : 'BLOQUEADA',
                          style: pixelText(
                            8,
                            campanha.desbloqueada(phase.faseId) ? const Color(0xFF8FD694) : SettingsColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (showGraduationHack) ...[
                const SizedBox(height: 12),
                PixelButton(
                  key: const Key('dev-graduation-credits'),
                  label: 'Formatura e Créditos (PC)',
                  onTap: () => Navigator.of(context).pop(const _DevPickGraduation()),
                  builder: (context, highlighted) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: highlighted ? const Color(0x44FFD54F) : const Color(0x22FFD54F),
                      border: Border.all(
                        color: highlighted ? const Color(0xFFFFF59D) : const Color(0xFFFFD54F),
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.school, size: 16, color: Color(0xFFFFD54F)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'FORMATURA + CRÉDITOS',
                            style: pixelText(10, const Color(0xFFFFD54F)),
                          ),
                        ),
                        Text('F9 · PC', style: pixelText(8, SettingsColors.muted)),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PixelButton(
                label: 'Fechar',
                onTap: () => Navigator.of(context).pop(),
                builder: (context, highlighted) => Text(
                  highlighted ? '> FECHAR' : 'FECHAR',
                  textAlign: TextAlign.center,
                  style: pixelText(10, highlighted ? SettingsColors.accent : SettingsColors.muted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
