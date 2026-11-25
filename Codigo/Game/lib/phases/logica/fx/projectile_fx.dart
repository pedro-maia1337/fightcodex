// Peças dos projéteis da Sentinela: o clarão do disparo e a frente da
// onda do martelo correndo pelo chão. Tudo aditivo, com começo rápido e fim suave
// (as mesmas curvas dos efeitos de impacto em `logic_fx.dart`).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../logica_fx_config.dart';

double _easeOut(double t) {
  final k = 1 - t.clamp(0.0, 1.0);
  return 1 - k * k * k;
}

/// Clarão do disparo: um brilho redondo, quatro raios em estrela que
/// esticam na direção do tiro e somem em [duration] s.
class MuzzleFlash extends PositionComponent {
  MuzzleFlash({
    required super.position,
    required this.direction,
    this.color = logicAmber,
    this.radius = 46,
    this.duration = 0.16,
  }) : super(priority: logicPriorityImpactFx);

  final Vector2 direction;
  final Color color;
  final double radius;
  final double duration;
  double _age = 0;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final fade = 1 - k;
    final r = radius * (0.6 + 0.6 * _easeOut(k));
    _paint
      ..style = PaintingStyle.fill
      ..strokeWidth = 0
      ..shader = Gradient.radial(Offset.zero, r, [
        logicAmberHot.withValues(alpha: 0.95 * fade),
        color.withValues(alpha: 0.5 * fade),
        color.withValues(alpha: 0),
      ], const [0, 0.35, 1]);
    canvas.drawCircle(Offset.zero, r, _paint);
    _paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final base = math.atan2(direction.y, direction.x);
    for (var i = 0; i < 4; i++) {
      final a = base + i * math.pi / 2;
      final long = i == 0 ? 2.2 : 1.0;
      final reach = radius * long * (0.5 + 0.8 * _easeOut(k));
      _paint
        ..strokeWidth = (i == 0 ? 6 : 3.5) * fade + 0.5
        ..color = logicAmberHot.withValues(alpha: 0.9 * fade);
      canvas.drawLine(
        Offset(math.cos(a), math.sin(a)) * reach * 0.25,
        Offset(math.cos(a), math.sin(a)) * reach,
        _paint,
      );
    }
  }
}

/// A frente da onda do martelo: uma faixa de luz rente ao chão que corre do
/// pé da Sentinela até a borda da arena, deixando rastro.
class GroundWaveFront extends Component {
  GroundWaveFront({
    required this.originX,
    required this.endX,
    required this.floorAt,
    required this.speed,
    this.color = logicAmber,
  }) : super(priority: logicPriorityImpactFx);

  final double originX;
  final double endX;

  /// O chão em x (onde a faixa passa).
  final double Function(double x) floorAt;
  final double speed;
  final Color color;

  double _age = 0;
  double _fade = 1;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  int get _dir => endX >= originX ? 1 : -1;

  /// Onde a frente está agora.
  double get frontX {
    final x = originX + _dir * speed * _age;
    return _dir > 0 ? math.min(x, endX) : math.max(x, endX);
  }

  bool get arrived => frontX == endX;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (arrived) {
      _fade -= dt * 4;
      if (_fade <= 0) removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final x = frontX;
    final y = floorAt(x);
    final back = x - _dir * 220;
    // Rastro aceso no chão, da frente para trás.
    _paint.shader = Gradient.linear(
      Offset(x, 0),
      Offset(back, 0),
      [
        logicAmberHot.withValues(alpha: 0.75 * _fade),
        color.withValues(alpha: 0.3 * _fade),
        color.withValues(alpha: 0),
      ],
      const [0, 0.3, 1],
    );
    canvas.drawRect(
      Rect.fromLTRB(math.min(x, back), y - 10, math.max(x, back), y + 4),
      _paint,
    );
    // A crista: uma lâmina de luz que se ergue na frente.
    _paint.shader = Gradient.radial(Offset(x, y - 8), 46, [
      logicAmberHot.withValues(alpha: 0.85 * _fade),
      color.withValues(alpha: 0.35 * _fade),
      color.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas
      ..save()
      ..translate(x, y - 8)
      ..scale(0.55, 1.25)
      ..translate(-x, -(y - 8))
      ..drawCircle(Offset(x, y - 8), 46, _paint)
      ..restore();
    _paint.shader = null;
  }
}
