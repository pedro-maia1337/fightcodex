// Projéteis dos golpes: o estilhaço de tinta (voa de uma ilha à outra num
// arco, ou reto, girando) e a bomba de tempestade (cai num arco alto até o
// chão de uma ilha). A espada estoura os dois.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';

/// Raio em que um projétil acerta o corpo do player.
const double inkShardHitRadius = 18;
const double inkShardScale = 1.3;
const double stormBombScale = 1.5;

class InkShard extends PositionComponent {
  /// Voa de [from] até [to] em [duration] segundos, subindo [arc] px no
  /// meio do caminho, e chama [onArrive] ao chegar.
  InkShard.flight({
    required this.clips,
    required Vector2 from,
    required Vector2 to,
    required this.duration,
    this.arc = 0,
    this.onArrive,
    this.onPopped,
    this.bomb = false,
  }) : _from = from.clone(),
       _to = to.clone(),
       velocity = Vector2.zero(),
       super(
         position: from.clone(),
         size: Vector2.all(
           bomb
               ? GrafosClip.bomb.width * stormBombScale
               : GrafosClip.shard.width * inkShardScale,
         ),
         anchor: Anchor.center,
         priority: grafosPriorityProjectiles,
       );

  /// Voa reto com [velocity] por [duration] segundos (respingos do pouso).
  InkShard.straight({
    required this.clips,
    required Vector2 from,
    required this.velocity,
    required this.duration,
  }) : _from = from.clone(),
       _to = null,
       arc = 0,
       onArrive = null,
       onPopped = null,
       bomb = false,
       super(
         position: from.clone(),
         size: Vector2.all(GrafosClip.shard.width * inkShardScale),
         anchor: Anchor.center,
         priority: grafosPriorityProjectiles,
       );

  final GrafosClips clips;
  final double duration;
  final double arc;
  final void Function()? onArrive;

  /// Estourado antes de chegar (espada ou acerto).
  final void Function()? onPopped;
  final Vector2 velocity;

  /// Bomba de tempestade (arte e rastro diferentes).
  final bool bomb;

  final Vector2 _from;
  final Vector2? _to;
  double _t = 0;
  bool _done = false;
  final List<Vector2> _trail = [];
  final Paint _paint = Paint();

  /// Estourado pela espada, acertou alguém ou chegou.
  bool get isDone => _done;

  /// Fração do voo (0..1).
  double get progress => (_t / duration).clamp(0.0, 1.0);

  @override
  Future<void> onLoad() async {
    await add(
      clips.loop(
        bomb ? GrafosClip.bomb : GrafosClip.shard,
        size / 2,
        scale: bomb ? stormBombScale : inkShardScale,
      ),
    );
    await add(
      CircleHitbox(
        radius: size.x * 0.45,
        position: size / 2,
        anchor: Anchor.center,
        collisionType: CollisionType.passive,
      ),
    );
  }

  bool hits(Vector2 body) =>
      !_done && position.distanceTo(body) <= inkShardHitRadius + (bomb ? 6 : 0);

  /// Some sem chegar (espada, acerto, fim do golpe).
  void pop({bool splash = true}) {
    if (_done) return;
    _done = true;
    if (splash) onPopped?.call();
    if (splash) {
      parent?.add(
        clips.make(
          GrafosClip.splash,
          position,
          scale: bomb ? 1.4 : 0.9,
          priority: grafosPriorityHazards,
        ),
      );
    }
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_done) return;
    _t += dt;
    _trail.insert(0, position.clone());
    if (_trail.length > 7) _trail.removeLast();
    final to = _to;
    if (to == null) {
      position.add(velocity * dt);
      if (_t >= duration) pop(splash: false);
      return;
    }
    final k = progress;
    position
      ..setFrom(_from + (to - _from) * k)
      ..y -= math.sin(k * math.pi) * arc;
    if (k >= 1) {
      _done = true;
      onArrive?.call();
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    // Rastro: bolhas sumindo atrás do projétil.
    final center = Offset(size.x / 2, size.y / 2);
    final color = bomb ? grafosLightning : grafosInkGlow;
    for (var i = 1; i < _trail.length; i++) {
      final at = (_trail[i] - position).toOffset() + center;
      _paint.color = color.withValues(alpha: 0.4 * (1 - i / _trail.length));
      canvas.drawCircle(at, (bomb ? 9 : 6) * (1 - i / (_trail.length + 2)), _paint);
    }
  }
}

/// Marca no chão de uma ilha onde algo vai cair (pouso do mergulho, bomba):
/// uma elipse vermelha que fecha até o impacto.
class LandingMark extends Component {
  LandingMark({
    required this.ground,
    required this.halfWidth,
    required this.duration,
  }) : super(priority: grafosPriorityHazards);

  /// Centro do chão (segue a ilha).
  final Vector2 Function() ground;
  final double halfWidth;
  final double duration;

  double _t = 0;
  final Paint _ring = Paint()..style = PaintingStyle.stroke;
  final Paint _fill = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_t >= duration + 0.1) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = (_t / duration).clamp(0.0, 1.0);
    final at = ground().toOffset() + const Offset(0, 1);
    final blink = 0.6 + 0.4 * math.sin(_t * 22);
    final w = halfWidth * 2 * (1.3 - 0.5 * k);
    _fill.color = grafosHudDanger.withValues(alpha: 0.18 + 0.2 * k);
    canvas.drawOval(Rect.fromCenter(center: at, width: w, height: 16), _fill);
    _ring
      ..strokeWidth = 3
      ..color = grafosHudDanger.withValues(alpha: blink);
    canvas.drawOval(Rect.fromCenter(center: at, width: w, height: 16), _ring);
    // A mira fechando.
    _ring.strokeWidth = 2;
    canvas.drawOval(
      Rect.fromCenter(center: at, width: w * (1 - k) + 12, height: 6 + 10 * (1 - k)),
      _ring,
    );
  }
}
