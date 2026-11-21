import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../../../shared/player/player.dart';
import '../duel/flat_ground.dart';
import '../duel/logic_guardian.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';
import '../traversal/bridge_arena.dart';
import '../traversal/temple_platform.dart';
import 'if_else_attack.dart';
import 'while_attack.dart';
import 'reactive_attack_selector.dart';

enum ForOrbState {
  waiting,
  lighting,
  detonating,
  settling,
  exhausted,
  ifElse,
  whileLoop,
  stopped,
}

class ForOrbCombat {
  ForOrbCombat({
    required this.boss,
    required this.bridges,
    required this.center,
    required this.announce,
  });

  static const counts = [3, 5, 2];
  static const beatInterval = 0.58;
  static const warningLead = 0.95;
  static const explosionDuration = 0.5;
  static const exhaustionDuration = 2.6;
  final LogicGuardian boss;
  final LogicBridgeArena bridges;
  final FlatGround center;
  final void Function(String) announce;
  ForOrbState state = ForOrbState.waiting;
  int cycle = 0;
  int litCount = 0;
  int explodedCount = 0;
  double elapsed = 0;
  double _remaining = 0.8;
  final List<ForEnergyOrb> orbs = [];
  List<PositionComponent> _targets = [];
  IfElseAttack? ifElse;
  WhileAttack? whileAttack;
  final ReactiveAttackSelector selector = ReactiveAttackSelector();
  bool get reactive => boss.hp <= LogicGuardian.maxHp / 2;
  double get tempo => reactive ? 1.15 : 1;
  int get repetitions => counts[cycle % counts.length];
  double get firstExplosionAt => (repetitions - 1) * beatInterval + warningLead;

  void update(double dt) {
    if (state == ForOrbState.stopped) return;
    if (boss.isDefeated || boss.player.isDefeated) {
      stop();
      return;
    }
    selector.observe(
      boss.player.position,
      orangeActive: bridges.orangeActive,
      dt: boss.player.controlsLocked ? 0 : dt,
    );
    if (state == ForOrbState.ifElse) {
      ataqueIfElse(dt);
    } else if (state == ForOrbState.whileLoop) {
      ataqueWhile(dt);
    } else {
      final faster =
          state == ForOrbState.waiting ||
          state == ForOrbState.lighting ||
          state == ForOrbState.detonating;
      ataqueFor(faster ? dt * tempo : dt);
    }
  }

  void ataqueFor(double dt) {
    switch (state) {
      case ForOrbState.waiting:
        _remaining -= dt;
        if (_remaining <= 0) {
          if (reactive) {
            _startReactiveAttack();
          } else {
            _beginCycle();
          }
        }
      case ForOrbState.lighting:
      case ForOrbState.detonating:
        elapsed += dt;
        if (litCount < repetitions && elapsed >= litCount * beatInterval) {
          _igniteNext();
        }
        if (litCount == repetitions) state = ForOrbState.detonating;
        if (explodedCount < repetitions &&
            elapsed >= firstExplosionAt + explodedCount * beatInterval) {
          final orb = orbs[explodedCount];
          orb.explode();
          boss.emitEvent(GuardianEvent.forImpact, orb.position.clone());
          if (state == ForOrbState.stopped) return;
          explodedCount++;
          if (explodedCount == repetitions) {
            state = ForOrbState.settling;
            _remaining = explosionDuration;
          }
        }
      case ForOrbState.settling:
        _remaining -= dt;
        if (_remaining <= 0) {
          state = ForOrbState.exhausted;
          _remaining = exhaustionDuration;
          boss.finishOrbSequence(exhaustionDuration);
          announce('CONTRA-ATAQUE');
        }
      case ForOrbState.exhausted:
        _remaining -= dt;
        if (_remaining <= 0) {
          cycle++;
          _clearOrbs();
          if (reactive) {
            _queueReactive();
          } else {
            _startIfElse();
          }
        }
      case ForOrbState.ifElse:
      case ForOrbState.whileLoop:
        break;
      case ForOrbState.stopped:
        break;
    }
  }

  void ataqueIfElse(double dt) {
    final attack = ifElse!;
    attack.advance(dt);
    if (state == ForOrbState.stopped) return;
    if (attack.finished) {
      ifElse = null;
      if (reactive) {
        _queueReactive();
      } else if (bridges.orangeActive) {
        _startWhile();
      } else {
        state = ForOrbState.waiting;
        _remaining = 0.9;
      }
    }
  }

  void ataqueWhile(double dt) {
    final attack = whileAttack!;
    attack.advance(dt);
    if (state == ForOrbState.stopped) return;
    if (attack.finished) {
      whileAttack = null;
      if (reactive) {
        _queueReactive();
      } else {
        state = ForOrbState.waiting;
        _remaining = 0.9;
      }
    }
  }

  void _queueReactive() {
    state = ForOrbState.waiting;
    _remaining = 0.75;
  }

  void _startReactiveAttack() {
    final next = selector.choose(orangeActive: bridges.orangeActive);
    bridges.blockApproach(boss.player.position.x);
    switch (next) {
      case ReactiveAttack.forLoop:
        _beginCycle();
      case ReactiveAttack.ifElse:
        _startIfElse();
      case ReactiveAttack.whileLoop:
        _startWhile();
    }
  }

  void _startIfElse() {
    selector.record(ReactiveAttack.ifElse);
    state = ForOrbState.ifElse;
    boss.prepareOrbSequence();
    ifElse = IfElseAttack(
      boss: boss,
      bridges: bridges,
      center: center,
      announce: announce,
      tempo: tempo,
    );
    boss.parent?.add(ifElse!);
  }

  void _startWhile() {
    selector.record(ReactiveAttack.whileLoop);
    state = ForOrbState.whileLoop;
    whileAttack = WhileAttack(
      boss: boss,
      bridges: bridges,
      announce: announce,
      tempo: tempo,
    );
    boss.parent?.add(whileAttack!);
  }

  void _beginCycle() {
    selector.record(ReactiveAttack.forLoop);
    _clearOrbs();
    boss.prepareOrbSequence();
    boss.codeAttackLabel = 'for (i = 0; i < $repetitions; i++) { explodir(i); }';
    boss.codeVariableLabel = 'i=0';
    announce(boss.codeAttackLabel!);
    boss.emitEvent(GuardianEvent.forWindup, boss.corePosition);
    boss.parent?.add(
      CodeGlyph(
        position: boss.position + Vector2(0, -305),
        text: 'for (i < $repetitions)',
        color: logicCyanHot,
      ),
    );
    elapsed = 0;
    litCount = explodedCount = 0;
    final left = _pickBridge(1, 1);
    final right = _pickBridge(2, 2);
    _targets = switch (repetitions) {
      5 => [_pickBridge(0, 0), left, center, right, _pickBridge(3, 3)],
      2 => [boss.player.position.x < boss.position.x ? left : right, center],
      _ => [left, center, right],
    };
    _targets.sort((a, b) => _surfaceCenter(a).x.compareTo(_surfaceCenter(b).x));
    state = ForOrbState.lighting;
    _igniteNext();
  }

  PositionComponent _pickBridge(int bankIndex, int refugeIndex) {
    final active = bridges.banks[bankIndex].platforms
        .where((p) => p.isSolid)
        .toList();
    final refuge = bridges.refuges[refugeIndex];
    final support = boss.player.supportingPlatform;
    if (identical(support, refuge)) return refuge;
    for (final platform in active) {
      if (identical(support, platform)) return platform;
    }
    return active.isNotEmpty ? active.first : refuge;
  }

  Vector2 _surfaceCenter(PositionComponent platform) => platform is FlatGround
      ? Vector2(platform.position.x, platform.platformTopY)
      : Vector2(platform.position.x + platform.size.x / 2, platform.position.y);

  void _igniteNext() {
    final target = _targets[litCount];
    final orb = ForEnergyOrb(
      position: _surfaceCenter(target) - Vector2(0, 36),
      target: target,
      player: boss.player,
      clock: () => elapsed,
      explodeAt: firstExplosionAt + litCount * beatInterval,
      ordinal: litCount + 1,
    );
    orbs.add(orb);
    boss.parent?.add(orb);
    boss.parent?.add(
      CodeGlyph(
        position: orb.position + Vector2(0, -56),
        text: 'i=$litCount',
        color: logicAmberHot,
      ),
    );
    boss.parent?.add(
      GlowPulse(
        position: boss.corePosition,
        color: logicCyan,
        radius: 68,
        duration: 0.24,
      ),
    );
    litCount++;
  }

  void _clearOrbs() {
    for (final orb in orbs) {
      orb.cancel();
    }
    orbs.clear();
  }

  void stop() {
    whileAttack?.cancel();
    ifElse?.cancel();
    _clearOrbs();
    boss.orbExhausted = false;
    boss.exposureRemaining = 0;
    boss.codeShieldActive = false;
    state = ForOrbState.stopped;
  }
}

/// O ritmo é compartilhado por todos os orbes; a cor quente e o anel marcam
/// a região exata de dano antes de cada explosão.
class ForEnergyOrb extends PositionComponent {
  ForEnergyOrb({
    required super.position,
    required this.target,
    required this.player,
    required this.clock,
    required this.explodeAt,
    this.ordinal = 1,
  }) : super(priority: logicPriorityProjectile);

  static const blastRadius = 76.0;
  static const finalWarning = 0.85;
  final PositionComponent target;
  final Player player;
  final double Function() clock;
  final double explodeAt;
  final int ordinal;
  static final _number = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 13,
      color: logicCyanHot,
    ),
  );
  // A área perigosa coincide com a ponte que pisca, incluindo suas bordas.
  Rect get blastArea {
    final width = target is FlatGround
        ? (target as FlatGround).groundWidth
        : target.size.x;
    return Rect.fromLTWH(position.x - width / 2, position.y - 76, width, 120);
  }

  bool exploded = false;
  bool cancelled = false;
  double get timeToExplosion => explodeAt - clock();
  double get pulse =>
      0.5 + 0.5 * math.cos(clock() * math.pi * 2 / ForOrbCombat.beatInterval);
  final Paint _paint = Paint();

  void _warn(bool value) {
    if (target is TemplePlatform) {
      (target as TemplePlatform).combatWarning = value;
    }
    if (target is FlatGround) (target as FlatGround).combatWarning = value;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (exploded || cancelled) return;
    if (player.isDefeated) {
      cancel();
      return;
    }
    _warn(timeToExplosion <= finalWarning);
  }

  void explode() {
    if (exploded || cancelled) return;
    exploded = true;
    _warn(false);
    final body = Rect.fromLTWH(
      player.position.x - 16,
      player.position.y - 74,
      32,
      74,
    );
    if (blastArea.overlaps(body) && !player.isDefeated) {
      if (player.takeCombatDamage(1, reason: 'orbe de energia')) {
        player.stagger(direction: player.position.x < position.x ? -1 : 1);
      }
    }
    // Espalha o impacto por toda a região avisada, usando os efeitos existentes.
    for (var x = blastArea.left + 28; x < blastArea.right; x += 56) {
      parent?.add(
        GlowPulse(
          position: Vector2(x, position.y),
          color: logicAmberHot,
          radius: blastRadius,
          duration: 0.45,
        ),
      );
    }
    parent
      ?..add(
        LightPillar(
          position: position + Vector2(0, 36),
          color: logicAmberHot,
        ),
      )
      ..add(
        GlowPulse(
          position: position.clone(),
          color: logicAmberHot,
          radius: blastRadius * 1.25,
          duration: 0.45,
        ),
      )
      ..add(
        ShockRing(
          position: position + Vector2(0, 36),
          color: logicCyanHot,
          width: blastRadius * 2.4,
          height: 46,
        ),
      )
      ..add(
        DebrisBurst(
          position: position + Vector2(0, 32),
          groundY: position.y + 36,
          count: 8,
          speed: 310,
        ),
      )
      ..add(
        SparkBurst(
          position: position.clone(),
          color: logicCyan,
          hotColor: logicAmberHot,
          count: 24,
          speed: 340,
          life: 0.48,
        ),
      );
    removeFromParent();
  }

  void cancel() {
    cancelled = true;
    _warn(false);
    removeFromParent();
  }

  @override
  void onRemove() {
    _warn(false);
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    if (exploded || cancelled) return;
    final urgent = timeToExplosion <= finalWarning;
    final color = urgent ? logicAmberHot : logicCyan;
    final area = blastArea.shift(Offset(-position.x, -position.y));
    _paint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: (urgent ? 0.12 : 0.04) + pulse * 0.08);
    canvas.drawRect(area, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = urgent ? 3 : 1.5
      ..color = color.withValues(alpha: urgent ? 0.85 : 0.4);
    canvas.drawRect(area, _paint);
    _paint
      ..style = PaintingStyle.fill
      ..shader = Gradient.radial(Offset.zero, 44, [
        color.withValues(alpha: 0.28 + pulse * 0.24),
        color.withValues(alpha: 0),
      ]);
    canvas.drawCircle(Offset.zero, 44, _paint);
    _paint
      ..shader = null
      ..color = color.withValues(alpha: 0.75 + 0.25 * pulse);
    canvas.drawCircle(Offset.zero, 13 + pulse * 5, _paint);
    _paint.color = logicCyanHot;
    canvas.drawCircle(const Offset(-3, -4), 5, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = urgent ? 3 : 1.5
      ..color = (urgent ? logicAmber : logicCyan).withValues(
        alpha: 0.25 + 0.55 * pulse,
      );
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 36),
        width: blastRadius * 2,
        height: 30,
      ),
      _paint,
    );
    if (urgent) {
      final progress = (1 - timeToExplosion / finalWarning).clamp(0.0, 1.0);
      _paint.color = logicAmberHot;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 24),
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        _paint,
      );
    }
    _paint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = const Color(0xEE171626);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-26, -50, 52, 24),
        const Radius.circular(4),
      ),
      _paint,
    );
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = urgent ? logicAmberHot : logicCyan;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-26, -50, 52, 24),
        const Radius.circular(4),
      ),
      _paint,
    );
    _number.render(canvas, 'i=${ordinal - 1}', Vector2(0, -38), anchor: Anchor.center);
  }
}
