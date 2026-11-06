import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/text.dart';

import '../../../shared/physics/player_platform.dart';
import '../logica_fx_config.dart';

enum TempleRoute { permanent, upper, lower }

/// A mesma pedra e borda do piso da arena, recortadas em patamares.
class TemplePlatform extends PositionComponent implements PlayerPlatform {
  TemplePlatform({
    required double x,
    required double top,
    required double width,
    this.route = TempleRoute.permanent,
    this.suspended = false,
    this.marker = '',
  }) : super(
         position: Vector2(x, top),
         size: Vector2(width, 60),
         priority: logicPriorityGround,
       );

  final TempleRoute route;
  final bool suspended;
  final String marker;
  bool enabled = true;
  bool warning = false;
  bool combatWarning = false;
  double _clock = 0;
  late Sprite _deck;
  late Sprite _support;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;
  final TextPaint _label = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 11,
      color: logicCyanHot,
    ),
  );

  @override
  bool get isSolid => enabled;

  @override
  double get platformTopY => position.y;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(
      'phases/logica/temple/temple-ground.png',
    );
    _deck = Sprite(image, srcSize: Vector2(image.width.toDouble(), 120));
    _support = Sprite(
      image,
      srcPosition: Vector2(480, 395),
      srcSize: Vector2(72, 92),
    );
    await add(
      RectangleHitbox(
        size: Vector2(size.x, 28),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  @override
  void render(Canvas canvas) {
    final flashing = warning || combatWarning;
    final alpha = !enabled
        ? (combatWarning ? 0.18 + 0.35 * math.sin(_clock * 16).abs() : 0.18)
        : flashing
        ? 0.65 + 0.35 * math.sin(_clock * 16).abs()
        : 1.0;
    _paint.color = Color.fromRGBO(255, 255, 255, alpha);
    if (!suspended && enabled) {
      for (var y = size.y - 4; y < logicArenaHeight * 3 - position.y; y += 46) {
        _support.render(
          canvas,
          position: Vector2(size.x / 2 - 18, y),
          size: Vector2(36, 46),
          overridePaint: _paint,
        );
      }
    } else if (suspended && enabled) {
      final chain = Paint()
        ..color = const Color(0xFF665044).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final x in [18.0, size.x - 18]) {
        for (var y = -position.y - 40; y < 0; y += 9) {
          canvas.drawOval(Rect.fromLTWH(x, y, 3, 7), chain);
        }
      }
    }
    canvas.save();
    final slab = Path()
      ..moveTo(0, 0)
      ..lineTo(size.x, 0)
      ..lineTo(size.x, size.y - 10)
      ..lineTo(size.x - 12, size.y)
      ..lineTo(12, size.y)
      ..lineTo(0, size.y - 10)
      ..close();
    canvas.clipPath(slab);
    final tileWidth = _deck.srcSize.x / 2;
    for (var x = 0.0; x < size.x; x += tileWidth) {
      _deck.render(
        canvas,
        position: Vector2(x, 0),
        size: Vector2(tileWidth, size.y),
        overridePaint: _paint,
      );
    }
    canvas.restore();
    // Acabamentos laterais fecham o corte, sem esticar os blocos da textura.
    final edge = Paint()
      ..color = const Color(0xFF34283A).withValues(alpha: alpha);
    canvas.drawLine(
      const Offset(1, 14),
      Offset(1, size.y - 10),
      edge..strokeWidth = 3,
    );
    canvas.drawLine(
      Offset(size.x - 1, 14),
      Offset(size.x - 1, size.y - 10),
      edge,
    );
    final rim = Paint()
      ..color = (route == TempleRoute.lower ? logicAmber : logicCyan)
          .withValues(alpha: enabled ? alpha : 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(1, 2), Offset(size.x - 1, 2), rim);
    rim.color = const Color(0xFF241C30).withValues(alpha: alpha);
    canvas.drawLine(
      Offset(12, size.y - 1),
      Offset(size.x - 12, size.y - 1),
      rim,
    );
    if (marker.isNotEmpty && enabled) {
      _label.render(
        canvas,
        marker,
        Vector2(size.x / 2, 30),
        anchor: Anchor.center,
      );
    }
  }
}

class TempleCheckpoint extends PositionComponent {
  TempleCheckpoint({required super.position, required this.active})
    : super(priority: logicPriorityGroundFx);

  final bool Function() active;
  Color get crystalColor => active() ? logicCyan : logicAmber;
  double _clock = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  @override
  void render(Canvas canvas) {
    final lit = active();
    final color = crystalColor;
    final paint = Paint()..color = const Color(0xFF473547);
    canvas.drawRect(const Rect.fromLTWH(-19, -12, 38, 12), paint);
    final crystal = Path()
      ..moveTo(0, -65)
      ..lineTo(13, -40)
      ..lineTo(0, -17)
      ..lineTo(-13, -40)
      ..close();
    paint.color = color.withValues(alpha: lit ? 0.9 : 0.4);
    canvas.drawPath(crystal, paint);
    paint
      ..color = logicCyanHot
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawPath(crystal, paint);
    paint
      ..style = PaintingStyle.fill
      ..shader = Gradient.radial(const Offset(0, -40), 43, [
        color.withValues(
          alpha: (lit ? 0.25 : 0.08) + 0.04 * math.sin(_clock * 2),
        ),
        color.withValues(alpha: 0),
      ]);
    canvas.drawCircle(const Offset(0, -40), 43, paint);
  }
}
