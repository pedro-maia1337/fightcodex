// Os clipes de efeito dos golpes do Cartógrafo: uma linha de frames por
// folha, tocados uma vez. Estilhaço e bomba vêm de `tools/grafos/gen_fx.py`;
// os outros, das artes em `source/fx_*.png` processadas por
// `tools/grafos/process_fx_sheets.py`.

import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../grafos_assets.dart';

enum GrafosClip {
  /// A tinta borbulha no chão e sobe numa coluna em espiral (base no chão).
  geyser('effects/ink_geyser.png', 12, 76, 256, 0.05, Anchor.bottomCenter),

  /// Respingo radial (centro).
  splash('effects/ink_splash.png', 10, 144, 143, 0.04, Anchor.center),

  /// Anel de choque no chão, com pedrinhas voando (centro).
  ring('effects/shock_ring.png', 12, 256, 167, 0.035, Anchor.center),

  /// Raio caindo e o estouro no chão (base no chão).
  bolt('effects/lightning_pillar.png', 9, 109, 320, 0.045, Anchor.bottomCenter),

  /// Espada aparando o mergulho ou estourando um projétil (centro).
  parry('effects/parry_spark.png', 8, 144, 138, 0.045, Anchor.center),

  /// Estilhaço de tinta girando (loop, centro).
  shard('effects/ink_shard.png', 4, 32, 32, 0.06, Anchor.center, 1),

  /// Bomba de tempestade (loop, centro).
  bomb('effects/storm_bomb.png', 4, 40, 40, 0.08, Anchor.center, 1),

  /// Pouso do mergulho: meias-luas de tinta e poeira (base no chão).
  impact('effects/dive_impact.png', 10, 320, 223, 0.04, Anchor.bottomCenter),

  /// Cabeça do rio de tinta (loop, centro, virada para a direita). A folha
  /// tem 3 linhas, uma por busca: BFS, DFS e Dijkstra.
  riverHead('effects/ink_river_head.png', 8, 96, 98, 0.07, Anchor.center);

  const GrafosClip(
    this.path,
    this.frames,
    this.srcWidth,
    this.srcHeight,
    this.step,
    this.anchor, [
    this.density = 2,
  ]);

  final String path;
  final int frames;

  /// Tamanho de um quadro na folha (px da imagem).
  final double srcWidth;
  final double srcHeight;
  final double step;
  final Anchor anchor;

  /// Px da imagem por unidade de [width]: as artes novas vêm com o dobro
  /// de detalhe, para ficarem perto de 1:1 na tela com a escala padrão 2.
  final double density;

  /// Tamanho de exibição na escala 1 (o clipe é desenhado com [scale]×).
  double get width => srcWidth / density;
  double get height => srcHeight / density;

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
        srcSize: Vector2(clip.srcWidth, clip.srcHeight),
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
