import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../duel/flat_ground.dart';
import '../duel/logic_guardian.dart';
import '../fx/logic_fx.dart';
import '../logica_fx_config.dart';
import '../traversal/bridge_arena.dart';
import '../traversal/temple_platform.dart';

enum IfElseState { scanning, warning, firing, recovery, finished, cancelled }

class IfElseAttack extends Component {
  IfElseAttack({
    required this.boss,
    required this.bridges,
    required this.center,
    required this.announce,
    this.tempo = 1,
  }) : super(priority: logicPriorityProjectile - 1);

  static const scanDuration = 1.5;
  static const warningDuration = 0.9;
  static const heightThreshold = 600.0;
  static const counterDuration = 2.0;
  final LogicGuardian boss;
  final LogicBridgeArena bridges;
  final FlatGround center;
  final void Function(String) announce;
  final double tempo;
  double get scanTime => math.max(1.2, scanDuration / tempo);
  double get warningTime => math.max(0.65, warningDuration / tempo);
  IfElseState state = IfElseState.scanning;
  double elapsed = 0;
  bool? lowBranch;
  bool dangerousLeft = false;
  bool wasHit = false;
  double _recovery = 0;
  final List<_BranchHazard> _hazards = [];
  final List<PositionComponent> _warned = [];
  final List<Vector2> _ends = [];
  final Paint _paint = Paint();
  bool get finished =>
      state == IfElseState.finished || state == IfElseState.cancelled;
  Vector2 get spherePosition =>
      boss.corePosition +
      Vector2(
        state == IfElseState.scanning
            ? math.sin(elapsed * math.pi * 2 / scanTime) * 90
            : 0,
        -45,
      );

  void advance(double dt) {
    if (finished) return;
    if (boss.isDefeated || boss.player.isDefeated) {
      cancel();
      return;
    }
    elapsed += dt;
    switch (state) {
      case IfElseState.scanning:
        if (elapsed >= scanTime) _chooseBranch();
      case IfElseState.warning:
        if (dangerousLeft != bridges.cyanActive) {
          dangerousLeft = bridges.cyanActive;
          elapsed = 0; // Uma troca de cristal sempre concede um aviso completo.
          _markWarning();
        }
        if (elapsed >= warningTime) _release();
      case IfElseState.firing:
        if (_hazards.every((hazard) => hazard.finished)) {
          state = IfElseState.recovery;
          elapsed = 0;
          _recovery = wasHit ? 0.65 : counterDuration;
          if (!wasHit) {
            boss.finishOrbSequence(counterDuration);
            announce('CONTRA-ATAQUE');
          } else {
            boss.finishCodeAttack();
          }
        }
      case IfElseState.recovery:
        if (elapsed >= _recovery) {
          state = IfElseState.finished;
          boss.prepareOrbSequence();
          removeFromParent();
        }
      case IfElseState.finished:
      case IfElseState.cancelled:
        break;
    }
  }

  void _chooseBranch() {
    final support = boss.player.supportingPlatform;
    final height = boss.player.isOnGround && support != null
        ? support.platformTopY
        : boss.player.position.y;
    lowBranch = height >= heightThreshold;
    dangerousLeft = bridges.cyanActive;
    for (final left in [true, false]) {
      final playerOnSide = (boss.player.position.x < boss.position.x) == left;
      final high = _surfaces(
        left,
      ).where((p) => p.position.y < heightThreshold).toList();
      _ends.add(
        !lowBranch! && playerOnSide
            ? boss.player.position - Vector2(0, 40)
            : high.isNotEmpty && !lowBranch!
            ? Vector2(
                high.first.position.x + high.first.size.x / 2,
                high.first.position.y - 40,
              )
            : Vector2(
                left ? 60 : LogicBridgeArena.width - 60,
                lowBranch! ? logicFloorTop - 24 : 510,
              ),
      );
    }
    boss.setIfElsePose(
      lowBranch! ? GuardianMotion.ifElseWindup : GuardianMotion.forWindup,
    );
    state = IfElseState.warning;
    elapsed = 0;
    _markWarning();
  }

  List<TemplePlatform> _surfaces(bool left) => [
    for (final index in (left ? [0, 1] : [2, 3]))
      ...bridges.banks[index].platforms,
    for (final index in (left ? [0, 1] : [2, 3])) bridges.refuges[index],
  ].where((p) => p.isSolid).toList();

  void _markWarning() {
    _clearWarning();
    for (final platform in _surfaces(dangerousLeft)) {
      if ((platform.platformTopY >= heightThreshold) == lowBranch) {
        platform.combatWarning = true;
        _warned.add(platform);
      }
    }
    if (lowBranch!) {
      center.combatWarning = true;
      _warned.add(center);
    }
  }

  void _clearWarning() {
    for (final platform in _warned) {
      if (platform is TemplePlatform) platform.combatWarning = false;
      if (platform is FlatGround) platform.combatWarning = false;
    }
    _warned.clear();
  }

  void _release() {
    _clearWarning();
    boss.setIfElsePose(
      lowBranch! ? GuardianMotion.ifElseStrike : GuardianMotion.forFiring,
    );
    if (lowBranch!) {
      add(
        GlowPulse(
          position: Vector2(boss.position.x, logicFloorTop),
          color: logicAmberHot,
          radius: 110,
        ),
      );
      add(
        ShockRing(
          position: Vector2(boss.position.x, logicFloorTop),
          color: logicCyan,
          width: 260,
        ),
      );
    }
    for (var index = 0; index < 2; index++) {
      final left = index == 0;
      for (final destination in _destinations(index)) {
        final hazard = _BranchHazard(
          boss: boss,
          left: left,
          low: lowBranch!,
          dangerous: left == dangerousLeft,
          destination: destination,
          surfaces: _surfaces(left),
          onHit: () => wasHit = true,
          tempo: tempo,
        );
        _hazards.add(hazard);
        add(hazard);
      }
    }
    state = IfElseState.firing;
    elapsed = 0;
  }

  // A salva cobre a ponte alta e o salto; descer continua sendo uma esquiva.
  // As mesmas posições são usadas no aviso e no disparo, sem perseguir o jogador.
  List<Vector2> _destinations(int index) => lowBranch!
      ? [_ends[index]]
      : [
          for (final rise in [0.0, 56.0, 112.0])
            _ends[index] - Vector2(0, rise),
        ];

  void cancel() {
    _clearWarning();
    for (final hazard in _hazards) {
      hazard.cancel();
    }
    state = IfElseState.cancelled;
    removeFromParent();
  }

  @override
  void onRemove() {
    _clearWarning();
    super.onRemove();
  }

  @override
  void render(Canvas canvas) {
    if (state != IfElseState.scanning && state != IfElseState.warning) return;
    final sphere = spherePosition;
    _paint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = logicCyan.withValues(alpha: 0.25);
    canvas.drawCircle(Offset(sphere.x, sphere.y), 30, _paint);
    _paint.color = logicCyanHot;
    canvas.drawCircle(Offset(sphere.x, sphere.y), 11, _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (state == IfElseState.scanning) {
      final sweep = elapsed / scanTime * LogicBridgeArena.width;
      _paint.color = logicCyan.withValues(alpha: 0.45);
      canvas.drawLine(Offset(sphere.x, sphere.y), Offset(sweep, 760), _paint);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(sphere.x, sphere.y), radius: 25),
        -math.pi / 2,
        math.pi * 2 * (elapsed / scanTime).clamp(0, 1),
        false,
        _paint,
      );
    } else {
      for (var index = 0; index < 2; index++) {
        final danger = (index == 0) == dangerousLeft;
        _paint
          ..strokeWidth = danger ? 5 : 2
          ..color = danger
              ? logicAmberHot.withValues(
                  alpha: 0.55 + 0.4 * math.sin(elapsed * 12).abs(),
                )
              : logicCyan.withValues(alpha: 0.18);
        final end = _ends[index];
        final path = Path()..moveTo(sphere.x, sphere.y);
        if (lowBranch!) {
          var y = logicFloorTop - 24;
          path.lineTo(boss.position.x, y);
          final platforms =
              _surfaces(
                index == 0,
              ).where((p) => p.platformTopY >= heightThreshold).toList()..sort(
                (a, b) => index == 0
                    ? b.position.x.compareTo(a.position.x)
                    : a.position.x.compareTo(b.position.x),
              );
          for (final platform in platforms) {
            final near =
                platform.position.x + (index == 0 ? platform.size.x : 0);
            final far =
                platform.position.x + (index == 0 ? 0 : platform.size.x);
            path.lineTo(near, y);
            y = platform.platformTopY - 24;
            path
              ..lineTo(near, y)
              ..lineTo(far, y);
          }
          path.lineTo(end.x, y);
        } else {
          final origin = boss.corePosition;
          path
            ..lineTo(origin.x, origin.y)
            ..lineTo(end.x, end.y);
          for (final destination in _destinations(index).skip(1)) {
            path
              ..moveTo(origin.x, origin.y)
              ..lineTo(destination.x, destination.y);
          }
        }
        canvas.drawPath(path, _paint);
      }
    }
  }
}

class _BranchHazard extends PositionComponent {
  _BranchHazard({
    required this.boss,
    required this.left,
    required this.low,
    required this.dangerous,
    required this.destination,
    required this.surfaces,
    required this.onHit,
    required this.tempo,
  }) : super(
         position: low
             ? Vector2(boss.position.x, logicFloorTop - 24)
             : boss.corePosition,
         priority: logicPriorityProjectile,
       );
  final LogicGuardian boss;
  final bool left;
  final bool low;
  final bool dangerous;
  final Vector2 destination;
  final List<TemplePlatform> surfaces;
  final void Function() onHit;
  final double tempo;
  final Paint _paint = Paint();
  double _age = 0;
  bool finished = false;
  late final Vector2 _velocity =
      (destination - position).normalized() * (480 * tempo);

  @override
  void update(double dt) {
    super.update(dt);
    if (finished) return;
    if (boss.isDefeated || boss.player.isDefeated) {
      cancel();
      return;
    }
    _age += dt;
    if (low) {
      position.x += (left ? -1 : 1) * 570 * tempo * dt;
      for (final platform in surfaces) {
        if (platform.isSolid &&
            platform.platformTopY >= IfElseAttack.heightThreshold &&
            position.x >= platform.position.x &&
            position.x <= platform.position.x + platform.size.x) {
          position.y = platform.platformTopY - 24;
        }
      }
    } else {
      position += _velocity * dt;
    }
    final body = Rect.fromLTWH(
      boss.player.position.x - 16,
      boss.player.position.y - 74,
      32,
      74,
    );
    final dx = position.x - position.x.clamp(body.left, body.right);
    final dy = position.y - position.y.clamp(body.top, body.bottom);
    final radius = low ? 30.0 : 20.0;
    if (dangerous && dx * dx + dy * dy <= radius * radius) {
      if (boss.player.takeCombatDamage(
        1,
        reason: low ? 'onda condicional' : 'projétil condicional',
      )) {
        onHit();
        boss.player.stagger(direction: left ? -1 : 1);
      }
      parent?.add(
        GlowPulse(position: position.clone(), color: logicAmberHot, radius: 65),
      );
      cancel();
    } else if (_age >= 3 ||
        position.x < -60 ||
        position.x > LogicBridgeArena.width + 60) {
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
    final color = dangerous ? logicAmberHot : logicCyan;
    _paint
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: dangerous ? 0.9 : 0.16);
    if (low) {
      canvas.drawOval(const Rect.fromLTWH(-32, -20, 64, 44), _paint);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawArc(
        const Rect.fromLTWH(-38, -32, 76, 64),
        math.pi,
        math.pi,
        false,
        _paint,
      );
    } else {
      canvas.drawCircle(Offset.zero, 15, _paint);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawLine(
        Offset.zero,
        Offset(-_velocity.x * 0.08, -_velocity.y * 0.08),
        _paint,
      );
    }
  }
}
