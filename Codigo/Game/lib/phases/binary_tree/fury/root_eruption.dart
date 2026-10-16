// Raízes irrompem: uma onda de fogo que varre o chão da arena.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import 'fury_config.dart';
import 'fury_fx.dart';

class _Geyser {
  _Geyser(this.x, this.at);

  final double x;
  final double at;
  SpriteAnimationComponent? plume;
  bool erupted = false;
}

class RootEruption extends PositionComponent {
  RootEruption({
    required List<double> xs,
    required this.floorY,
    required this.fire,
    required this.onErupt,
  }) : _geysers = [
         for (var i = 0; i < xs.length; i++)
           _Geyser(xs[i], furyEruptionTelegraph + i * furyEruptionStep),
       ],
       super(priority: furyPriorityEruption);

  final double floorY;
  final SpriteAnimation fire;
  final void Function(double x) onErupt;

  final List<_Geyser> _geysers;
  final EmberField _embers = EmberField();
  final Paint _crack = Paint()..blendMode = BlendMode.plus;

  double _t = 0;
  double _emitClock = 0;

  double get _end => _geysers.last.at + furyEruptionActive + 0.4;

  Rect _zone(_Geyser g) => Rect.fromLTRB(
    g.x - furyEruptionHalfWidth,
    floorY - furyEruptionHeight,
    g.x + furyEruptionHalfWidth,
    floorY + 4,
  );

  Rect? hit(Rect body) {
    for (final g in _geysers) {
      final since = _t - g.at;
      if (since >= 0 && since <= furyEruptionActive) {
        final zone = _zone(g);
        if (zone.overlaps(body)) {
          return zone;
        }
      }
    }
    return null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    _emitClock += dt;
    _embers.update(dt);
    final emit = _emitClock > 0.06;
    if (emit) {
      _emitClock = 0;
    }

    for (final g in _geysers) {
      final since = _t - g.at;
      if (since < 0) {
        if (emit) {
          _embers.emit(
            x: g.x,
            y: floorY - 2,
            spreadX: 30,
            speed: 50,
            life: 0.5,
          );
        }
        continue;
      }
      if (!g.erupted) {
        g.erupted = true;
        final plume = SpriteAnimationComponent(
          animation: fire,
          anchor: Anchor.bottomCenter,
          position: Vector2(g.x, floorY + 6),
          size: Vector2(furyEruptionHalfWidth * 3.4, furyEruptionHeight * 1.35),
        )..scale = Vector2(1, 0);
        plume.animationTicker!.currentIndex = (g.x ~/ 37) % 20;
        g.plume = plume;
        add(plume);
        _embers.emit(
          x: g.x,
          y: floorY - 10,
          spreadX: 30,
          speed: 220,
          life: 0.8,
          count: 16,
        );
        onErupt(g.x);
      }
      final plume = g.plume;
      if (plume == null) {
        continue;
      }
      if (since <= furyEruptionActive) {
        plume.scale.y = (since / 0.07).clamp(0.0, 1.0);
      } else {
        final k = 1 - ((since - furyEruptionActive) / 0.3).clamp(0.0, 1.0);
        plume
          ..scale = Vector2(0.6 + 0.4 * k, 0.8 + 0.2 * k)
          ..opacity = k * k;
        if (k <= 0) {
          plume.removeFromParent();
          g.plume = null;
        }
      }
    }

    if (_t >= _end) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    for (final g in _geysers) {
      final since = _t - g.at;
      if (since < 0) {
        final k = (_t / g.at).clamp(0.0, 1.0);
        final pulse = 0.5 + 0.5 * math.sin(_t * (10 + 20 * k));
        drawFuryGlow(
          canvas,
          Offset(g.x, floorY),
          furyEruptionHalfWidth * 1.6,
          furyDanger,
          (0.2 + 0.45 * k) * (0.6 + 0.4 * pulse),
          squash: 0.25,
        );
        _crack.color = furyEmberViolet.withValues(alpha: 0.3 + 0.6 * k);
        canvas.drawRect(
          Rect.fromLTWH(
            g.x - furyEruptionHalfWidth * k,
            floorY - 1,
            furyEruptionHalfWidth * 2 * k,
            2,
          ),
          _crack,
        );
      } else if (since <= furyEruptionActive + 0.3) {
        final k = 1 - (since / (furyEruptionActive + 0.3)).clamp(0.0, 1.0);
        drawFuryGlow(
          canvas,
          Offset(g.x, floorY - 50),
          furyEruptionHalfWidth * 3,
          furyFireLight,
          0.5 * k,
          squash: 0.8,
        );
      }
    }
    _embers.render(canvas);
  }
}
