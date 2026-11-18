// Raio numa aresta com tempestade: pisca como aviso e depois cai ao longo
// de toda a aresta.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../boss/cartographer_acts.dart';
import '../grafos_fx_config.dart';

enum BoltPhase { warning, striking, done }

class StormBolt extends Component {
  StormBolt({required this.from, required this.to})
    : super(priority: grafosPriorityHazards);

  /// Pontas do raio (mundo), na altura do corpo do player sobre as ilhas.
  final Vector2 from;
  final Vector2 to;

  BoltPhase _phase = BoltPhase.warning;
  BoltPhase get phase => _phase;
  double _timer = lightningWarning;
  double _clock = 0;

  /// Já machucou alguém neste golpe (um dano por raio).
  bool spent = false;

  /// Chamado quando o raio cai (som, flash, tremor).
  void Function()? onStrike;

  bool get isStriking => _phase == BoltPhase.striking;

  final math.Random _random = math.Random();
  List<Offset> _zigzag = const [];
  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  /// [point] está perto o bastante da aresta para levar o raio.
  bool hits(Vector2 point) {
    final ab = to - from;
    final lengthSquared = ab.length2;
    if (lengthSquared == 0) return point.distanceTo(from) <= lightningReach;
    final t = ((point - from).dot(ab) / lengthSquared).clamp(0.0, 1.0);
    final closest = from + ab * t;
    return point.distanceTo(closest) <= lightningReach;
  }

  void dismiss() {
    _phase = BoltPhase.done;
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    _timer -= dt;
    switch (_phase) {
      case BoltPhase.warning:
        if (_timer <= 0) {
          _phase = BoltPhase.striking;
          _timer = lightningStrike;
          _zigzag = _buildZigzag();
          onStrike?.call();
        }
      case BoltPhase.striking:
        if ((_clock * 30).floor().isEven) _zigzag = _buildZigzag();
        if (_timer <= 0) {
          _phase = BoltPhase.done;
          removeFromParent();
        }
      case BoltPhase.done:
        break;
    }
  }

  List<Offset> _buildZigzag() {
    const segments = 9;
    final a = from.toOffset();
    final b = to.toOffset();
    final d = b - a;
    final n = Offset(-d.dy, d.dx) / math.max(1, d.distance);
    return [
      for (var i = 0; i <= segments; i++)
        Offset.lerp(a, b, i / segments)! +
            (i == 0 || i == segments
                ? Offset.zero
                : n * (_random.nextDouble() * 2 - 1) * 16),
    ];
  }

  @override
  void render(Canvas canvas) {
    final a = from.toOffset();
    final b = to.toOffset();
    if (_phase == BoltPhase.warning) {
      final blink = (math.sin(_clock * 28) > 0) ? 1.0 : 0.35;
      final progress = 1 - (_timer / lightningWarning).clamp(0.0, 1.0);
      _paint
        ..strokeWidth = 2 + 2 * progress
        ..color = grafosLightning.withValues(alpha: 0.35 * blink + 0.2 * progress);
      canvas.drawLine(a, b, _paint);
      return;
    }
    if (_zigzag.isEmpty) return;
    final path = Path()..moveTo(_zigzag.first.dx, _zigzag.first.dy);
    for (final p in _zigzag.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    _paint
      ..strokeWidth = 14
      ..color = grafosLightning.withValues(alpha: 0.3);
    canvas.drawPath(path, _paint);
    _paint
      ..strokeWidth = 4
      ..color = const Color(0xFFFFFFFF);
    canvas.drawPath(path, _paint);
  }
}
