// O que acontece quando a espada acerta algo.

import 'package:flame/components.dart';

import '../../../hub/phone/hub_shop.dart';
import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../audio/binary_tree_audio.dart';
import '../boss/binary_tree_boss.dart';
import '../boss/root_strike_config.dart';
import '../boss/strike_priorities.dart';
import '../fury/ember_wisp.dart';
import '../fury/fury_hud.dart';
import '../fx/cinematic_overlay.dart';
import '../fx/cinematic_time.dart';
import 'boss_health.dart';
import 'tree_combat_config.dart';

typedef ClipSpawner = void Function(String name, Vector2 at, int priority);

class TreeSwordCombat {
  TreeSwordCombat({
    required this.world,
    required this.player,
    required this.boss,
    required this.health,
    required this.cameraDirector,
    required this.overlay,
    required this.time,
    required this.hud,
    required this.audio,
    required this.clip,
    required this.canHit,
  });

  final World world;
  final Player player;
  final BinaryTreeBoss boss;
  final BossHealth health;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final CinematicTime time;
  final FuryHud hud;
  final BinaryTreeAudio audio;
  final ClipSpawner clip;

  final bool Function() canHit;

  void Function()? onActBroken;

  double _deflectHintCooldown = 0;

  void update(double dt) {
    if (_deflectHintCooldown > 0) {
      _deflectHintCooldown -= dt;
    }
  }

  void onContact(PositionComponent target) {
    if (!canHit()) {
      return;
    }
    if (target is EmberWisp) {
      _hitWisp(target);
    } else if (target is BinaryTreeBoss) {
      _hitBoss();
    }
  }

  bool get _finisher => player.attack.swing == SwordSwing.second;

  double get _facingDir => player.facing == PlayerFacing.west ? -1 : 1;

  Vector2 _contactPoint() {
    final body = boss.bodyRect;
    final tipX = player.position.x + _facingDir * player.swordReach * 0.6;
    final bladeY = player.position.y - rootStrikePlayerBodyHeight * 0.6;
    return Vector2(
      tipX.clamp(body.left, body.right),
      bladeY.clamp(body.top, body.bottom),
    );
  }

  void _hitBoss() {
    final heavy = _finisher;
    final at = _contactPoint();
    final damage = (heavy ? treeFinisherDamage : treeSwingDamage) +
        PlayerCombatBonuses.instance.bonusDamage;
    switch (health.hit(damage)) {
      case BossHitResult.damaged:
        boss.flashHit(fromX: player.position.x, heavy: heavy);
        audio.bossHit(heavy: heavy);
        time.hitStop(heavy ? 0.09 : 0.05);
        cameraDirector.shake(amplitude: heavy ? 7 : 4, duration: 0.22);
        clip('node_burst', at, rootStrikePriorityBurst);
        world.add(CombatFlash.hit(at));
        if (heavy) {
          overlay.flash(rootStrikeVioletHot, alpha: 0.18, duration: 0.18);
        }
        if (health.actBroken) {
          _onBreak(at);
        }
      case BossHitResult.deflected:
        boss.flashDeflect();
        audio.swordDeflect();
        world.add(CombatFlash.miss(at));
        cameraDirector.shake(amplitude: 1.5, duration: 0.1);
        final away = player.position.x < boss.position.x ? -1.0 : 1.0;
        player.position.x += away * treeDeflectRecoil;
        if (_deflectHintCooldown <= 0) {
          _deflectHintCooldown = treeDeflectHintCooldown;
          hud.announce('casca dura · espere o golpe da raiz');
        }
      case BossHitResult.ignored:
        break;
    }
  }

  void _hitWisp(EmberWisp wisp) {
    if (!wisp.isDangerous) {
      return;
    }
    wisp.kill();
    audio.swordHit();
    time.hitStop(0.05);
    cameraDirector.shake(amplitude: 4, duration: 0.2);
    clip('node_burst', wisp.position, rootStrikePriorityBurst);
    world.add(CombatFlash.hit(wisp.position.clone()));

    if (health.hit(treeWispChipDamage, pierce: true) ==
        BossHitResult.damaged) {
      boss.flashHit(fromX: wisp.position.x);
      if (health.actBroken) {
        _onBreak(boss.corePosition);
      }
    }
  }

  void _onBreak(Vector2 at) {
    audio.bossBreak();
    time.hitStop(0.14);
    cameraDirector
      ..shake(amplitude: 12, duration: 0.6)
      ..kickZoom(amount: 0.08, duration: 0.5);
    overlay.flash(rootStrikeVioletHot, alpha: 0.5, duration: 0.5);
    clip('impact_light', at, rootStrikePriorityLight);
    onActBroken?.call();
  }
}
