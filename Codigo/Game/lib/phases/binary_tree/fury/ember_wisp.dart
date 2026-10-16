// Ponteiro selvagem

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../../../shared/player/player.dart';
import '../boss/root_strike_config.dart';
import 'fury_config.dart';
import 'fury_fx.dart';

enum WispStage { entering, hovering, aiming, diving, dazed, dying }

class EmberWisp extends PositionComponent with CollisionCallbacks {
  EmberWisp({
    required Vector2 position,
    required this.animation,
    required this.player,
    required this.bounds,
    required this.floorY,
    required this.canAttack,
    this.onAim,
    this.onDive,
  }) : super(position: position, priority: furyPriorityWisp);

  final SpriteAnimation animation;
  final Player player;
  final Rect bounds;
  final double floorY;
  final bool Function() canAttack;
  final void Function()? onAim;
  final void Function()? onDive;

  final math.Random _random = math.Random();
  final Vector2 velocity = Vector2.zero();
  final Vector2 _target = Vector2.zero();
  final EmberField _trail = EmberField();
  final Paint _aimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  late final SpriteAnimationComponent _visual;
  late final CircleHitbox _hitbox;

  WispStage _stage = WispStage.entering;
  double _t = 0;
  double _hoverFor = furyWispHoverMin;
  double _side = 1;
  double _diveLeft = 0;
  double _bob = 0;
  double _trailClock = 0;

  WispStage get stage => _stage;
  bool get isDangerous => _stage != WispStage.dying;

  Vector2 get _bodyCenter =>
      player.position - Vector2(0, rootStrikePlayerBodyHeight / 2);

  @override
  Future<void> onLoad() async {
    _side = position.x < player.position.x ? -1 : 1;
    _bob = _random.nextDouble() * math.pi * 2;
    _visual = SpriteAnimationComponent(
      animation: animation,
      anchor: const Anchor(0.737, 0.55),
      size: Vector2(furyWispWidth, furyWispHeight),
    );
    _visual.animationTicker!.currentIndex = _random.nextInt(16);
    await add(_visual);
    _hitbox = CircleHitbox(
      radius: furyWispHitRadius,
      anchor: Anchor.center,
      collisionType: CollisionType.passive,
    );
    await add(_hitbox);
  }

  void kill() {
    if (_stage == WispStage.dying) {
      return;
    }
    _stage = WispStage.dying;
    _t = 0;
    velocity.setZero();
    _hitbox.collisionType = CollisionType.inactive;
    _trail.emit(
      x: position.x,
      y: position.y,
      spreadX: 8,
      spreadY: 8,
      speed: 160,
      life: 0.7,
      count: 26,
    );
  }

  void recoil() {
    if (_stage == WispStage.dying) {
      return;
    }
    _stage = WispStage.dazed;
    _t = 0;
    velocity.scale(-0.35);
  }

  Vector2 get _anchorPoint {
    final p = player.position;
    return Vector2(
      (p.x + _side * 130).clamp(bounds.left, bounds.right),
      (p.y - 160 + math.sin(_bob) * 14).clamp(bounds.top, bounds.bottom),
    );
  }

  void _steer(double dt, double maxSpeed) {
    final toAnchor = _anchorPoint - position;
    final distance = toAnchor.length;
    final desired = distance < 1
        ? Vector2.zero()
        : (toAnchor / distance) * math.min(maxSpeed, distance * 3);
    final k = 1 - math.exp(-6 * dt);
    velocity.add((desired - velocity) * k);
  }

  void _startHover() {
    _stage = WispStage.hovering;
    _t = 0;
    _hoverFor =
        furyWispHoverMin +
        _random.nextDouble() * (furyWispHoverMax - furyWispHoverMin);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    _bob += dt * 3;
    _trail.update(dt);
    if (_stage == WispStage.dying) {
      final k = (_t / 0.25).clamp(0.0, 1.0);
      _visual
        ..opacity = 1 - k
        ..scale = Vector2.all(1 + k * 1.2);
      if (_t >= 0.6 && _trail.isEmpty) {
        removeFromParent();
      }
      return;
    }

    switch (_stage) {
      case WispStage.entering:
        _steer(dt, furyWispSpeed * 1.4);
        if ((_anchorPoint - position).length < 40) {
          _startHover();
        }
      case WispStage.hovering:
        _steer(dt, furyWispSpeed);
        if (_t >= _hoverFor && canAttack()) {
          _stage = WispStage.aiming;
          _t = 0;
          _target.setFrom(_bodyCenter);
          onAim?.call();
        }
      case WispStage.aiming:
        velocity.scale(math.exp(-8 * dt));
        if (_t < furyWispAimDuration * 0.6) {
          _target.setFrom(_bodyCenter);
        }
        if (_t >= furyWispAimDuration) {
          final toTarget = _target - position;
          _diveLeft = toTarget.length + 70;
          velocity.setFrom(toTarget.normalized() * furyWispDiveSpeed);
          _stage = WispStage.diving;
          _t = 0;
          onDive?.call();
        }
      case WispStage.diving:
        _diveLeft -= velocity.length * dt;
        _trailClock += dt;
        if (_trailClock > 0.02) {
          _trailClock = 0;
          _trail.emit(
            x: position.x,
            y: position.y,
            spreadX: 4,
            spreadY: 4,
            speed: 30,
            life: 0.45,
            count: 2,
          );
        }
        if (_diveLeft <= 0 || position.y >= floorY - 16) {
          position.y = math.min(position.y, floorY - 16);
          _stage = WispStage.dazed;
          _t = 0;
          velocity.scale(0.15);
        }
      case WispStage.dazed:
        velocity.scale(math.exp(-5 * dt));
        if (_t >= furyWispDazedDuration) {
          _side = _random.nextBool() ? -1 : 1;
          _startHover();
        }
      case WispStage.dying:
        break;
    }

    position.add(velocity * dt);
    position.x = position.x.clamp(bounds.left - 60, bounds.right + 60);

    final speed = velocity.length;
    final facing = speed > 40
        ? math.atan2(velocity.y, velocity.x)
        : math.atan2(_bodyCenter.y - position.y, _bodyCenter.x - position.x);
    var delta = facing - _visual.angle;
    delta = math.atan2(math.sin(delta), math.cos(delta));
    _visual.angle += delta * (1 - math.exp(-10 * dt));

    final aiming = _stage == WispStage.aiming;
    final dazed = _stage == WispStage.dazed;
    _visual
      ..opacity = dazed ? 0.5 + 0.2 * math.sin(_t * 30) : 1
      ..scale = Vector2.all(aiming ? 1 + 0.18 * math.sin(_t * 36).abs() : 1);
  }

  @override
  void render(Canvas canvas) {
    canvas
      ..save()
      ..translate(-position.x, -position.y);
    _trail.render(canvas);
    canvas.restore();

    if (_stage == WispStage.dying) {
      drawFuryGlow(
        canvas,
        Offset.zero,
        70 * (1 - _t / 0.6),
        furyEmberViolet,
        0.7,
      );
      return;
    }
    final aiming = _stage == WispStage.aiming;
    drawFuryGlow(
      canvas,
      Offset.zero,
      aiming ? 52 : 34,
      aiming ? furyDanger : furyEmberViolet,
      aiming ? 0.55 : 0.32,
    );
    if (aiming) {
      final k = (_t / furyWispAimDuration).clamp(0.0, 1.0);
      final end = (_target - position).toOffset();
      _aimPaint.color = furyDanger.withValues(alpha: 0.25 + 0.6 * k);
      canvas
        ..drawLine(Offset.zero, end, _aimPaint)
        ..drawCircle(end, 10 - 5 * k, _aimPaint);
    }
  }
}
