// Os três atos da luta contra o Cartógrafo. Cada ato ensina um pedaço da
// aula de grafos do Silvio e liga as mecânicas que vão com ele.

library;

import '../graph/graph_search.dart';
import 'cartographer_strikes.dart';

class CartographerAct {
  const CartographerAct({
    required this.numeral,
    required this.name,
    required this.tagline,
    required this.search,
    required this.hpFloor,
    this.strike,
    this.edgeCut = false,
    this.directed = false,
    this.weighted = false,
    this.degreeStain = false,
    this.anticipate = false,
    this.inkComets = false,
    this.lightning = false,
    this.crumble = false,
  });

  final String numeral;
  final String name;
  final String tagline;

  /// Busca que o Cartógrafo usa em todas as rodadas do ato.
  final SearchKind search;

  /// Vida em que o ato termina: dali para baixo a espada não fere até o
  /// próximo ato começar.
  final int hpFloor;

  /// Golpe do ato, depois que o mapa é fixado em cada rodada.
  final StrikeKind? strike;

  /// Corte de Aresta: na perseguição ele corta uma aresta do caminho
  /// mínimo e o player tem de recalcular.
  final bool edgeCut;

  /// Ato II: o vento deixa arestas de mão única (grafo direcionado) e
  /// empurra quem pula contra ele.
  final bool directed;

  /// Ato III: arestas com tempestade custam mais (grafo ponderado). O
  /// orçamento da perseguição é de custo, não de saltos.
  final bool weighted;

  /// Mancha de Grau: na deriva, a ilha de maior grau leva uma chuva de
  /// tinta.
  final bool degreeStain;

  /// Antecipe a pilha: durante a busca, pule para o vértice que sai da
  /// fronteira antes de o Cartógrafo tirá-lo.
  final bool anticipate;

  /// Na perseguição, cometas de tinta correm pelas arestas da árvore da
  /// busca.
  final bool inkComets;

  /// Raios caem nas arestas com tempestade durante a perseguição.
  final bool lightning;

  /// Ilhas isoladas (grau 0) desmoronam sob o player.
  final bool crumble;

  String get label => '$numeral · $name';
}

const List<CartographerAct> cartographerActs = [
  CartographerAct(
    numeral: 'ATO I',
    name: 'VERTICES E ARESTAS',
    tagline: 'a ilha mais ligada atrai a tinta',
    search: SearchKind.bfs,
    hpFloor: 20,
    strike: StrikeKind.layerWave,
    edgeCut: true,
    degreeStain: true,
  ),
  CartographerAct(
    numeral: 'ATO II',
    name: 'MAO UNICA',
    tagline: 'o vento so deixa pular a favor dele',
    search: SearchKind.dfs,
    hpFloor: 10,
    strike: StrikeKind.deepDive,
    edgeCut: true,
    directed: true,
    anticipate: true,
    inkComets: true,
  ),
  CartographerAct(
    numeral: 'ATO III',
    name: 'O PESO DO CAMINHO',
    tagline: 'nem o caminho mais curto e o mais barato',
    search: SearchKind.dijkstra,
    hpFloor: 0,
    strike: StrikeKind.costWave,
    weighted: true,
    lightning: true,
    crumble: true,
  ),
];

/// Cinemática de começo de ato, de derrota e de vitória.
const double cartographerActCinematicDuration = 2.8;
const double cartographerCinematicZoom = 0.8;

/// Mancha de Grau: quando começa na deriva, quanto tempo de aviso e quanto
/// tempo a chuva de tinta cai.
const double degreeStainDelay = 0.8;
const double degreeStainWarning = 1.6;
const double degreeStainRain = 1.3;
const int degreeStainDamage = 1;

/// Vento (Ato II): empurrão de quem pula contra a mão da aresta.
const double windGustSpeedX = 260;
const double windGustSpeedY = 160;

/// Antecipe a pilha: tempo para pular, quantas perguntas por busca e
/// quanto cada acerto soma à janela exposta.
const double anticipateWindow = 4.0;
const int anticipateMaxPrompts = 2;
const double anticipateBonusSeconds = 1.0;

/// Cometas de tinta (Ato II): intervalo, velocidade.
const double inkCometInterval = 3.2;
const double inkCometSpeed = 230;

/// Tempestades (Ato III): peso de uma aresta com tempestade, quantas além
/// das do caminho de menos saltos.
const int stormWeight = 3;
const int stormExtraEdges = 2;

/// Raios: intervalo, aviso e duração do golpe; distância à aresta que
/// machuca.
const double lightningInterval = 2.4;
const double lightningWarning = 0.8;
const double lightningStrike = 0.25;
const double lightningReach = 30;
const int lightningDamage = 1;

/// Ilhas isoladas: tempo isolada sob o player até ceder, e quanto tempo
/// ficam sem chão.
const double crumbleDelay = 1.2;
const double crumbleDuration = 1.6;

// ---------------------------------------------------------------------------
// Golpes (boss/cartographer_strikes.dart)
// ---------------------------------------------------------------------------

/// Telegrafia: quanto tempo o mapa mostra por onde o golpe vai passar.
const double strikeGaze = 2.0;
const double strikeFinalGaze = 2.6;

/// Onda em Largura: intervalo entre uma camada e a próxima.
const double strikeLayerInterval = 0.85;

/// Onda de Custo: segundos por unidade de custo.
const double strikeCostUnit = 0.45;
const int strikeCostStorms = 3;

/// Quanto tempo uma erupção machuca quem está na ilha.
const double strikeEruptWindow = 0.45;
const int strikeDamage = 1;

/// Mergulho: duração de cada salto dele, quantos saltos no máximo e o raio
/// do contato com o corpo dele.
const double strikeDiveStep = 0.42;
const int strikeDiveMaxMoves = 10;
const double strikeDiveContact = 44;

/// Depois de um golpe ele fica exposto por pouco tempo (núcleo exposto).
const double strikeExposedDuration = 2.8;

/// Tempestade Final: com a vida em [finalStormHp] ou menos (uma vez, no
/// Ato III). Raios em toda ilha fora do caminho dourado a cada
/// [strikeFinalPulse]; achar o Cartógrafo dá uma janela longa e crítica.
const int finalStormHp = 6;
const int strikeFinalDistance = 4;
const double strikeFinalPulse = 1.3;
const double strikeFinalWarning = 0.6;
const double strikeFinalDuration = 14;
const double strikeFinalExposed = 7;

/// Corte de Aresta: quando (fração do tempo da perseguição que já passou)
/// e quanto tempo a aresta pisca antes de sumir.
const double edgeCutAt = 0.3;
const double edgeCutWarning = 1.1;

/// Corte de Aresta: tempo extra dado quando o caminho muda.
const double edgeCutTimeBonus = 3;

/// Cartão com o nome do boss antes do Ato I; faixa explicando a busca;
/// quanto tempo o caminho certo fica na tela depois de um erro; cartão da
/// vitória.
const double cartographerBossCardDuration = 2.0;
const double cartographerSearchBanner = 2.2;
const double cartographerLessonHold = 1.8;
const double cartographerVictoryCardDuration = 4.0;

/// Rota perfeita: achar o Cartógrafo com pelo menos esta fração do tempo
/// sobrando deixa a janela exposta maior e o próximo golpe crítico.
const double perfectRouteTimeFraction = 0.5;
const double perfectRouteBonusSeconds = 2.0;
const int criticalMultiplier = 2;
