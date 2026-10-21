// Uma ilha do arquipélago: a arte e o chão em que o player pisa.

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

  @override
  bool get isSolid => true;

  @override
  double get platformTopY => position.y;

  /// Centro do corpo de pedra, onde o grafo desenha o vértice.
  Vector2 get bodyCenter =>
      position + Vector2(0, grafosVertexBadgeDrop * spriteScale);

  @override
  Future<void> onLoad() async {
    final ground = spec.sprite.ground;
    final artSize = image.srcSize * spriteScale;
    await add(
      SpriteComponent(
        sprite: image,
        size: artSize,
        position: Vector2(
          size.x / 2 - ground.centerX * spriteScale,
          -ground.y * spriteScale,
        ),
      ),
    );
    await add(
      RectangleHitbox(size: size.clone(), collisionType: CollisionType.passive),
    );
  }
}
