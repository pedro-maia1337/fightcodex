// Efeitos de um disparo só da fase do Vagoneiro: respingo de lava, elo
// estilhaçado, onda do apito, estrela de impacto e vapor da caldeira.
//
// Os spritesheets são gerados por `tools/linked_list/gen_fx_sheets.py`
// (6 quadros numa linha, o formato de `ParticleSheets`), desenhados em
// pixel art na resolução nativa e ampliados aqui por um fator inteiro.

library;

import 'package:flame/components.dart';

import '../../../shared/fx/sprite_burst.dart';
import '../linked_list_assets.dart';
import 'linked_list_fx_config.dart';

const String _particles = '${linkedListAssetRoot}effects/particles/';

const String fxLavaSplashAssetPath = '${_particles}lava-splash.png';
const String fxChainShatterAssetPath = '${_particles}chain-shatter.png';
const String fxWhistleRingAssetPath = '${_particles}whistle-ring.png';
const String fxImpactStarAssetPath = '${_particles}impact-star.png';
const String fxSteamPuffAssetPath = '${_particles}steam-puff.png';

// Projéteis (boss/boss_projectiles.dart). Tiras de 6 quadros geradas por
// `tools/linked_list/process_projectile_sprites.py` a partir dos originais
// em new-assets/. Arte pintada, não pixel art: desenhadas com suavização.

/// Brasa em voo: 96x96 nativos, em loop, centrada no ponto da brasa.
const String fxBrasaAssetPath = '${_particles}brasa.png';
const double brasaSpriteWidth = 46;
const double brasaStepTime = 0.08;

/// Brasa acesa no teto do vagão: 128x99 nativos, em loop, base no teto.
const String fxBrasaScorchAssetPath = '${_particles}brasa-scorch.png';
const double brasaScorchSpriteWidth = 86;
const double brasaScorchAspect = 128 / 99;
const double brasaScorchStepTime = 0.09;

/// Elo solto girando: 96x96 nativos, uma volta completa em 6 quadros.
/// O passo dá ~2.5 voltas por segundo.
const String fxPonteiroSoltoAssetPath = '${_particles}ponteiro-solto.png';
const double ponteiroSoltoSpriteWidth = 54;
const double ponteiroSoltoStepTime = 0.065;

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
