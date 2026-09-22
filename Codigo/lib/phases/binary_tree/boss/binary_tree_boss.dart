import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../binary_tree_assets.dart';

const String bossSpriteAssetPath = '${binaryTreeAssetRoot}boss/sprite.png';
const double bossFrameWidth = 2097 / 4;
const double bossFrameHeight = 750;

const int bossIdleFrameCount = 4;
const double bossIdleStepTime = 0.15;

const double bossDisplayScale = 0.26;

class BinaryTreeBoss extends SpriteAnimationComponent {
  BinaryTreeBoss({required Vector2 position})
    : super(
        position: position,
        anchor: Anchor.bottomCenter,
        size: Vector2(
          bossFrameWidth * bossDisplayScale,
          bossFrameHeight * bossDisplayScale,
        ),
      );

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(bossSpriteAssetPath);
    final sheet = SpriteSheet(
      image: image,
      srcSize: Vector2(bossFrameWidth, bossFrameHeight),
    );
    animation = sheet.createAnimation(
      row: 0,
      stepTime: bossIdleStepTime,
      to: bossIdleFrameCount,
      loop: true,
    );
  }
}
