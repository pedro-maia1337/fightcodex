// Os clipes das folhas de efeito da fase (`effects/`), gerados por
// `tools/logica/process_fx_sheets.py`. Os que tocam uma vez somem no fim;
// os de loop ficam até alguém tirar o componente.

import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../logica_assets.dart';

enum LogicaClip {
  /// Coluna de luz e pedras subindo do chão: a explosão de um orbe do `for`
  /// (base no chão).
  orbPillar('effects/orb_pillar.png', 8, 107, 218, 0.055, Anchor.bottomCenter),

  /// Onda de choque do martelo correndo pelo chão (base no chão).
  hammerShockwave(
    'effects/hammer_shockwave.png',
    6,
    246,
    76,
    0.07,
    Anchor.bottomCenter,
  ),

  /// Impacto do disparo do `while` (centro).
  boltImpact('effects/while_bolt_impact.png', 6, 45, 46, 0.05, Anchor.center),

  /// O escudo do `while` estilhaçando no `break;` (centro).
  shieldShatter('effects/shield_shatter.png', 6, 82, 102, 0.06, Anchor.center),

  /// Orbe do `for` apagado, girando (loop, centro).
  orbDim('effects/for_orb.png', 4, 36, 35, 0.1, Anchor.center, loop: true),

  /// Orbe do `for` aceso, prestes a explodir (loop, centro; 2ª linha).
  orbLit(
    'effects/for_orb.png',
    4,
    36,
    35,
    0.06,
    Anchor.center,
    loop: true,
    row: 1,
  ),

  /// O disparo do `while` voando para a ESQUERDA (loop, centro).
  bolt('effects/while_bolt.png', 4, 77, 22, 0.06, Anchor.center, loop: true),

  /// Domo do escudo do `while` (loop, base no chão).
  shieldDome(
    'effects/shield_dome.png',
    4,
    104,
    92,
    0.12,
    Anchor.bottomCenter,
    loop: true,
  ),

  /// Setas girando do laço infinito (loop, centro).
  glitchLoop(
    'effects/glitch_loop.png',
    6,
    36,
    31,
    0.08,
    Anchor.center,
    loop: true,
  );

  const LogicaClip(
    this.path,
    this.frames,
    this.width,
    this.height,
    this.step,
    this.anchor, {
    this.loop = false,
    this.row = 0,
  });

  final String path;
  final int frames;

  /// Tamanho de um quadro na folha (px).
  final double width;
  final double height;
  final double step;
  final Anchor anchor;
  final bool loop;
  final int row;

  String get assetPath => '$logicaAssetRoot$path';

  double get duration => frames * step;
}

class LogicaClips {
  LogicaClips._(this._animations);

  final Map<LogicaClip, SpriteAnimation> _animations;

  static Future<LogicaClips> load() async {
    final animations = <LogicaClip, SpriteAnimation>{};
    for (final clip in LogicaClip.values) {
      final image = await Flame.images.load(clip.assetPath);
      animations[clip] = SpriteSheet(
        image: image,
        srcSize: Vector2(clip.width, clip.height),
      ).createAnimation(row: clip.row, stepTime: clip.step, to: clip.frames);
    }
    return LogicaClips._(animations);
  }

  /// Um componente que toca [clip] em [at]: uma vez (e some) ou em loop.
  /// [flip] espelha na horizontal.
  SpriteAnimationComponent make(
    LogicaClip clip,
    Vector2 at, {
    double scale = 2,
    int priority = 0,
    double opacity = 1,
    bool flip = false,
  }) {
    final component = SpriteAnimationComponent(
      animation: _animations[clip]!.clone()..loop = clip.loop,
      position: at.clone(),
      size: Vector2(clip.width, clip.height) * scale,
      anchor: clip.anchor,
      priority: priority,
      removeOnFinish: !clip.loop,
      paint: Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
    if (flip) component.flipHorizontally();
    return component;
  }
}
