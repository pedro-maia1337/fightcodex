import 'dart:ui' show FilterQuality;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import '../boss/vagoneiro_boss.dart';
import 'ambient_light.dart';
import 'linked_list_fx_config.dart';

/// The boss's dock (Módulo 16: `doca-v2.png`) — a deck fused to a small
/// locomotive bolted into the rock at the arena's right edge.
///
/// Positioned by the deck's top surface, not by its canvas: row
/// [bossDockDeckTopNativeY] lands on `boss.visibleFootY`, and native x
/// [bossDockBossNativeX] lands under the boss. The art already faces the
/// right way (rock on the right, deck and chains running left), so unlike
/// the Módulo 14 dock it is not mirrored.
///
/// A second sprite — the heated twin, same canvas — sits on top at opacity
/// 0 and is eased in with [heated], so the exposed window reads as the
/// boiler overheating.
class BossDock extends SpriteComponent {
  BossDock._({
    required Vector2 position,
    required Vector2 size,
    required int priority,
  }) : super(
          position: position,
          size: size,
          priority: priority,
          anchor: Anchor.topLeft,
        ) {
    paint
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    // Módulo 13, item 2: the same cool wash the wagons and chains carry.
    applyAmbientCoolTint(this);
  }

  late final SpriteComponent _heated;
  double _heat = 0;

  /// Whether the heated twin should be showing (eased, not instant).
  bool heated = false;

  /// Current crossfade amount, 0 (normal) .. 1 (heated). For tests.
  double get heat => _heat;

  static Future<BossDock> under(
    VagoneiroBoss boss, {
    int priority = fxPriorityBossDock,
  }) async {
    final image = await Flame.images.load(bossDockAssetPath);
    final heatedImage = await Flame.images.load(bossDockHeatedAssetPath);

    final size = Vector2(
      image.width * bossDockRenderScale,
      image.height * bossDockRenderScale,
    );
    final position = Vector2(
      boss.position.x - bossDockBossNativeX * bossDockRenderScale,
      boss.visibleFootY - bossDockDeckTopNativeY * bossDockRenderScale,
    );

    final dock = BossDock._(position: position, size: size, priority: priority)
      ..sprite = Sprite(image);
    dock._heated = SpriteComponent(sprite: Sprite(heatedImage), size: size)
      ..paint.filterQuality = FilterQuality.none
      ..opacity = 0;
    await dock.add(dock._heated);
    return dock;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final goal = heated ? 1.0 : 0.0;
    if (_heat == goal) {
      return;
    }
    final step = dt / bossDockHeatFadeSeconds;
    _heat = heated
        ? (_heat + step).clamp(0.0, 1.0)
        : (_heat - step).clamp(0.0, 1.0);
    _heated.opacity = _heat;
  }

  /// World point at the mouth of the locomotive's chimney (native
  /// (1140, 130) of `doca-v2.png`), where its steam comes out.
  Vector2 get chimneyTop => position + Vector2(1140, 130) * bossDockRenderScale;

  /// World y of the deck's top surface.
  double get deckTopY => position.y + bossDockDeckTopNativeY * bossDockRenderScale;

  /// World x of the dock's left edge, where its chains leave the art.
  double get chainTipX => position.x + bossDockChainTipNativeX * bossDockRenderScale;

  /// World y of the two chains leaving the dock.
  List<double> get chainTipYs => [
        for (final row in bossDockChainNativeRows)
          position.y + row * bossDockRenderScale,
      ];
}
