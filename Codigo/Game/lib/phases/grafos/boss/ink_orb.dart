// Gota de tinta que o Cartógrafo atira: anda em linha reta e machuca.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../grafos_fx_config.dart';
import 'cartographer_config.dart';

/// Some ao fim de [inkOrbLifetime], ao acertar o player (o diretor checa a
/// distância) ou ao levar um golpe de espada.
///
/// Com [route] vira um cometa de tinta (Ato II): em vez de seguir reto,
/// corre de ponto em ponto (as ilhas da árvore da busca) com [routeSpeed]
/// e some no último.
class InkOrb extends PositionComponent {
  InkOrb({
    required Vector2 position,
    required this.velocity,
    this.route = const [],
    this.routeSpeed = 0,
  }) : super(
        position: position,
        size: Vector2.all(inkOrbRadius * 2),
        anchor: Anchor.center,
        priority: grafosPriorityProjectiles,
      );

  final Vector2 velocity;
  final List<Vector2> route;
  final double routeSpeed;
  int _leg = 0;
  double _age = 0;

  bool get isComet => route.isNotEmpty;
  bool _popped = false;

  bool get isDangerous => !_popped && _age > 0.15;

  final Paint _paint = Paint();
  final List<Vector2> _trail = [];

  @override
  Future<void> onLoad() async {
    await add(
      CircleHitbox(radius: inkOrbRadius, collisionType: CollisionType.passive),
    );
  }

  void pop() {
    _popped = true;
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    _trail.insert(0, position.clone());
    if (_trail.length > 6) _trail.removeLast();
    if (isComet) {
      _followRoute(dt);
      return;
    }
    position.add(velocity * dt);
    if (_age > inkOrbLifetime) removeFromParent();
  }

  void _followRoute(double dt) {
    var step = routeSpeed * dt;
    while (step > 0 && _leg < route.length) {
      final goal = route[_leg];
      final toGoal = goal - position;
      final distance = toGoal.length;
      if (distance <= step) {
        position.setFrom(goal);
        step -= distance;
        _leg++;
      } else {
        velocity.setFrom(toGoal..scale(routeSpeed / distance));
        position.add(toGoal..scale(step / routeSpeed));
        step = 0;
      }
    }
    if (_leg >= route.length) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final center = Offset(size.x / 2, size.y / 2);
    for (var i = 0; i < _trail.length; i++) {
      final offset = (_trail[i] - position).toOffset() + center;
      _paint.color = const Color(
        0xFF5B2A86,
      ).withValues(alpha: 0.35 * (1 - i / _trail.length));
      canvas.drawCircle(offset, inkOrbRadius * (1 - i * 0.12), _paint);
    }
    final pulse = 1 + 0.12 * math.sin(_age * 18) + (isComet ? 0.25 : 0);
    _paint.color = const Color(0xFFB08CFF).withValues(alpha: 0.35);
    canvas.drawCircle(center, inkOrbRadius * 1.5 * pulse, _paint);
    _paint.color = const Color(0xFF1A0F2E);
    canvas.drawCircle(center, inkOrbRadius, _paint);
    _paint.color = const Color(0xFFD9C8FF);
    canvas.drawCircle(center + const Offset(-3, -3), 2.2, _paint);
  }
}
