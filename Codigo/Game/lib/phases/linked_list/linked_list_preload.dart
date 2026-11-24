// Pré-carregamento das imagens que a luta só usa depois de começar.

library;

import 'package:flame/flame.dart';

import '../../shared/fx/fx_config.dart';
import 'fx/linked_list_effects.dart';
import 'fx/linked_list_fx_config.dart';
import 'wagon/vagao.dart';

/// Imagens que, sem isto, só seriam decodificadas no primeiro uso — no
/// meio da luta, travando aquele frame: os quadros de tremor/queda do
/// vagão (primeiro RemoverNo), as brasas (primeiro InserirNo, a coluna tem
/// 2560x720), o elo solto e as partículas de impacto, faísca e fumaça.
///
/// O que a cena já carrega no próprio `onLoad` (fundos, boss, doca, vagão
/// parado, correntes, trilho) não precisa estar aqui: já está no cache.
final List<String> linkedListDeferredImages = List.unmodifiable([
  // Vagão: tremor e queda.
  for (final frame in vagaoTremorFrames) frame.assetPath,
  for (final frame in vagaoFallingFrames) frame.assetPath,
  // Projéteis do boss.
  fxBrasaCometaAssetPath,
  fxBrasaColunaAssetPath,
  fxPonteiroSoltoAssetPath,
  fxPonteiroRebatidoAssetPath,
  // Partículas da fase.
  fxLavaSplashAssetPath,
  fxChainShatterAssetPath,
  fxWhistleRingAssetPath,
  fxImpactStarAssetPath,
  fxSteamPuffAssetPath,
  fxSparkEmberAssetPath,
  fxSmokeWispAssetPath,
  // Compartilhadas (poeira do pouso, brilho quente).
  fxDustPoofAssetPath,
  fxGlowWarmSoftAssetPath,
]);

/// Decodifica todas as [linkedListDeferredImages] no cache global do Flame
/// (o mesmo que os componentes leem), em paralelo, durante o carregamento
/// da fase. Depois disso, `Flame.images.load` no meio da luta devolve a
/// imagem já pronta.
Future<void> preloadLinkedListImages() async {
  await Flame.images.loadAll(linkedListDeferredImages);
}
