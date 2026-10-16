import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../linked_list_assets.dart';

/// `lava-floor.png` (tools/linked_list/process_new_assets.py, from
/// `new-lava-flor.png`): 6 frames stacked vertically, each tileable
/// horizontally, bottom-aligned on the lava body with the heat glow above
/// fading to transparent.
const String lavaFloorAssetPath = '${linkedListAssetRoot}effects/lava-floor.png';
const int lavaFloorFrameCount = 6;

/// 116 native px per frame -> ~93px of lava and glow on screen.
const double lavaFloorRenderScale = 0.8;
const double lavaFloorStepTime = 0.14;

/// In front of the backdrop and the dock's base, behind the wagons (0) —
/// a falling wagon or player sinks *into* it.
const int fxPriorityLavaFloor = -5;

/// The lava the arena floats over (Módulo 16).
///
/// Before this the only thing under the track was the painted backdrop, so
/// falling read as "left the screen" rather than as a hazard. The strip is
/// tiled across the whole arena with every tile on the same frame, and
/// sits just under `deathZone.y`: crossing the death line now visibly
/// means touching the lava.
class LavaFloor extends PositionComponent {
  LavaFloor({required this.fromX, required this.toX, required this.bottomY})
    : super(priority: fxPriorityLavaFloor);

  final double fromX;
  final double toX;
  final double bottomY;

  final List<SpriteAnimationComponent> _tiles = [];

  /// Top of the drawn strip (glow included), in world y.
  late final double topY;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(lavaFloorAssetPath);
    final frameW = image.width.toDouble();
    final frameH = image.height / lavaFloorFrameCount;
    final sheet = SpriteSheet(image: image, srcSize: Vector2(frameW, frameH));
    final animation = SpriteAnimation.spriteList(
      [for (var i = 0; i < lavaFloorFrameCount; i++) sheet.getSprite(i, 0)],
      stepTime: lavaFloorStepTime,
    );

    final tileW = frameW * lavaFloorRenderScale;
    final tileH = frameH * lavaFloorRenderScale;
    topY = bottomY - tileH;
    // One ticker shared by every tile, so the whole floor animates as one
    // surface instead of each tile drifting out of phase.
    final ticker = animation.createTicker();
    for (var x = fromX; x < toX; x += tileW - 1) {
      final tile = SpriteAnimationComponent(
        animation: animation,
        position: Vector2(x, topY),
        size: Vector2(tileW, tileH),
        playing: false,
      )..paint.filterQuality = FilterQuality.none;
      _tiles.add(tile);
      await add(tile);
    }
    _ticker = ticker;
  }

  SpriteAnimationTicker? _ticker;

  @override
  void update(double dt) {
    super.update(dt);
    final ticker = _ticker;
    if (ticker == null) {
      return;
    }
    ticker.update(dt);
    for (final tile in _tiles) {
      tile.animationTicker?.currentIndex = ticker.currentIndex;
    }
  }
}
