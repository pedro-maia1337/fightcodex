// HUD da luta: agora é o BossHud compartilhado (lib/shared/hud/boss_hud.dart)
// com a paleta violeta desta fase. Mesma API e mesmo visual de antes.

import '../../../shared/hud/boss_hud.dart';
import 'fury_config.dart';

export '../../../shared/hud/boss_hud.dart' show BossHud, BossHudPalette;

const BossHudPalette furyHudPalette = BossHudPalette(
  text: furyHudText,
  life: furyHudLife,
  dim: furyHudDim,
  bossFill: furyEmberViolet,
  danger: furyDanger,
);

class FuryHud extends BossHud {
  FuryHud({
    required super.playerHp,
    required super.actLabel,
    required super.bossName,
    required super.bossHp,
    required super.bossThresholds,
    required super.bossExposed,
    required super.hidden,
  }) : super(palette: furyHudPalette, priority: furyPriorityHud);
}
