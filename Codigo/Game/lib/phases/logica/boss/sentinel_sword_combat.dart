// O retorno visual da espada na Sentinela. Mesmo roteiro do
// `TreeSwordCombat` da Árvore Binária: hit-stop, tremor, flash de combate,
// faíscas no ponto de contato e o número do dano. Quem decide se o golpe
// vale é o `SentinelDirector`.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';
import 'sentinel_boss.dart';

class SentinelSwordCombat {
  SentinelSwordCombat({
    required this.world,
    required this.player,
    required this.boss,
    required this.cameraDirector,
    required this.overlay,
    required this.time,
  });

  final World world;
  final Player player;
  final SentinelBoss boss;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final CinematicTime time;

  double get _facingDir => player.facing == PlayerFacing.west ? -1 : 1;

  /// A espada tirou [damage] de vida ([heavy]: o segundo golpe do combo).
  void hit({required int damage, required bool heavy}) {
    final at = contactPoint();
    time.hitStop(heavy ? 0.09 : 0.05);
    cameraDirector
      ..shake(amplitude: (heavy ? 7 : 4) * logicFeedbackScale, duration: 0.22)
      ..punch(
        Vector2(_facingDir, 0),
        amount: (heavy ? 6 : 3) * logicFeedbackScale,
        duration: 0.22,
      );
    world
      ..add(CombatFlash.hit(at))
      ..add(
        GlowPulse(
          position: at,
          color: heavy ? logicAmberHot : logicCyan,
          radius: heavy ? 90 : 60,
          duration: heavy ? 0.3 : 0.2,
        ),
      )
      ..add(
        SparkBurst(
          position: at,
          color: heavy ? logicAmber : logicCyan,
          count: heavy ? 18 : 10,
          speed: heavy ? 420 : 320,
          spread: 1.6,
          angle: _facingDir > 0 ? -0.35 : math.pi + 0.35,
          life: 0.35,
        ),
      )
      ..add(
        CodeGlyph(
          position: at + Vector2(0, -24),
          text: '-$damage',
          color: heavy ? logicAmberHot : logicCyanHot,
          fontSize: heavy ? 18 : 13,
          drift: _facingDir * 18,
          duration: 0.7,
        ),
      );
    if (heavy) {
      overlay.flash(logicAmberHot, alpha: 0.18, duration: 0.18);
      cameraDirector.kickZoom(amount: 0.03, duration: 0.25);
    }
  }

  /// A espada bateu no escudo (ou fora da janela).
  void deflect() {
    world
      ..add(CombatFlash.miss(contactPoint()))
      ..add(
        GlowPulse(
          position: boss.corePosition,
          color: logicAmber,
          radius: 85,
          duration: 0.25,
        ),
      );
  }

  Vector2 contactPoint() {
    final body = boss.hurtbox;
    final tipX = player.position.x + _facingDir * player.swordReach * 0.6;
    final bladeY = player.position.y - 48;
    return Vector2(
      tipX.clamp(body.left, body.right),
      bladeY.clamp(body.top, body.bottom),
    );
  }
}
