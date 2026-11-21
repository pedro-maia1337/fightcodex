import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../duel/flat_ground.dart';
import '../duel/for_fireball.dart';
import '../duel/logic_guardian.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';
import '../traversal/bridge_arena.dart';
import '../traversal/temple_platform.dart';

enum WhileState {
  warning,
  interval,
  breaking,
  counterattack,
  finished,
  cancelled,
}

class WhileAttack extends Component {
  WhileAttack({
    required this.boss,
    required this.bridges,
    required this.announce,
    this.tempo = 1,
  }) : super(priority: logicPriorityProjectile - 1) {
    boss.prepareOrbSequence();
    boss.codeShieldActive = true;
    boss.codeAttackLabel = 'while (cristal_laranja) { disparar(); }';
    boss.codeVariableLabel = 'while';
    _beginWarning();
    boss.emitEvent(GuardianEvent.whileWindup, boss.corePosition);
    announce('while (cristal_laranja): golpeie o cristal laranja com J!');
  }

  static const minimumWarning = 0.4;
  static const minimumInterval = 0.25;
  static const breakDuration = 0.45;
  static const counterDuration = 2.4;
  final LogicGuardian boss;
  final LogicBridgeArena bridges;
  final void Function(String) announce;
  final double tempo;
  WhileState state = WhileState.warning;
  double activeElapsed = 0;
  int shotsFired = 0;
  double lastShotAt = 0;
  double _remaining = 0;
  double _warningLength = 0;
  Vector2 _origin = Vector2.zero();
  Vector2 _aim = Vector2.zero();
  PositionComponent? _warned;
  final List<WhileProjectile> _projectiles = [];
  final Paint _paint = Paint();
  double get warningDuration =>
      math.max(minimumWarning, 0.85 / (1 + activeElapsed / 12) / tempo);
  double get intervalDuration =>
      math.max(minimumInterval, 0.5 / (1 + activeElapsed / 15) / tempo);
  bool get finished =>
      state == WhileState.finished || state == WhileState.cancelled;
  bool get powered =>
      !finished &&
      bridges.orangeActive &&
      (state == WhileState.warning || state == WhileState.interval);
  List<WhileProjectile> get projectiles => List.unmodifiable(_projectiles);
  Vector2 get aimPoint => _aim.clone();

  void advance(double dt) {
    if (finished) return;
    if (boss.isDefeated || boss.player.isDefeated) {
      cancel();
      return;
    }
    _projectiles.removeWhere((shot) => shot.finished);
    if ((state == WhileState.warning || state == WhileState.interval) &&
        !bridges.orangeActive) {
      _breakShield();
      return;
    }
    if ((state == WhileState.breaking || state == WhileState.counterattack) &&
        bridges.orangeActive) {
      activeElapsed = 0;
      boss.prepareOrbSequence();
      boss.codeShieldActive = true;
      _beginWarning();
      return;
    }
    _remaining = math.max(0, _remaining - dt);
    switch (state) {
      case WhileState.warning:
        activeElapsed += dt;
        if (_remaining == 0) _fire();
      case WhileState.interval:
        activeElapsed += dt;
        if (_remaining == 0) _beginWarning();
      case WhileState.breaking:
        if (_remaining == 0) {
          state = WhileState.counterattack;
          boss.finishOrbSequence(counterDuration);
          _remaining = counterDuration;
          announce('CONTRA-ATAQUE');
        }
      case WhileState.counterattack:
        if (_remaining == 0) {
          boss.prepareOrbSequence();
          state = WhileState.finished;
          removeFromParent();
        }
      case WhileState.finished:
      case WhileState.cancelled:
        break;
    }
  }

  void _beginWarning() {
    _clearWarning();
    boss.setIfElsePose(GuardianMotion.forWindup);
    _origin = boss.muzzlePosition;
    _aim = boss.player.position - Vector2(0, 40);
    final support = boss.player.supportingPlatform;
    if (support is PositionComponent) {
      _warned = support as PositionComponent;
      if (support is TemplePlatform) support.combatWarning = true;
      if (support is FlatGround) support.combatWarning = true;
    }
    _warningLength = warningDuration;
    _remaining = _warningLength;
    state = WhileState.warning;
  }

  void _fire() {
    _clearWarning();
    boss.setIfElsePose(GuardianMotion.forFiring);
    final shot = WhileProjectile(
      position: _origin.clone(),
      aim: _aim.clone(),
      boss: boss,
      powered: () => powered,
      tempo: tempo,
    );
    _projectiles.add(shot);
    add(shot);
    boss.codeVariableLabel = 'loop #${shotsFired + 1}';
    boss.emitEvent(GuardianEvent.forShot, _origin.clone());
    if (boss.forReleaseFrames.isNotEmpty) {
      add(
        ForFireballRelease(
          position: _origin.clone(),
          frames: boss.forReleaseFrames,
        ),
      );
    }
    add(
      GlowPulse(
        position: _origin.clone(),
        color: logicAmberHot,
        radius: 75,
        duration: 0.22,
      ),
    );
    shotsFired++;
    lastShotAt = activeElapsed;
    state = WhileState.interval;
    _remaining = intervalDuration;
  }

  void _breakShield() {
    _clearWarning();
    _clearShots();
    boss.codeShieldActive = false;
    boss.prepareOrbSequence();
    boss.emitEvent(GuardianEvent.attackEnd, boss.corePosition);
    boss.emitEvent(GuardianEvent.whilePulse, boss.position.clone());
    state = WhileState.breaking;
    _remaining = breakDuration;
    add(
      CodeGlyph(
        position: boss.corePosition + Vector2(0, -110),
        text: 'break;',
        color: logicCyanHot,
      ),
    );
    add(
      GlowPulse(
        position: boss.corePosition,
        color: logicCyanHot,
        radius: 240,
        duration: breakDuration,
      ),
    );
    add(
      ShockRing(
        position: boss.position.clone(),
        color: logicCyanHot,
        width: 420,
        height: 68,
      ),
    );
    add(
      SparkBurst(
        position: boss.corePosition,
        color: logicAmber,
        hotColor: logicCyanHot,
        count: 28,
        speed: 340,
        life: 0.45,
      ),
    );
    announce('break; — ESCUDO QUEBRADO!');
  }

  void _clearWarning() {
    final support = _warned;
    if (support is TemplePlatform) support.combatWarning = false;
    if (support is FlatGround) support.combatWarning = false;
    _warned = null;
  }

  void _clearShots() {
    for (final shot in _projectiles) {
      shot.cancel();
    }
    _projectiles.clear();
  }

  void cancel() {
    _clearWarning();
    _clearShots();
    boss.codeShieldActive = false;
    state = WhileState.cancelled;
    removeFromParent();
  }

  @override
  void onRemove() {
    _clearWarning();
    _clearShots();
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    if (finished || state == WhileState.counterattack) return;
    final core = boss.corePosition;
    final field = Rect.fromCenter(
      center: Offset(boss.position.x, boss.position.y - 140),
      width: 430,
      height: 320,
    );
    _paint
      ..shader = null
      ..style = PaintingStyle.stroke;
    if (state == WhileState.breaking) {
      final progress = 1 - _remaining / breakDuration;
      _paint
        ..color = logicCyanHot.withValues(alpha: 1 - progress)
        ..strokeWidth = 4;
      final expanding = field.inflate(progress * 45);
      for (var i = 0; i < 6; i++) {
        canvas.drawArc(
          expanding,
          i * math.pi / 3 + progress,
          math.pi / 5,
          false,
          _paint,
        );
      }
      return;
    }
    for (final crystal in bridges.crystals.where(
      (crystal) => crystal.index >= 2,
    )) {
      _paint
        ..color = logicAmber.withValues(alpha: 0.45)
        ..strokeWidth = 3;
      final source = crystal.position - Vector2(0, 40);
      canvas.drawLine(
        Offset(source.x, source.y),
        Offset(core.x, core.y),
        _paint,
      );
      final progress = (activeElapsed * 0.8) % 1;
      final pulse = source + (core - source) * progress;
      _paint
        ..style = PaintingStyle.fill
        ..color = logicAmberHot;
      canvas.drawCircle(Offset(pulse.x, pulse.y), 5, _paint);
      _paint.style = PaintingStyle.stroke;
    }
    _paint
      ..style = PaintingStyle.fill
      ..color = logicAmber.withValues(alpha: 0.06);
    canvas.drawOval(field, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = logicAmberHot.withValues(
        alpha: 0.55 + 0.25 * math.sin(activeElapsed * 4).abs(),
      );
    canvas.drawOval(field, _paint);
    if (state == WhileState.warning) {
      final charge = (1 - _remaining / _warningLength).clamp(0.0, 1.0);
      _paint
        ..color = logicAmberHot.withValues(alpha: 0.3 + 0.6 * charge)
        ..strokeWidth = 2 + 2 * charge;
      canvas.drawLine(
        Offset(_origin.x, _origin.y),
        Offset(_aim.x, _aim.y),
        _paint,
      );
      canvas.drawCircle(Offset(_aim.x, _aim.y), 20, _paint);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(_origin.x, _origin.y), radius: 28),
        -math.pi / 2,
        math.pi * 2 * charge,
        false,
        _paint,
      );
      _paint
        ..style = PaintingStyle.fill
        ..color = logicAmberHot.withValues(alpha: 0.5 + charge * 0.5);
      canvas.drawCircle(Offset(_origin.x, _origin.y), 8 + charge * 7, _paint);
    }
  }
}

class WhileProjectile extends PositionComponent {
  WhileProjectile({
    required Vector2 position,
    required Vector2 aim,
    required this.boss,
    required this.powered,
    double tempo = 1,
  }) : velocity = (aim - position).normalized() * (460 * tempo),
       super(position: position, priority: logicPriorityProjectile);
  final LogicGuardian boss;
  final bool Function() powered;
  final Vector2 velocity;
  bool finished = false;
  double _age = 0;
  double _emberClock = 0;
  final Paint _paint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    if (finished) return;
    if (!powered() || boss.isDefeated || boss.player.isDefeated) {
      cancel();
      return;
    }
    _age += dt;
    _emberClock -= dt;
    if (_emberClock <= 0) {
      _emberClock = 0.05;
      parent?.add(
        SparkBurst(
          position: position.clone(),
          color: logicMagma,
          hotColor: logicAmberHot,
          count: 2,
          speed: 80,
          spread: math.pi * 2,
          gravity: -50,
          life: 0.35,
          priority: logicPriorityProjectile - 1,
        ),
      );
    }
    position += velocity * dt;
    final player = boss.player;
    final body = Rect.fromLTWH(
      player.position.x - 16,
      player.position.y - 74,
      32,
      74,
    );
    final dx = position.x - position.x.clamp(body.left, body.right);
    final dy = position.y - position.y.clamp(body.top, body.bottom);
    if (dx * dx + dy * dy <= 20 * 20) {
      if (player.takeCombatDamage(1, reason: 'disparo contínuo')) {
        player.stagger(direction: velocity.x >= 0 ? 1 : -1);
      }
      if (boss.forImpactFrames.isNotEmpty) {
        parent?.add(
          ForFireballImpact(
            position: position.clone(),
            frames: boss.forImpactFrames,
          ),
        );
      }
      parent?.add(
        GlowPulse(position: position.clone(), color: logicAmberHot, radius: 85),
      );
      cancel();
    } else if (_age >= 3.4 ||
        position.x < -80 ||
        position.x > LogicBridgeArena.width + 80 ||
        position.y < -120 ||
        position.y > 1041) {
      cancel();
    }
  }

  void cancel() {
    finished = true;
    removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    if (finished) return;
    _paint
      ..style = PaintingStyle.fill
      ..shader = Gradient.radial(Offset.zero, 42, [
        logicAmber.withValues(alpha: 0.55),
        logicAmber.withValues(alpha: 0),
      ]);
    canvas.drawCircle(Offset.zero, 42, _paint);
    final fireFrames = boss.forFireballFrames;
    if (fireFrames.isNotEmpty) {
      final trailFrames = boss.forFlameTrailFrames;
      if (trailFrames.isNotEmpty) {
        canvas.save();
        canvas.rotate(math.atan2(-velocity.y, -velocity.x));
        trailFrames[(_age / 0.065).floor() % trailFrames.length].render(
          canvas,
          position: Vector2(-12, -44),
          size: Vector2(142, 88),
          overridePaint: Paint()..filterQuality = FilterQuality.none,
        );
        canvas.restore();
      }
      canvas.save();
      if (velocity.x > 0) canvas.scale(-1, 1);
      fireFrames[(_age / 0.07).floor() % fireFrames.length].render(
        canvas,
        position: Vector2(-38, -26),
        size: Vector2(76, 52),
        overridePaint: Paint()..filterQuality = FilterQuality.none,
      );
      canvas.restore();
      return;
    }
    _paint
      ..shader = null
      ..color = logicAmberHot;
    canvas.drawCircle(Offset.zero, 13, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = logicAmber;
    canvas.drawLine(
      Offset.zero,
      Offset(-velocity.x * 0.06, -velocity.y * 0.06),
      _paint,
    );
  }
}
