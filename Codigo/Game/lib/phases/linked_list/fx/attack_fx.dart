/// Animated pieces of the boss's attacks and of the hits on him: the
/// reticle that locks onto a wagon, the chain he lashes at it, sparks,
/// shockwaves, and the wagon plunging into the lava.
///
/// Presentation only, like the rest of `fx/`: the [AttackDirector] decides
/// when each one plays, and none of them touches a slot, a collider or the
/// player.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/fx/game_curves.dart';
import '../wagon/chain_segment.dart';
import '../wagon/vagao.dart';
import 'ambient_light.dart';
import 'linked_list_effects.dart';
import 'texture_smoothing.dart';

// ---------------------------------------------------------------------------
// Sparks
// ---------------------------------------------------------------------------

/// A spray of short, hot streaks thrown from [origin] around [angle]
/// (radians, 0 = right, y down), falling under gravity and cooling as they
/// go. Additive, so it reads as light.
class SparkSpray extends Component {
  SparkSpray({
    required Vector2 origin,
    required double angle,
    this.spread = math.pi / 3,
    int count = 14,
    double minSpeed = 220,
    double maxSpeed = 520,
    this.gravity = 900,
    this.lifetime = 0.45,
    this.color = const Color(0xFFFFB45A),
    this.coreColor = const Color(0xFFFFF0C8),
    this.width = 2.2,
    int? seed,
    super.priority = fxPriorityPhaseEffects,
  }) {
    final rng = math.Random(seed);
    for (var i = 0; i < count; i++) {
      final a = angle + (rng.nextDouble() - 0.5) * spread;
      final v = minSpeed + rng.nextDouble() * (maxSpeed - minSpeed);
      _sparks.add(
        _Spark(
          origin.clone(),
          Vector2(math.cos(a), math.sin(a)) * v,
          0.6 + rng.nextDouble() * 0.4,
        ),
      );
    }
  }

  final double spread;
  final double gravity;
  final double lifetime;
  final Color color;
  final Color coreColor;
  final double width;

  final List<_Spark> _sparks = [];
  double _age = 0;
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= lifetime) {
      removeFromParent();
      return;
    }
    for (final s in _sparks) {
      s.velocity.y += gravity * dt;
      s.velocity.scale(math.pow(0.06, dt).toDouble());
      s.position.addScaled(s.velocity, dt);
    }
  }

  @override
  void render(Canvas canvas) {
    for (final s in _sparks) {
      final life = 1 - _age / (lifetime * s.life);
      if (life <= 0) {
        continue;
      }
      // Streak length follows speed: fast sparks smear, slow ones are dots.
      final tail = s.position - s.velocity * 0.03;
      _paint
        ..strokeWidth = width * (0.5 + 0.5 * life) * 2.2
        ..color = color.withValues(alpha: 0.45 * life);
      canvas.drawLine(tail.toOffset(), s.position.toOffset(), _paint);
      _paint
        ..strokeWidth = width * (0.5 + 0.5 * life)
        ..color = coreColor.withValues(alpha: life);
      canvas.drawLine(tail.toOffset(), s.position.toOffset(), _paint);
    }
  }
}

class _Spark {
  _Spark(this.position, this.velocity, this.life);
  final Vector2 position;
  final Vector2 velocity;

  /// Share of the spray's lifetime this spark lives.
  final double life;
}

// ---------------------------------------------------------------------------
// Shockwave
// ---------------------------------------------------------------------------

/// An expanding ring, flattened into an ellipse ([squash] < 1) so it reads
/// as travelling along the ground/rail rather than as a bubble.
class Shockwave extends Component {
  Shockwave({
    required this.centre,
    this.radius = 120,
    this.squash = 0.35,
    this.duration = 0.4,
    this.thickness = 6,
    this.color = const Color(0xFFFFD08A),
    super.priority = fxPriorityPhaseEffects,
  });

  final Vector2 centre;
  final double radius;
  final double squash;
  final double duration;
  final double thickness;
  final Color color;
  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final r = radius * GameCurves.softOutAt(k);
    final fade = 1 - k;
    canvas
      ..save()
      ..translate(centre.x, centre.y)
      ..scale(1, squash);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness * fade / squash.clamp(0.3, 1.0)
        ..blendMode = BlendMode.plus
        ..color = color.withValues(alpha: 0.8 * fade),
    );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Target reticle
// ---------------------------------------------------------------------------

/// Four corner brackets that close in on [target] over [duration] while
/// turning square, pulsing faster as the moment approaches, and snap shut
/// with a flash at the end — the boss locking onto a node.
class TargetReticle extends PositionComponent {
  TargetReticle({
    required Vector2 target,
    required this.duration,
    required this.color,
    this.startSize = 230,
    this.endSize = 108,
    super.priority = fxPriorityPhaseEffects,
  }) : super(position: target);

  final double duration;
  final Color color;
  final double startSize;
  final double endSize;

  /// How long the closing flash lasts after [duration].
  static const double lockFlash = 0.18;

  double _age = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration + lockFlash) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    final close = GameCurves.softOutAt(k);
    final half = (startSize + (endSize - startSize) * close) / 2;
    final locked = _age >= duration;
    // Pulse rate climbs from 3 to 14 Hz as the lock approaches.
    final pulse = locked
        ? 1.0
        : 0.6 + 0.4 * math.sin(_age * (6 + 22 * k * k) * math.pi);
    final flash =
        locked ? 1 - ((_age - duration) / lockFlash).clamp(0.0, 1.0) : 0.0;

    canvas
      ..save()
      ..rotate((1 - close) * math.pi / 4);
    final arm = half * 0.42;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = locked ? 5 : 3.5
      ..strokeCap = StrokeCap.square
      ..color = color.withValues(alpha: locked ? flash : 0.9 * pulse);
    for (final (sx, sy) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
      final corner = Offset(sx * half, sy * half);
      canvas
        ..drawLine(corner, corner + Offset(-sx * arm, 0), paint)
        ..drawLine(corner, corner + Offset(0, -sy * arm), paint);
    }
    // Centre pip, and a burst of light on lock.
    canvas.drawCircle(
      Offset.zero,
      3,
      Paint()..color = color.withValues(alpha: 0.8 * pulse * (1 - flash)),
    );
    if (locked) {
      canvas.drawCircle(
        Offset.zero,
        half * (1 + 0.6 * (1 - flash)),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = color.withValues(alpha: 0.35 * flash),
      );
    }
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Chain lash
// ---------------------------------------------------------------------------

/// Height of the lash's arc as a share of its length: what it keeps once
/// hooked, and what it adds while in flight.
const double lashArcRatio = 0.07;
const double lashArcFlight = 0.06;

/// The boss's chain, thrown from [from] (his hand) at a wagon: it whips
/// out along a decaying wave, bites at the wagon's roof, holds — tugging
/// while the wagon trembles — and recoils once the wagon falls (or after
/// [maxHold]).
///
/// Drawn from the same link sprites as the track's chains, so the weapon
/// is visibly the structure itself.
class ChainLash extends Component {
  ChainLash({
    required this.from,
    required this.vagao,
    this.hookHeight = 70,
    this.extendTime = 0.18,
    this.recoilTime = 0.22,
    this.maxHold = 2.4,
    this.onHook,
    super.priority = fxPriorityPhaseEffects - 1,
  });

  final Vector2 from;
  final Vagao vagao;

  /// Height of the hook point above the wagon's ground point.
  final double hookHeight;
  final double extendTime;
  final double recoilTime;
  final double maxHold;

  /// Called once, on the frame the chain reaches the wagon.
  final void Function(Vector2 at)? onHook;

  Sprite? _link;
  double _age = 0;
  bool _hooked = false;
  double? _recoilStart;
  final Paint _paint = Paint()..filterQuality = linkedListTextureQuality;

  Vector2 get _to => Vector2(
        vagao.position.x + vagao.landingOffset.x,
        vagao.position.y - hookHeight,
      );

  @override
  Future<void> onLoad() async {
    final sheet = await ChainLinkSheet.load();
    _link = sheet.getSprite(
      ChainLinkKind.intact.row,
      ChainLinkKind.intact.column,
    );
    _paint.colorFilter = ambientCoolTintFilter();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (!_hooked && _age >= extendTime) {
      _hooked = true;
      onHook?.call(_to);
    }
    final released = vagao.isRemoved ||
        vagao.state == VagaoState.falling ||
        vagao.state == VagaoState.removed ||
        _age >= extendTime + maxHold;
    if (_hooked && released && _recoilStart == null) {
      _recoilStart = _age;
    }
    final start = _recoilStart;
    if (start != null && _age - start >= recoilTime) {
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final link = _link;
    if (link == null) {
      return;
    }
    // How far along the line the chain reaches, 0..1.
    final start = _recoilStart;
    final reach = start != null
        ? 1 - GameCurves.softOutAt(((_age - start) / recoilTime).clamp(0.0, 1.0))
        : GameCurves.softOutAt((_age / extendTime).clamp(0.0, 1.0));
    if (reach <= 0) {
      return;
    }
    final to = _to;
    final line = to - from;
    final length = line.length;
    if (length < 1) {
      return;
    }
    final dir = line / length;
    final normal = Vector2(-dir.y, dir.x);
    // The whip: a wave travelling along the chain that dies out as it
    // straightens; while hooked, a small tug keeps it alive.
    final settle = (_age / (extendTime * 2.5)).clamp(0.0, 1.0);
    final waveAmp = 26 * (1 - settle) + (_hooked && start == null ? 3 : 0);
    // Thrown, not slid: the chain flies in an arc over the carts between
    // him and the target, flattening a little once it bites.
    final arc = length * (lashArcRatio + lashArcFlight * (1 - settle));
    final pitch = chainLinkWorldPitch;
    final count = math.max(1, (length * reach / pitch).floor());
    final size = link.srcSize * chainLinkRenderScale;
    Vector2 pointAt(double t) {
      final wave =
          math.sin(t * math.pi * 3 - _age * 22) * math.sin(t * math.pi);
      return from +
          dir * (t * length) +
          normal * (wave * waveAmp) -
          Vector2(0, arc * math.sin(t * math.pi));
    }

    for (var i = 0; i < count; i++) {
      final t = (i + 0.5) * pitch / length;
      final p = pointAt(t);
      final ahead = pointAt(t + 0.5 / math.max(count, 1)) - p;
      canvas
        ..save()
        ..translate(p.x, p.y)
        ..rotate(math.atan2(ahead.y, ahead.x));
      link.render(
        canvas,
        position: -size / 2,
        size: size,
        overridePaint: _paint,
      );
      canvas.restore();
    }
  }
}

// ---------------------------------------------------------------------------
// Wagon plunge
// ---------------------------------------------------------------------------

/// Drops a falling wagon's art into the lava: from the moment its link
/// lets go it accelerates down, tips over, sinks below [surfaceY] fading
/// out, and calls [onSplash] once as it touches the surface.
///
/// The wagon's own falling frames keep playing on top of the motion; only
/// the drawn sprite moves (see [Vagao.setPlunge]).
class WagonPlunge extends Component {
  WagonPlunge({
    required this.vagao,
    required this.surfaceY,
    this.delay = 0.3,
    this.initialSpeed = 150,
    this.gravity = 2800,
    this.spin = 1.4,
    this.onSplash,
  });

  final Vagao vagao;
  final double surfaceY;

  /// Seconds before the drop starts (the "link letting go" frames).
  final double delay;
  final double initialSpeed;
  final double gravity;

  /// Radians per second the cart tips over while falling; the sign follows
  /// the side it last swung to.
  final double spin;
  final void Function(Vector2 at)? onSplash;

  double _age = 0;
  bool _splashed = false;

  @override
  void update(double dt) {
    super.update(dt);
    if (vagao.isRemoved) {
      removeFromParent();
      return;
    }
    _age += dt;
    final t = _age - delay;
    if (t <= 0) {
      return;
    }
    final drop = initialSpeed * t + 0.5 * gravity * t * t;
    // The art's visual bottom is the wagon's ground point plus the drop.
    final bottom = vagao.position.y + drop;
    final sunk = bottom - surfaceY;
    final opacity = sunk <= 0 ? 1.0 : (1 - sunk / 70).clamp(0.0, 1.0);
    vagao.setPlunge(drop, angle: spin * t, opacity: opacity);
    if (!_splashed && sunk >= 0) {
      _splashed = true;
      onSplash?.call(Vector2(vagao.position.x, surfaceY));
    }
  }
}
