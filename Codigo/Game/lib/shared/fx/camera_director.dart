import 'dart:math' as math;

import 'package:flame/components.dart';

import 'fx_config.dart';

/// Drives the camera (Módulo 12, item 5): eased horizontal follow, clamped
/// to the arena's own bounds, plus the transient screen shake item 4 asks
/// for.
///
/// Deliberately hand-rolled instead of `camera.follow(...)`: Flame's
/// `FollowBehavior` moves at a constant `maxSpeed` towards the target,
/// which reads as a mechanical drag rather than easing. This closes a fixed
/// *fraction* of the remaining distance per unit time —
/// `1 - e^(-k*dt)` — which is the frame-rate-independent form of
/// exponential smoothing, so the pan feels the same at 60 and at 144 fps.
///
/// It writes only `camera.viewfinder.position`. It never touches the
/// player, the wagons, the boss, any collider, or `deathZone.y`; the
/// player's own on-screen visibility is a consequence of the clamp bounds
/// (see [_clampedTarget]), not of any gameplay rule.
class CameraDirector extends Component {
  final CameraComponent camera;
  final PositionComponent target;

  /// Arena bounds the camera's *visible rect* is kept inside — the canvas
  /// from `slots_config.json`, which is also the horizontal extent the
  /// track (x 180..1440) and the boss (x 1530) live in. The parallax
  /// backdrop tiles infinitely, so the clamp is about keeping the framing
  /// honest, not about hiding an edge.
  final double worldWidth;
  final double worldHeight;

  final bool followVertical;
  final double verticalLookahead;

  /// Optional, for a bottom-pinned camera (`followVertical == false`): the
  /// camera rises just enough to keep the target at least this many px
  /// below the top of the view. Null = never rise (the old behaviour).
  final double? keepTargetBelowTop;

  final math.Random _random = math.Random();

  /// Eased, un-shaken camera position. Kept separate from
  /// `viewfinder.position` so a shake never feeds back into the easing.
  late Vector2 _eased;
  bool _initialised = false;

  double _shakeRemaining = 0;
  double _shakeDuration = 0;
  double _shakeAmplitude = 0;

  Vector2? _focusPoint;
  double _focusWeight = 0;
  double _focusWeightTarget = 0;
  double _zoomFactor = 1;
  double _zoomFactorTarget = 1;
  double _kickRemaining = 0;
  double _kickDuration = 0;
  double _kickAmount = 0;
  bool _zoomEngaged = false;

  // Punch: a directional kick that springs back (see [punch]).
  final Vector2 _punchDirection = Vector2.zero();
  double _punchAmount = 0;
  double _punchElapsed = 0;
  double _punchDuration = 0;

  // Roll: a damped tilt of the view (see [roll]).
  double _rollAmount = 0;
  double _rollElapsed = 0;
  double _rollDuration = 0;

  CameraDirector({
    required this.camera,
    required this.target,
    required this.worldWidth,
    required this.worldHeight,
    this.followVertical = false,
    this.verticalLookahead = 0,
    this.keepTargetBelowTop,
  });

  /// Fires a decaying positional shake. Repeated triggers take the stronger
  /// of the two rather than stacking, so several wagons falling at once
  /// can't shove the camera off the arena.
  void shake({
    double amplitude = cameraShakeAmplitude,
    double duration = cameraShakeDuration,
  }) {
    if (amplitude <= _shakeAmplitude && _shakeRemaining > 0) {
      _shakeRemaining = math.max(_shakeRemaining, duration);
      return;
    }
    _shakeAmplitude = amplitude;
    _shakeDuration = duration;
    _shakeRemaining = duration;
  }

  /// Leans the camera towards [focus] by [weight] (0..1) and zooms by
  /// [zoom], both eased. [snap] skips the easing and cuts straight there —
  /// for a shot that must open already framed (the fight's opening).
  void frame({
    required Vector2 focus,
    double weight = 1,
    double zoom = 1,
    bool snap = false,
  }) {
    _focusPoint = focus.clone();
    _focusWeightTarget = weight.clamp(0.0, 1.0);
    _zoomFactorTarget = zoom;
    if (snap) {
      _focusWeight = _focusWeightTarget;
      _zoomFactor = _zoomFactorTarget;
      _snapNext = true;
    }
  }

  bool _snapNext = false;

  /// A directional kick: the view is shoved [amount] world px along
  /// [direction] and springs back over [duration], overshooting once.
  /// Unlike [shake] it has a direction, so a hit or a shove reads as
  /// pushing the frame *somewhere*.
  void punch(Vector2 direction, {double amount = 10, double duration = 0.3}) {
    if (direction.length2 == 0) {
      return;
    }
    _punchDirection.setFrom(direction.normalized());
    _punchAmount = amount;
    _punchElapsed = 0;
    _punchDuration = duration;
  }

  /// Tilts the view by [angle] radians and lets it swing back to level
  /// over [duration] — for the heaviest impacts only.
  void roll(double angle, {double duration = 0.4}) {
    _rollAmount = angle;
    _rollElapsed = 0;
    _rollDuration = duration;
  }

  /// Damped spring from 1 to 0 over `k` in 0..1: out fast, one overshoot,
  /// settles exactly on 0.
  static double _spring(double k) =>
      math.cos(k * math.pi * 1.5) * math.pow(1 - k, 2).toDouble();

  void releaseFrame() {
    _focusWeightTarget = 0;
    _zoomFactorTarget = 1;
  }

  void kickZoom({required double amount, required double duration}) {
    _kickAmount = amount;
    _kickDuration = duration;
    _kickRemaining = duration;
  }

  Vector2? get baseVisibleWorldSize {
    final base = _baseZoom();
    if (base == null) {
      return null;
    }
    return camera.viewport.size / base;
  }

  @override
  void update(double dt) {
    super.update(dt);

    _updateCinematic(dt);

    final desired = _clampedTarget();

    if (!_initialised || _snapNext) {
      _eased = desired.clone();
      _initialised = true;
      _snapNext = false;
    } else {
      // Frame-rate independent exponential easing.
      final t = 1 - math.exp(-cameraFollowStiffness * dt);
      _eased += (desired - _eased) * t;
      // The target is clamped against the *current* visible rect, but the
      // eased position lags behind it: when a cinematic zoom eases back out,
      // the view grows faster than the easing re-centres it and its edge
      // would show past the arena for a few frames. Clamp the eased position
      // too (the shake below still jitters past it, deliberately).
      final visible = camera.visibleWorldRect;
      _eased = Vector2(
        _clampAxis(_eased.x, visible.width / 2, worldWidth),
        _clampAxis(_eased.y, visible.height / 2, worldHeight),
      );
    }

    var offsetX = 0.0;
    var offsetY = 0.0;
    if (_shakeRemaining > 0) {
      _shakeRemaining = math.max(0, _shakeRemaining - dt);
      // Linear decay to zero, so the shake always settles exactly back on
      // the eased position.
      final decay = _shakeDuration <= 0 ? 0.0 : _shakeRemaining / _shakeDuration;
      final magnitude = _shakeAmplitude * decay;
      offsetX = (_random.nextDouble() * 2 - 1) * magnitude;
      offsetY = (_random.nextDouble() * 2 - 1) * magnitude;
      if (_shakeRemaining == 0) {
        _shakeAmplitude = 0;
      }
    }

    if (_punchDuration > 0) {
      _punchElapsed += dt;
      final k = _punchElapsed / _punchDuration;
      if (k >= 1) {
        _punchDuration = 0;
      } else {
        final push = _punchAmount * _spring(k);
        offsetX += _punchDirection.x * push;
        offsetY += _punchDirection.y * push;
      }
    }

    if (_rollDuration > 0) {
      _rollElapsed += dt;
      final k = _rollElapsed / _rollDuration;
      if (k >= 1) {
        _rollDuration = 0;
        camera.viewfinder.angle = 0;
      } else {
        camera.viewfinder.angle = _rollAmount * _spring(k);
      }
    }

    camera.viewfinder.position = Vector2(
      _eased.x + offsetX,
      _eased.y + offsetY,
    );
  }

  void _updateCinematic(double dt) {
    final t = 1 - math.exp(-cameraCinematicStiffness * dt);
    _focusWeight += (_focusWeightTarget - _focusWeight) * t;
    if ((_focusWeight - _focusWeightTarget).abs() < 0.001) {
      _focusWeight = _focusWeightTarget;
    }
    _zoomFactor += (_zoomFactorTarget - _zoomFactor) * t;
    if ((_zoomFactor - _zoomFactorTarget).abs() < 0.0005) {
      _zoomFactor = _zoomFactorTarget;
    }

    var kick = 0.0;
    if (_kickRemaining > 0) {
      _kickRemaining = math.max(0, _kickRemaining - dt);
      final decay = _kickDuration <= 0 ? 0.0 : _kickRemaining / _kickDuration;
      kick = _kickAmount * decay * decay;
    }

    final multiplier = _zoomFactor * (1 + kick);
    if (multiplier == 1 && !_zoomEngaged) {
      return;
    }
    final base = _baseZoom();
    if (base == null) {
      return;
    }
    camera.viewfinder.zoom = base * multiplier;
    _zoomEngaged = multiplier != 1;
  }

  double? _baseZoom() {
    final visible = camera.viewfinder.visibleGameSize;
    final viewport = camera.viewport.size;
    if (visible == null || viewport.x <= 0 || viewport.y <= 0) {
      return null;
    }
    return math.min(viewport.x / visible.x, viewport.y / visible.y);
  }

  /// Where the camera would sit with no easing and no shake.
  ///
  /// Horizontal: centred on the player. Vertical: pinned as low as the
  /// bounds allow, which frames the track (slot y 660..780), the death line
  /// (y 900) and the jump apex (≈145px above a slot) without the camera
  /// bobbing every time the player jumps.
  Vector2 _clampedTarget() {
    final visible = camera.visibleWorldRect;
    final halfWidth = visible.width / 2;
    final halfHeight = visible.height / 2;

    var horizontalTarget = target.position.x;
    var verticalTarget = followVertical
        ? target.position.y - verticalLookahead
        : worldHeight - halfHeight;
    final keep = keepTargetBelowTop;
    if (!followVertical && keep != null) {
      final wantedTop = target.position.y - keep;
      if (wantedTop < verticalTarget - halfHeight) {
        verticalTarget = wantedTop + halfHeight;
      }
    }

    final focus = _focusPoint;
    if (focus != null && _focusWeight > 0) {
      horizontalTarget += (focus.x - horizontalTarget) * _focusWeight;
      verticalTarget += (focus.y - verticalTarget) * _focusWeight;
    }

    return Vector2(
      _clampAxis(horizontalTarget, halfWidth, worldWidth),
      _clampAxis(verticalTarget, halfHeight, worldHeight),
    );
  }

  /// Keeps a `[centre - half, centre + half]` window inside `[0, extent]`.
  /// If the window is wider than the arena, the arena is centred instead —
  /// clamping would otherwise be unsatisfiable.
  static double _clampAxis(double centre, double half, double extent) {
    if (half * 2 >= extent) {
      return extent / 2;
    }
    return centre.clamp(half, extent - half);
  }
}
