// Riscos de vento girando em volta do arquipélago no Ato II: mostram para
// que lado as arestas de mão única apontam.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../grafos_fx_config.dart';
import '../graph/archipelago_graph.dart';

class WindStreaks extends Component {
  WindStreaks({required this.center, required this.radiusX, required this.radiusY})
    : super(priority: grafosPriorityWind);

  final Vector2 center;
  final double radiusX;
  final double radiusY;

  /// Vento atual; sem vento os riscos somem aos poucos.
  WindRule? wind;

  double _strength = 0;
  final math.Random _random = math.Random(11);
  final List<_Streak> _streaks = [];
  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static const int _count = 46;

  @override
  void update(double dt) {
    super.update(dt);
    final target = wind == null ? 0.0 : 1.0;
    _strength += (target - _strength) * (1 - math.exp(-2 * dt));
    if (_streaks.isEmpty) {
      for (var i = 0; i < _count; i++) {
        _streaks.add(_spawn(_random.nextDouble()));
      }
    }
    final sign = (wind?.clockwise ?? true) ? 1.0 : -1.0;
    for (final s in _streaks) {
      s.angle += sign * s.speed * dt;
      s.life += dt;
      if (s.life > s.duration) {
        final fresh = _spawn(0);
        s
          ..angle = fresh.angle
          ..ring = fresh.ring
          ..speed = fresh.speed
          ..life = 0
          ..duration = fresh.duration;
      }
    }
  }

  _Streak _spawn(double age) {
    final duration = 1.5 + _random.nextDouble() * 1.5;
    return _Streak(
      angle: _random.nextDouble() * 2 * math.pi,
      ring: 0.35 + _random.nextDouble() * 0.85,
      speed: 0.35 + _random.nextDouble() * 0.25,
      duration: duration,
      life: age * duration,
    );
  }

  @override
  void render(Canvas canvas) {
    if (_strength < 0.02) return;
    final sign = (wind?.clockwise ?? true) ? 1.0 : -1.0;
    for (final s in _streaks) {
      final fade = math.sin(math.pi * (s.life / s.duration).clamp(0.0, 1.0));
      _paint
        ..strokeWidth = 2
        ..color = grafosWind.withValues(alpha: 0.28 * fade * _strength);
      final path = Path();
      const steps = 6;
      for (var i = 0; i <= steps; i++) {
        final a = s.angle - sign * i * 0.025;
        final p = Offset(
          center.x + math.cos(a) * radiusX * s.ring,
          center.y + math.sin(a) * radiusY * s.ring,
        );
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(path, _paint);
    }
  }
}

class _Streak {
  _Streak({
    required this.angle,
    required this.ring,
    required this.speed,
    required this.duration,
    required this.life,
  });

  double angle;
  double ring;
  double speed;
  double duration;
  double life;
}
