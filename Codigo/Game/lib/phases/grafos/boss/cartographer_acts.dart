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

  /// Ato II: o vento deixa arestas de mão única (grafo direcionado) e
  /// empurra quem pula contra ele.
  final bool directed;

  /// Ato III: arestas com tempestade custam mais (grafo ponderado). A rota
  /// da perseguição é a mais barata, não a de menos saltos.
  final bool weighted;

  /// Mancha de Grau: na deriva, a ilha de maior grau dispara um estilhaço de
  /// tinta por cada uma das suas arestas.
  final bool degreeStain;

  /// Antecipe a pilha: durante a busca, pule para o vértice que sai da
  /// fronteira antes de o Cartógrafo tirá-lo.
  final bool anticipate;

  /// Na perseguição, cometas de tinta correm pela rota, da ilha dele até o
  /// player.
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
    strike: StrikeKind.branchVolley,
    inkComets: true,
    degreeStain: true,
  ),
  CartographerAct(
    numeral: 'ATO II',
    name: 'MAO UNICA',
    tagline: 'o vento so deixa pular a favor dele',
    search: SearchKind.dfs,
    hpFloor: 10,
    strike: StrikeKind.deepDive,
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
    strike: StrikeKind.costBarrage,
    weighted: true,
    lightning: true,
    crumble: true,
  ),
];

/// Cinemática de começo de ato, de derrota e de vitória.
const double cartographerActCinematicDuration = 2.8;
const double cartographerCinematicZoom = 0.8;

/// Mancha de Grau: quando começa na deriva, quanto tempo de aviso, quanto
/// tempo a tinta cai na ilha marcada e quanto a tinta leva para correr
/// pela aresta até a ilha vizinha (onde vira uma onda no chão).
const double degreeStainDelay = 0.8;
const double degreeStainWarning = 1.6;
const double degreeStainRain = 0.6;
const double degreeStainFlow = 0.45;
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

/// Telegrafia: quanto tempo o mapa mostra por onde o golpe vai passar (na
/// primeira vez de cada golpe, com o cartão da regra; depois, mais curto).
const double strikeGaze = 2.2;
const double strikeGazeShort = 1.3;
const double strikeFinalGaze = 2.6;

/// Quanto tempo da telegrafia mostra o mapa inteiro antes de a câmera
/// voltar a seguir o player (com zoom [strikeCameraZoom], puxando
/// [strikeCameraLean] para o boss ou para o FIM).
const double strikeMapView = 1.0;
const double strikeCameraZoom = 0.8;
const double strikeCameraLean = 0.35;

const int strikeDamage = 1;

/// Depois de um golpe ele cai exausto e fica exposto por pouco tempo. Quem
/// passou pelo golpe sem levar dano ganha o golpe crítico.
const double strikeExposedDuration = 3.2;

/// Mergulho (todos os golpes terminam com um): quanto ele fica agachado
/// mirando (a marca vermelha no chão do alvo), quanto dura o salto, a
/// altura do arco, o contato no ar e o pouso — a brecha em que a espada o
/// apara. No pouso saem [strikeDiveShards] estilhaços rasantes para cada
/// lado.
const double strikeDiveCrouch = 0.35;
const double strikeDiveFlight = 0.55;
const double strikeDiveArc = 110;
const double strikeDiveContact = 44;
const double strikeDiveHold = 0.45;
const double strikeDiveImpactRadius = 46;
const int strikeDiveShards = 2;
const double strikeDiveShardSpeed = 260;
const double strikeDiveShardLife = 0.9;

/// Aparado no pouso: fica tonto ali mesmo, mais tempo, com golpe crítico.
const double strikeParryExposed = 4.5;

/// Leque em Largura (Ato I): rajadas de estilhaços que se dividem em cada
/// ilha pela árvore da BFS. Quando cada rajada sai (depois da liberação) e
/// quanto um estilhaço leva de uma ilha à seguinte.
const List<double> strikeVolleyStarts = [0.4, 2.4, 4.2];
const double strikeVolleyHop = 0.6;
const double strikeVolleyArc = 55;

/// Mergulho em Profundidade (Ato II): o máximo de mergulhos da volta da
/// DFS.
const int strikeDiveMaxMoves = 10;

/// Bombardeio de Custo (Ato III): tempestades novas e uma bomba por ilha,
/// caindo no instante [strikeBarrageLead] + custo × [strikeBarrageUnit]
/// (o Dijkstra a partir da ilha dele). Cada bomba voa [strikeBombFlight]
/// segundos num arco de [strikeBombArc] px.
const int strikeBarrageStorms = 3;
const double strikeBarrageLead = 1.0;
const double strikeBarrageUnit = 0.5;
const double strikeBombFlight = 1.0;
const double strikeBombArc = 220;

/// Mergulho Final (Ato III, uma vez, com a vida em [finalDiveHp] ou
/// menos): mergulhos teleguiados na ilha do player. Aparar um deles dá a
/// janela longa e crítica.
const int finalDiveHp = 6;
const int strikeFinalDives = 5;
const double strikeFinalCrouch = 0.55;
const double strikeFinalExposed = 7;

/// Cartão com o nome do boss antes do Ato I; faixa explicando a busca;
/// quanto tempo o caminho certo fica na tela depois de um erro; cartão da
/// vitória.
const double cartographerBossCardDuration = 2.0;
const double cartographerSearchBanner = 2.2;
const double cartographerLessonHold = 1.8;
const double cartographerVictoryCardDuration = 4.0;

/// Rota perfeita: achar o Cartógrafo sem sair da rota e com pelo menos
/// esta fração do tempo sobrando deixa a janela exposta maior e o próximo
/// golpe crítico.
const double perfectRouteTimeFraction = 0.3;
const double perfectRouteBonusSeconds = 2.0;
const int criticalMultiplier = 2;
