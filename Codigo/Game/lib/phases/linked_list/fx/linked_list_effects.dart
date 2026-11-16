// Efeitos de um disparo só da fase do Vagoneiro: respingo de lava, elo
// estilhaçado, onda do apito, estrela de impacto e vapor da caldeira.
//
// Os spritesheets são gerados por `tools/linked_list/gen_fx_sheets.py`
// (6 quadros numa linha, o formato de `ParticleSheets`), desenhados em
// pixel art na resolução nativa e ampliados aqui por um fator inteiro.

library;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../../../shared/fx/sprite_burst.dart';
import '../linked_list_assets.dart';
import 'linked_list_fx_config.dart';

const String _particles = '${linkedListAssetRoot}effects/particles/';

const String fxLavaSplashAssetPath = '${_particles}lava-splash.png';
const String fxChainShatterAssetPath = '${_particles}chain-shatter.png';
const String fxWhistleRingAssetPath = '${_particles}whistle-ring.png';
const String fxImpactStarAssetPath = '${_particles}impact-star.png';
const String fxSteamPuffAssetPath = '${_particles}steam-puff.png';

// Projéteis (boss/boss_projectiles.dart), gerados por
// `tools/linked_list/gen_projectile_sprites.py`. A brasa reaproveita a arte
// da Fúria da Árvore Binária (wisp e coluna de fogo) remapeada para o fogo
// da caldeira; o ponteiro é o elo partido da própria corrente da fase.

/// Brasa em voo — um cometa: grade 8x2 de 116x54, 16 quadros em loop,
/// cabeça à direita (o código gira o sprite na direção do voo).
const String fxBrasaCometaAssetPath = '${_particles}brasa-cometa.png';
const double brasaCometaFrameWidth = 116;
const double brasaCometaFrameHeight = 54;
const int brasaCometaFrames = 16;
const double brasaCometaStepTime = 0.045;
const double brasaCometaWidth = 108;

/// Onde fica a cabeça do cometa dentro do quadro (o ponto do projétil).
const double brasaCometaHeadX = 0.737;
const double brasaCometaHeadY = 0.55;

/// Coluna de fogo da explosão no teto: grade 8x4 de 320x180, 31 quadros,
/// base do fogo na borda de baixo.
const String fxBrasaColunaAssetPath = '${_particles}brasa-coluna.png';
const double brasaColunaFrameWidth = 320;
const double brasaColunaFrameHeight = 180;
const int brasaColunaFrames = 31;
const double brasaColunaStepTime = 0.05;
const double brasaColunaWidth = 150;
const double brasaColunaHeight = 128;

/// Elo solto: 6 quadros 128x128 (só o brilho das pontas muda; o giro é
/// feito no código). A versão azul é o elo depois de rebatido.
const String fxPonteiroSoltoAssetPath = '${_particles}ponteiro-solto.png';
const String fxPonteiroRebatidoAssetPath =
    '${_particles}ponteiro-solto-rebatido.png';
const double ponteiroSoltoSpriteWidth = 74;
const double ponteiroSoltoStepTime = 0.07;

/// Animações de grade (N quadros em linhas de [columns]) em cache, para
/// as folhas que não seguem a tira de 6 do [ParticleSheets].
class GridSheets {
  static final Map<String, SpriteAnimation> _cache = {};

  static Future<SpriteAnimation> animation(
    String path, {
    required Vector2 frame,
    required int count,
    required double stepTime,
  }) async {
    final key = '$path|$stepTime';
    final cached = _cache[key];
    if (cached != null) {
      return cached;
    }
    final sheet = SpriteSheet(
      image: await Flame.images.load(path),
      srcSize: frame,
    );
    final animation = SpriteAnimation.spriteList(
      [for (var i = 0; i < count; i++) sheet.getSpriteById(i)],
      stepTime: stepTime,
    );
    _cache[key] = animation;
    return animation;
  }
}

/// Acima dos vagões (1), do foreground (2) e do dim (3), abaixo do overlay
/// de combate (5).
const int fxPriorityPhaseEffects = 4;

/// 64x64 nativos x2: a coluna de lava sobe ~70px de mundo.
const double lavaSplashWidth = 160;
const double lavaSplashStepTime = 0.07;

/// 48x48 nativos x1.5: o elo partido fica do tamanho dos elos da corrente
/// ampliados o bastante para ler o rompimento.
const double chainShatterWidth = 96;
const double chainShatterStepTime = 0.06;

/// 64x64 nativos x1.5, centrada na boca do boss.
const double whistleRingWidth = 130;
const double whistleRingStepTime = 0.08;

const double impactStarWidth = 96;
const double impactStarStepTime = 0.045;

const double steamPuffWidth = 72;
const double steamPuffStepTime = 0.1;

Future<SpriteBurst> _burst(
  String path,
  Vector2 position, {
  required double width,
  required double stepTime,
  bool centred = false,
  int priority = fxPriorityPhaseEffects,
  double opacity = 1,
}) async {
  final animation = await ParticleSheets.animation(
    path,
    stepTime: stepTime,
    loop: false,
  );
  // SpriteBurst ancora em bottomCenter; efeitos radiais descem meia altura
  // para ficarem centrados no ponto pedido.
  final at = centred ? position + Vector2(0, width / 2) : position.clone();
  return SpriteBurst(
    animation: animation,
    position: at,
    width: width,
    aspectRatio: 1,
    priority: priority,
    opacity: opacity,
  );
}

/// Respingo na superfície da lava, com a base em [surface].
Future<SpriteBurst> lavaSplashBurst(Vector2 surface) => _burst(
  fxLavaSplashAssetPath,
  surface,
  width: lavaSplashWidth,
  stepTime: lavaSplashStepTime,
);

/// Elo rompendo, centrado no ponto onde a corrente prende no vagão.
Future<SpriteBurst> chainShatterBurst(Vector2 centre) => _burst(
  fxChainShatterAssetPath,
  centre,
  width: chainShatterWidth,
  stepTime: chainShatterStepTime,
  centred: true,
);

/// Onda sonora do apito, centrada na boca do boss.
Future<SpriteBurst> whistleRingBurst(Vector2 centre) => _burst(
  fxWhistleRingAssetPath,
  centre,
  width: whistleRingWidth,
  stepTime: whistleRingStepTime,
  centred: true,
);

/// Golpe que conecta no boss.
Future<SpriteBurst> impactStarBurst(Vector2 centre) => _burst(
  fxImpactStarAssetPath,
  centre,
  width: impactStarWidth,
  stepTime: impactStarStepTime,
  centred: true,
);

/// Vapor escapando da caldeira, atrás da silhueta do boss.
Future<SpriteBurst> steamPuffBurst(Vector2 base) => _burst(
  fxSteamPuffAssetPath,
  base,
  width: steamPuffWidth,
  stepTime: steamPuffStepTime,
  priority: fxPriorityBossBackdropFx,
  opacity: 0.6,
);
