// Sprites, brasas e brilhos usados pelos perigos da Fúria da Árvore.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../binary_tree_assets.dart';
import 'fury_config.dart';

class FurySprites {
  FurySprites._(this.fire, this.wisp);

  final SpriteAnimation fire;
  final SpriteAnimation wisp;

  static Future<FurySprites> load() async {
    Future<SpriteAnimation> sheet(
      String path,
      Vector2 frame,
      int count,
      double step,
    ) async {
      final s = SpriteSheet(
        image: await Flame.images.load(path),
        srcSize: frame,
      );
      return SpriteAnimation.spriteList([
        for (var i = 0; i < count; i++) s.getSpriteById(i),
      ], stepTime: step);
    }

    return FurySprites._(
      await sheet(binaryTreeFuryFireAssetPath, Vector2(320, 180), 31, 0.05),
      await sheet(binaryTreeFuryWispAssetPath, Vector2(116, 54), 16, 0.045),
    );
  }
}

class _Ember {
  _Ember(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color);

  double x;
  double y;
  final double vx;
  final double vy;
  final double life;
  final double size;
  final Color color;
  double age = 0;
}

class EmberField {
  final math.Random _random = math.Random();
  final List<_Ember> _embers = [];
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  bool get isEmpty => _embers.isEmpty;

  void emit({
    required double x,
    required double y,
    double spreadX = 0,
    double spreadY = 0,
    double speed = 40,
    double life = 1.0,
    int count = 1,
  }) {
    for (var i = 0; i < count; i++) {
      _embers.add(
        _Ember(
          x + (_random.nextDouble() * 2 - 1) * spreadX,
          y + (_random.nextDouble() * 2 - 1) * spreadY,
          (_random.nextDouble() * 2 - 1) * speed * 0.3,
          -speed * (0.6 + _random.nextDouble() * 0.8),
          life * (0.6 + _random.nextDouble() * 0.6),
          _random.nextBool() ? 2 : 3,
          _random.nextDouble() < 0.6 ? furyEmberViolet : furyEmberOrange,
        ),
      );
    }
  }

  void update(double dt) {
    for (final e in _embers) {
      e.age += dt;
      e.x += (e.vx + math.sin(e.age * 6 + e.y) * 8) * dt;
      e.y += e.vy * dt;
    }
    _embers.removeWhere((e) => e.age >= e.life);
  }

  void render(Canvas canvas) {
    for (final e in _embers) {
      final k = math.min(e.age * 8, 1 - e.age / e.life);
      _paint.color = e.color.withValues(alpha: k);
      canvas.drawRect(Rect.fromLTWH(e.x, e.y, e.size, e.size), _paint);
    }
  }

  void clear() => _embers.clear();
}

final Paint _glowPaint = Paint()..blendMode = BlendMode.plus;

void drawFuryGlow(
  Canvas canvas,
  Offset center,
  double radius,
  Color color,
  double alpha, {
  double squash = 1,
}) {
  if (alpha <= 0 || radius <= 0) {
    return;
  }
  _glowPaint.shader = Gradient.radial(Offset.zero, radius, [
    color.withValues(alpha: alpha.clamp(0.0, 1.0)),
    color.withValues(alpha: 0),
  ]);
  canvas
    ..save()
    ..translate(center.dx, center.dy)
    ..scale(1, squash)
    ..drawCircle(Offset.zero, radius, _glowPaint)
    ..restore();
}
