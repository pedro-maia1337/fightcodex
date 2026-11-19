// Os clipes de efeito dos golpes do Cartógrafo (gerados por
// `tools/grafos/gen_fx.py`): uma linha de frames por folha, tocados uma vez.

import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../grafos_assets.dart';

enum GrafosClip {
  /// A tinta borbulha no chão e sobe numa coluna (base no chão).
  geyser('effects/ink_geyser.png', 8, 48, 128, 0.07, Anchor.bottomCenter),

  /// Respingo radial (centro).
  splash('effects/ink_splash.png', 6, 64, 64, 0.06, Anchor.center),

  /// Anel de choque no chão (centro).
  ring('effects/shock_ring.png', 6, 128, 48, 0.055, Anchor.center),

  /// Pilar de raio (base no chão).
  bolt('effects/lightning_pillar.png', 6, 40, 160, 0.06, Anchor.bottomCenter),

  /// Espada aparando o mergulho ou estourando um projétil (centro).
  parry('effects/parry_spark.png', 6, 72, 72, 0.05, Anchor.center),

  /// Estilhaço de tinta girando (loop, centro).
  shard('effects/ink_shard.png', 4, 32, 32, 0.06, Anchor.center),

  /// Bomba de tempestade (loop, centro).
  bomb('effects/storm_bomb.png', 4, 40, 40, 0.08, Anchor.center),

  /// Pouso do mergulho: meias-luas de tinta e poeira (base no chão).
  impact('effects/dive_impact.png', 6, 160, 64, 0.055, Anchor.bottomCenter);

  const GrafosClip(
    this.path,
    this.frames,
    this.width,
    this.height,
    this.step,
    this.anchor,
  );

  final String path;
  final int frames;
  final double width;
  final double height;
  final double step;
  final Anchor anchor;

  String get assetPath => '$grafosAssetRoot$path';

  double get duration => frames * step;
}

class GrafosClips {
  GrafosClips._(this._animations);

  final Map<GrafosClip, SpriteAnimation> _animations;

  static Future<GrafosClips> load() async {
    final animations = <GrafosClip, SpriteAnimation>{};
    for (final clip in GrafosClip.values) {
      final image = await Flame.images.load(clip.assetPath);
      animations[clip] = SpriteSheet(
        image: image,
        srcSize: Vector2(clip.width, clip.height),
      ).createAnimation(row: 0, stepTime: clip.step, to: clip.frames);
    }
    return GrafosClips._(animations);
  }

  /// Um componente que toca [clip] uma vez em [at] e some.
  SpriteAnimationComponent make(
    GrafosClip clip,
    Vector2 at, {
    double scale = 2,
    int priority = 0,
    double opacity = 1,
  }) {
    return SpriteAnimationComponent(
      animation: _animations[clip]!.clone()..loop = false,
      position: at.clone(),
      size: Vector2(clip.width, clip.height) * scale,
      anchor: clip.anchor,
      priority: priority,
      removeOnFinish: true,
      paint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
  }

  /// Como [make], mas em loop até alguém tirar o componente.
  SpriteAnimationComponent loop(
    GrafosClip clip,
    Vector2 at, {
    double scale = 2,
    int priority = 0,
  }) {
    return SpriteAnimationComponent(
      animation: _animations[clip]!.clone()..loop = true,
      position: at.clone(),
      size: Vector2(clip.width, clip.height) * scale,
      anchor: clip.anchor,
      priority: priority,
      paint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false,
    );
  }
}
