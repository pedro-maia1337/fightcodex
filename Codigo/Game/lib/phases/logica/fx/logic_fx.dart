// Efeitos de impacto da fase de Lógica, todos procedurais e de uso único:
// luz aditiva, anéis de choque no chão, faíscas, estilhaços de pedra,
// marcas de queimado e glifos de código que sobem e somem.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../logica_fx_config.dart';

final math.Random _random = math.Random();

double _easeOut(double t) {
  final k = 1 - t.clamp(0.0, 1.0);
  return 1 - k * k * k;
}

/// Base dos efeitos: conta a idade e se remove ao fim de [duration].
abstract class _TimedFx extends PositionComponent {
  _TimedFx({
    required Vector2 position,
    required this.duration,
    super.priority = logicPriorityImpactFx,
  }) : super(position: position);

  final double duration;
  double age = 0;

  double get progress => (age / duration).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    age += dt;
    if (age >= duration) {
      removeFromParent();
    }
  }
}

/// Luz aditiva redonda (ou achatada) que cresce e se apaga.
class GlowPulse extends _TimedFx {
  GlowPulse({
    required super.position,
    required this.color,
    required this.radius,
    super.duration = 0.35,
    this.squash = 1,
    this.peak = 0.85,
    this.grow = 0.5,
    super.priority,
  });

  final Color color;
  final double radius;
  final double squash;
  final double peak;
  final double grow;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    final k = progress;
    final r = radius * (1 - grow + grow * _easeOut(k));
    final alpha = peak * (1 - k) * (1 - k);
    if (alpha <= 0.005 || r <= 0) return;
    _paint.shader = Gradient.radial(Offset.zero, r, [
      color.withValues(alpha: alpha),
      color.withValues(alpha: alpha * 0.35),
      color.withValues(alpha: 0),
    ], const [0, 0.45, 1]);
    canvas
      ..save()
      ..scale(1, squash)
      ..drawCircle(Offset.zero, r, _paint)
      ..restore();
  }
}

/// Anel achatado que corre pelo chão a partir do ponto de impacto.
class ShockRing extends _TimedFx {
  ShockRing({
    required super.position,
    required this.color,
    double width = 260,
    double height = 46,
    this.thickness = 6,
    super.duration = 0.42,
    super.priority = logicPriorityGroundFx,
  }) : ringWidth = width,
       ringHeight = height;

  final Color color;
  final double ringWidth;
  final double ringHeight;
  final double thickness;
  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    final k = _easeOut(progress);
    final fade = 1 - progress;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: ringWidth * (0.15 + 0.85 * k),
      height: ringHeight * (0.15 + 0.85 * k),
    );
    _paint
      ..strokeWidth = thickness * fade + 1
      ..color = color.withValues(alpha: 0.9 * fade);
    canvas.drawOval(rect, _paint);
    _paint
      ..strokeWidth = thickness * 2.6 * fade + 2
      ..color = color.withValues(alpha: 0.22 * fade);
    canvas.drawOval(rect.deflate(thickness), _paint);
  }
}

class _Particle {
  _Particle(this.position, this.velocity, this.life, this.size, this.spin);

  final Vector2 position;
  final Vector2 velocity;
  final double life;
  final double size;
  final double spin;
  double angle = 0;
  bool resting = false;
}

/// Faíscas aditivas desenhadas como riscos na direção do movimento.
class SparkBurst extends _TimedFx {
  SparkBurst({
    required super.position,
    required this.color,
    this.hotColor = const Color(0xFFFFFFFF),
    int count = 14,
    double speed = 340,
    double spread = math.pi,
    double angle = -math.pi / 2,
    this.gravity = 900,
    this.drag = 2.5,
    double life = 0.45,
    super.priority,
  }) : super(duration: life) {
    for (var i = 0; i < count; i++) {
      final a = angle + (_random.nextDouble() - 0.5) * spread;
      final s = speed * (0.45 + _random.nextDouble() * 0.75);
      _particles.add(
        _Particle(
          Vector2.zero(),
          Vector2(math.cos(a), math.sin(a)) * s,
          life * (0.55 + _random.nextDouble() * 0.45),
          1.5 + _random.nextDouble() * 2,
          0,
        ),
      );
    }
  }

  final Color color;
  final Color hotColor;
  final double gravity;
  final double drag;
  final List<_Particle> _particles = [];
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    final damp = math.exp(-drag * dt);
    for (final p in _particles) {
      p.velocity
        ..scale(damp)
        ..y += gravity * dt;
      p.position.addScaled(p.velocity, dt);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final p in _particles) {
      final k = (age / p.life).clamp(0.0, 1.0);
      if (k >= 1) continue;
      final tail = p.velocity * 0.035;
      _paint
        ..strokeWidth = p.size * (1 - k * 0.6)
        ..color = Color.lerp(hotColor, color, math.min(1, k * 2.2))!
            .withValues(alpha: 1 - k * k);
      canvas.drawLine(
        p.position.toOffset(),
        (p.position - tail).toOffset(),
        _paint,
      );
    }
  }
}

/// Lascas de pedra que saltam, caem e quicam no chão.
class DebrisBurst extends _TimedFx {
  DebrisBurst({
    required super.position,
    required this.groundY,
    this.color = const Color(0xFFB07A45),
    this.shade = const Color(0xFF4A2B22),
    int count = 9,
    double speed = 300,
    double direction = 0,
    super.duration = 1.1,
    super.priority,
  }) {
    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 +
          (direction == 0 ? (_random.nextDouble() - 0.5) * 2.2 : direction *
              (0.2 + _random.nextDouble() * 0.9));
      final s = speed * (0.5 + _random.nextDouble() * 0.7);
      _particles.add(
        _Particle(
          Vector2.zero(),
          Vector2(math.cos(a), math.sin(a)) * s,
          duration,
          3 + _random.nextDouble() * 5,
          (_random.nextDouble() - 0.5) * 18,
        ),
      );
    }
  }

  final double groundY;
  final Color color;
  final Color shade;
  final List<_Particle> _particles = [];
  final Paint _paint = Paint()..isAntiAlias = false;

  @override
  void update(double dt) {
    super.update(dt);
    final floor = groundY - position.y;
    for (final p in _particles) {
      if (p.resting) continue;
      p.velocity.y += 1300 * dt;
      p.position.addScaled(p.velocity, dt);
      p.angle += p.spin * dt;
      if (p.position.y >= floor) {
        p.position.y = floor;
        if (p.velocity.y.abs() < 120) {
          p.resting = true;
        } else {
          p.velocity
            ..y *= -0.32
            ..x *= 0.6;
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final fade = progress < 0.7 ? 1.0 : 1 - (progress - 0.7) / 0.3;
    for (final p in _particles) {
      canvas
        ..save()
        ..translate(p.position.x, p.position.y)
        ..rotate(p.angle);
      final r = Rect.fromCenter(
        center: Offset.zero,
        width: p.size,
        height: p.size * 0.75,
      );
      _paint.color = shade.withValues(alpha: fade);
      canvas.drawRect(r.shift(const Offset(1, 1)), _paint);
      _paint.color = color.withValues(alpha: fade);
      canvas
        ..drawRect(r, _paint)
        ..restore();
    }
  }
}

/// Marca escura no chão com borda incandescente que esfria devagar.
class ScorchMark extends _TimedFx {
  ScorchMark({
    required super.position,
    this.markWidth = 120,
    this.glow = logicMagma,
    super.duration = 2.2,
    super.priority = logicPriorityGroundFx,
  });

  final double markWidth;
  final Color glow;
  final Paint _paint = Paint();
  final Paint _rim = Paint()
    ..style = PaintingStyle.stroke
    ..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    final fade = 1 - progress * progress;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: markWidth,
      height: markWidth * 0.16,
    );
    _paint.color = const Color(0xFF12060C).withValues(alpha: 0.55 * fade);
    canvas.drawOval(rect, _paint);
    final heat = math.max(0.0, 1 - progress * 2.2);
    if (heat <= 0) return;
    _rim
      ..strokeWidth = 2 + 3 * heat
      ..color = glow.withValues(alpha: 0.7 * heat);
    canvas.drawOval(rect.deflate(markWidth * 0.08), _rim);
  }
}

/// Um glifo de código (`if`, `i++`, `{ }`…) que salta e se dissolve.
class CodeGlyph extends _TimedFx {
  CodeGlyph({
    required super.position,
    required this.text,
    this.color = logicCyan,
    this.fontSize = 16,
    this.rise = 46,
    this.drift = 0,
    super.duration = 0.9,
    super.priority = logicPriorityImpactFx,
  });

  final String text;
  final Color color;
  final double fontSize;
  final double rise;
  final double drift;

  @override
  void render(Canvas canvas) {
    final k = progress;
    final pop = k < 0.15 ? 0.6 + 0.4 * (k / 0.15) * 1.25 : 1.0;
    final alpha = k < 0.6 ? 1.0 : 1 - (k - 0.6) / 0.4;
    final at = Vector2(drift * _easeOut(k), -rise * _easeOut(k));
    canvas
      ..save()
      ..translate(at.x, at.y)
      ..scale(pop);
    TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: fontSize,
        color: const Color(0xFF07020D).withValues(alpha: alpha * 0.8),
      ),
    ).render(canvas, text, Vector2(2, 2), anchor: Anchor.center);
    TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: fontSize,
        color: color.withValues(alpha: alpha),
        shadows: [Shadow(color: color.withValues(alpha: alpha), blurRadius: 8)],
      ),
    ).render(canvas, text, Vector2.zero(), anchor: Anchor.center);
    canvas.restore();
  }
}

/// Coluna de luz vertical que nasce no chão — o lado escolhido do if/else.
class LightPillar extends _TimedFx {
  LightPillar({
    required super.position,
    required this.color,
    this.beamWidth = 210,
    this.beamHeight = 420,
    super.duration = 0.45,
    super.priority = logicPriorityBossFx,
  });

  final Color color;
  final double beamWidth;
  final double beamHeight;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void render(Canvas canvas) {
    final k = progress;
    final alpha = (k < 0.15 ? k / 0.15 : 1 - (k - 0.15) / 0.85) * 0.75;
    final w = beamWidth * (1 - 0.6 * k);
    final rect = Rect.fromLTWH(-w / 2, -beamHeight, w, beamHeight);
    _paint.shader = Gradient.linear(
      Offset(0, -beamHeight),
      Offset.zero,
      [
        color.withValues(alpha: 0),
        color.withValues(alpha: alpha * 0.5),
        color.withValues(alpha: alpha),
      ],
      const [0, 0.6, 1],
    );
    canvas.drawRect(rect, _paint);
    _paint.shader = Gradient.linear(
      Offset(-w / 2, 0),
      Offset(w / 2, 0),
      [
        const Color(0x00000000),
        const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.6),
        const Color(0x00000000),
      ],
      const [0, 0.5, 1],
    );
    canvas.drawRect(Rect.fromLTWH(-w * 0.12, -beamHeight, w * 0.24, beamHeight), _paint);
  }
}
