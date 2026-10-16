// Nó em chamas avisa

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../config/tree_layout_config.dart';
import 'fury_config.dart';
import 'fury_fx.dart';

enum BurnStage { idle, warning, burning, cooling }

class BurningNode extends PositionComponent {
  BurningNode({required this.node, required this.fire, required this.onIgnite})
    : super(position: Vector2(node.x, node.y), priority: furyPriorityFire);

  final TreeNodeLayout node;
  final SpriteAnimation fire;
  final void Function(BurningNode node) onIgnite;

  final EmberField _embers = EmberField();
  final List<SpriteAnimationComponent> _plumes = [];
  final Paint _strip = Paint()..blendMode = BlendMode.plus;

  BurnStage _stage = BurnStage.idle;
  double _t = 0;
  double _emitClock = 0;

  BurnStage get stage => _stage;
  bool get isIdle => _stage == BurnStage.idle;
  bool get isBurning => _stage == BurnStage.burning;

  Rect get dangerZone => Rect.fromLTWH(
    node.x - node.halfWidth,
    node.y - furyBurnHeight,
    node.halfWidth * 2,
    furyBurnHeight + 6,
  );

  void ignite() {
    if (!isIdle) {
      return;
    }
    _stage = BurnStage.warning;
    _t = 0;
  }

  void extinguish() {
    if (_stage == BurnStage.warning) {
      _stage = BurnStage.idle;
    } else if (_stage == BurnStage.burning) {
      _stage = BurnStage.cooling;
      _t = 0;
    }
  }

  void reset() {
    _stage = BurnStage.idle;
    _removePlumes();
    _embers.clear();
  }

  void _removePlumes() {
    for (final p in _plumes) {
      p.removeFromParent();
    }
    _plumes.clear();
  }

  void _light() {
    _stage = BurnStage.burning;
    _t = 0;
    for (var i = 0; i < 2; i++) {
      final side = i == 0 ? -1.0 : 1.0;
      final plume = SpriteAnimationComponent(
        animation: fire,
        anchor: Anchor.bottomCenter,
        position: Vector2(side * node.halfWidth * 0.42, 6),
        size: Vector2(furyFirePlumeWidth, furyFirePlumeHeight),
      )..scale = Vector2(side, 0);
      plume.animationTicker!.currentIndex = i * 13;
      _plumes.add(plume);
      add(plume);
    }
    _embers.emit(
      x: 0,
      y: -4,
      spreadX: node.halfWidth,
      speed: 140,
      life: 0.8,
      count: 30,
    );
    onIgnite(this);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _embers.update(dt);
    if (_stage == BurnStage.idle) {
      return;
    }
    _t += dt;
    _emitClock += dt;

    switch (_stage) {
      case BurnStage.warning:
        final k = (_t / furyBurnWarning).clamp(0.0, 1.0);
        if (_emitClock > 0.05 - 0.03 * k) {
          _emitClock = 0;
          _embers.emit(
            x: 0,
            y: -2,
            spreadX: node.halfWidth * 0.9,
            speed: 40 + 90 * k,
            life: 0.8,
            count: 2,
          );
        }
        if (_t >= furyBurnWarning) {
          _light();
        }
      case BurnStage.burning:
        final rise = (_t / 0.18).clamp(0.0, 1.0);
        final flicker = 1 + math.sin(_t * 23) * 0.04;
        for (final p in _plumes) {
          p.scale.y = rise * flicker;
        }
        if (_emitClock > 0.04) {
          _emitClock = 0;
          _embers.emit(
            x: 0,
            y: -furyFirePlumeHeight * 0.5,
            spreadX: node.halfWidth,
            spreadY: furyFirePlumeHeight * 0.3,
            speed: 90,
            life: 1.0,
            count: 2,
          );
        }
        if (_t >= furyBurnDuration) {
          _stage = BurnStage.cooling;
          _t = 0;
        }
      case BurnStage.cooling:
        final k = 1 - (_t / furyBurnCooling).clamp(0.0, 1.0);
        for (final p in _plumes) {
          p
            ..opacity = k * k
            ..scale = Vector2(p.scale.x.sign * (0.6 + 0.4 * k), 0.8 + 0.2 * k);
        }
        if (_t >= furyBurnCooling) {
          _stage = BurnStage.idle;
          _removePlumes();
        }
      case BurnStage.idle:
        break;
    }
  }

  @override
  void render(Canvas canvas) {
    final w = node.halfWidth;
    switch (_stage) {
      case BurnStage.warning:
        final k = (_t / furyBurnWarning).clamp(0.0, 1.0);
        final pulse = 0.5 + 0.5 * math.sin(_t * (8 + 18 * k));
        drawFuryGlow(
          canvas,
          Offset.zero,
          w * 1.9,
          furyDanger,
          (0.3 + 0.5 * k) * (0.6 + 0.4 * pulse),
          squash: 0.45,
        );
        _strip.color = furyEmberViolet.withValues(
          alpha: (0.45 + 0.55 * k) * (0.5 + 0.5 * pulse),
        );
        canvas.drawRect(Rect.fromLTWH(-w, -3, w * 2, 4), _strip);
      case BurnStage.burning:
        drawFuryGlow(
          canvas,
          const Offset(0, -40),
          w * 2.6,
          furyFireLight,
          0.42 + math.sin(_t * 17) * 0.05,
          squash: 0.8,
        );
      case BurnStage.cooling:
        final k = 1 - (_t / furyBurnCooling).clamp(0.0, 1.0);
        drawFuryGlow(
          canvas,
          const Offset(0, -40),
          w * 2.6,
          furyFireLight,
          0.42 * k,
          squash: 0.8,
        );
      case BurnStage.idle:
        break;
    }
    _embers.render(canvas);
  }
}
