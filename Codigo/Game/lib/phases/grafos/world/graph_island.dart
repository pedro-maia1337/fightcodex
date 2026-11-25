// Uma ilha do arquipélago: a arte e o chão em que o player pisa.

import 'dart:math' as math;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../../../shared/physics/player_platform.dart';
import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';

/// [position] é o centro do chão (anchor topCenter); o colisor ocupa a
/// largura do chão e a arte é posicionada para que a linha do chão dela
/// coincida com ele. As ilhas em órbita são movidas por `Archipelago`.
class GraphIsland extends PositionComponent implements PlayerPlatform {
  GraphIsland({
    required this.spec,
    required this.image,
    required this.spriteScale,
    required double halfWidth,
    required Vector2 position,
  }) : super(
         position: position,
         size: Vector2(halfWidth * 2, grafosIslandColliderThickness),
         anchor: Anchor.topCenter,
         priority: grafosPriorityIslands,
       );

  final IslandSpec spec;
  final Sprite image;
  final double spriteScale;

  int get index => spec.index;

  late final SpriteComponent _art;
  late final Vector2 _artRest;

  /// Ato III: a ilha treme ([warn]) e depois cede ([collapse]), ficando sem
  /// chão por um tempo.
  double _shake = 0;
  double _collapsed = 0;
  double _sink = 0;
  double _clock = 0;

  bool get isCollapsed => _collapsed > 0;

  /// Tremendo: vai ceder em breve.
  bool get isWarning => _shake > 0;

  /// Começa a tremer (aviso de que vai ceder).
  void warn() => _shake = math.max(_shake, 0.1);

  /// Para de tremer sem ceder.
  void calm() => _shake = 0;

  /// Cede por [seconds]: sem chão, a arte afunda e some um pouco.
  void collapse(double seconds) {
    _collapsed = seconds;
    _shake = 0;
  }

  @override
  bool get isSolid => _collapsed <= 0;

  @override
  double get platformTopY => position.y;

  /// Centro do corpo de pedra (o medalhão, na ilha em órbita), onde o grafo
  /// desenha o vértice.
  Vector2 get bodyCenter =>
      position + Vector2(0, spec.sprite.badgeDrop * spriteScale);

  @override
  Future<void> onLoad() async {
    final ground = spec.sprite.ground;
    final artSize = image.srcSize * spriteScale;
    _artRest = Vector2(
      size.x / 2 - ground.centerX * spriteScale,
      -ground.y * spriteScale,
    );
    _art = SpriteComponent(
      sprite: image,
      size: artSize,
      position: _artRest.clone(),
    );
    await add(_art);
    await add(
      RectangleHitbox(size: size.clone(), collisionType: CollisionType.passive),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    if (_collapsed > 0) _collapsed = math.max(0, _collapsed - dt);
    final sinkTarget = _collapsed > 0 ? 1.0 : 0.0;
    _sink += (sinkTarget - _sink) * (1 - math.exp(-6 * dt));
    if (_sink < 0.002) _sink = 0;
    final jitter = _shake > 0 ? math.sin(_clock * 70) * 3 : 0.0;
    _art
      ..position.setValues(_artRest.x + jitter, _artRest.y + _sink * 40)
      ..opacity = 1 - 0.55 * _sink;
  }
}
