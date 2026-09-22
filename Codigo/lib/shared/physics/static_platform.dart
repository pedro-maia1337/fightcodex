import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import 'player_platform.dart';

class StaticPlatform extends PositionComponent implements PlayerPlatform {
  @override
  bool get isSolid => true;

  @override
  double get platformTopY => position.y;

  StaticPlatform({required Vector2 position, required Vector2 size})
      : super(position: position, size: size, anchor: Anchor.topLeft);

  @override
  Future<void> onLoad() async {
    await add(
      RectangleHitbox(
        size: size.clone(),
        collisionType: CollisionType.passive,
      ),
    );
  }
}
