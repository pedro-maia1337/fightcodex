// Os três atos da luta contra o Cartógrafo. Cada ato ensina um pedaço da
// aula de grafos do Silvio e liga as mecânicas que vão com ele.

library;

import '../graph/graph_search.dart';

/// Os golpes que ele lança logo depois de fixar o mapa, antes da caçada.
/// Saem sorteados, sem repetir até todos do ato saírem (um golpe listado
/// duas vezes sai duas vezes por volta). Cada ato só tem
/// golpes da busca dele: o Traçado (em todos, com a busca do ato), a rota
/// da busca do ato e, nos Atos II e III, o Mergulho como pausa de reação.
enum CartographerAttack {
  /// A DFS roda a partir da ilha do player e a rota que a pilha achou leva
  /// até ele (`boss/cartographer_route.dart`).
  dfsRoute('ROTA EM PROFUNDIDADE'),

  /// O Dijkstra roda a partir da ilha do player sobre as tempestades e só a
  /// rota mais barata cabe no orçamento de custo.
  dijkstraRoute('ROTA DO MENOR CUSTO'),

  /// Mergulhos com alvo e tempo sorteados: reação (`StrikeKind.dive`).
  dive('MERGULHO'),

  /// O golpe-assinatura: um rio de tinta percorre o arquipélago na ordem
  /// da busca do ato e cada ilha explode quando ele chega
  /// (`StrikeKind.trace`).
  trace('TRACADO');

  const CartographerAttack(this.title);

  final String title;
}

class CartographerAct {
  const CartographerAct({
    required this.numeral,
    required this.name,
    required this.tagline,
    required this.search,
    required this.hpFloor,
    this.attacks = const [],
    this.directed = false,
    this.weighted = false,
    this.hideTop = false,
    this.crumble = false,
  });

  final String numeral;
  final String name;
  final String tagline;

  /// Busca que dá a ordem dos saltos do Cartógrafo na caçada.
  final SearchKind search;

  /// Vida em que o ato termina: dali para baixo a espada não fere até o
  /// próximo ato começar.
  final int hpFloor;

  /// Golpes do ato, um por rodada, antes da caçada.
  final List<CartographerAttack> attacks;

  /// Ato II: o vento deixa arestas de mão única (grafo direcionado) e
  /// empurra quem pula contra ele.
  final bool directed;

  /// Ato III: arestas com tempestade custam mais (grafo ponderado). Na
  /// caçada ele demora mais para chegar a quem custa mais.
  final bool weighted;

  /// Às vezes o topo da pilha aparece como `?` no HUD da caçada: quem
  /// acompanha a DFS sabe quem é. Desligado em todos os atos (uma ideia por
  /// ato); fica para quem quiser um modo difícil.
  final bool hideTop;

  /// Ilhas isoladas (grau 0) desmoronam sob o player. Desligado em todos os
  /// atos, pelo mesmo motivo.
  final bool crumble;

  String get label => '$numeral · $name';
}

const List<CartographerAct> cartographerActs = [
  CartographerAct(
    numeral: 'ATO I',
    name: 'VERTICES E ARESTAS',
    tagline: 'ele salta na ordem da fila · chegue antes dele',
    search: SearchKind.bfs,
    hpFloor: 64,
    attacks: [CartographerAttack.trace],
  ),
  CartographerAct(
    numeral: 'ATO II',
    name: 'MAO UNICA',
    tagline: 'a pilha acha um caminho · o vento manda',
    search: SearchKind.dfs,
    hpFloor: 32,
    attacks: [
      CartographerAttack.trace,
      CartographerAttack.dfsRoute,
      CartographerAttack.dive,
    ],
    directed: true,
  ),
  CartographerAct(
    numeral: 'ATO III',
    name: 'O PESO DO CAMINHO',
    tagline: 'nem o caminho mais curto e o mais barato',
    search: SearchKind.dijkstra,
    hpFloor: 0,
    // O ato do Dijkstra: o Traçado do menor custo e a rota do menor custo
    // saem duas vezes a cada volta do sorteio; o Mergulho, uma.
    attacks: [
      CartographerAttack.trace,
      CartographerAttack.dijkstraRoute,
      CartographerAttack.trace,
      CartographerAttack.dijkstraRoute,
      CartographerAttack.dive,
    ],
    weighted: true,
  ),
];

/// Cinemática de começo de ato, de derrota e de vitória.
const double cartographerActCinematicDuration = 2.8;
const double cartographerCinematicZoom = 0.8;

/// Quanto ele cresce (forma gigante, com aura) no cartão de cada ato.
const double actGrandeur = 0.35;

/// Vento (Ato II): empurrão de quem pula contra a mão da aresta.
const double windGustSpeedX = 260;
const double windGustSpeedY = 160;

// ---------------------------------------------------------------------------
// Caçada (boss/cartographer_hunt.dart)
// ---------------------------------------------------------------------------

/// Ele começa a caçada numa ilha a [huntStartMinHops]..[huntStartMaxHops]
/// saltos do player e salta [huntBaseHops] vezes (mais uma por rodada do
/// ato e por ato, até [huntMaxHops]).
const int huntStartMinHops = 2;
const int huntStartMaxHops = 3;
const int huntBaseHops = 5;
const int huntMaxHops = 9;

/// Antes do primeiro salto: na primeira caçada de cada busca, a faixa
/// explicando a estrutura; nas outras, só a marca de onde ele começa.
const double huntIntro = 2.0;
const double huntIntroShort = 1.0;

/// Em cada ilha: a janela da emboscada (a espada o pega, contando do
/// começo do reaparecer), o tempo sumido entre uma ilha e a próxima (cai a
/// cada rodada, com piso) e, no Ato III, quanto cada ponto de custo a mais
/// soma a esse tempo.
const double huntAmbushWindow = 0.6;
const double huntTravel = 0.5;
const double huntTravelStep = 0.04;
const double huntTravelMin = 0.22;
const double huntCostUnit = 0.4;

/// Ele corta com o compasso quem está na ilha dele (ou a esta distância em
/// x); o corte pega quem está até [huntSlashHeight] acima do chão e de
/// [huntSlashBack] atrás dele a [huntSlashReach] na frente (medidas do
/// boss em 1,15×; pular por cima continua desviando).
const double huntSlashRange = 124;
const double huntSlashReach = 114;
const double huntSlashBack = 27;
const double huntSlashHeight = 66;
const int huntSlashDamage = 1;

/// Conjura uma gota de tinta mirando o player numa ilha sim, noutra não
/// (quando não corta).
const int huntCastEvery = 2;

/// Ato II: de quantos em quantos saltos o topo da pilha vira `?`.
const int huntHideTopEvery = 3;

/// Emboscada: janela exposta, mais [huntCleanBonus] se o player não levou
/// dano na caçada. O primeiro golpe é sempre crítico. Como toda janela
/// exposta, ela fecha depois de `cartographerMaxHitsPerStun` golpes.
const double huntAmbushExposed = 5.0;
const double huntCleanBonus = 2.0;

/// Tempestades: peso de uma aresta com tempestade, quantas além das do
/// caminho de menos saltos.
const int stormWeight = 3;
const int stormExtraEdges = 2;

/// Ilhas isoladas: tempo isolada sob o player até ceder, e quanto tempo
/// ficam sem chão.
const double crumbleDelay = 1.2;
const double crumbleDuration = 1.6;

// ---------------------------------------------------------------------------
// Golpes de rota (boss/cartographer_route.dart)
// ---------------------------------------------------------------------------

/// Um passo da busca na tela (um vértice saindo da pilha/heap), a faixa que
/// explica a estrutura e a pausa com a rota achada antes de correr. A
/// faixa só sai na primeira rota de cada busca; nas outras a busca anda
/// mais rápido e a pausa é mais curta.
const double routeSearchStep = 0.42;
const double routeSearchStepFast = 0.26;
const double routeSearchBanner = 2.2;
const double routeSearchLeadShort = 0.4;
const double routePathHold = 1.6;
const double routePathHoldShort = 1.0;

/// Distância (em saltos) da ilha dele à do player: começa em 2 e cresce a
/// cada duas rodadas até o máximo.
const int routeMinTargetDistance = 2;
const int routeMaxTargetDistance = 4;

/// Tempo da corrida: uma folga fixa mais um tempo por salto da rota, que
/// cai a cada rodada (com piso). Sair da rota a refaz e custa
/// [routeDetourPenalty].
const double routeChaseLead = 4;
const double routeChasePerHop = 2.6;
const double routeChasePerHopStep = 0.12;
const double routeChasePerHopMin = 1.7;
const double routeDetourPenalty = 1.5;

/// Alcançado: janela exposta. Rota perfeita (sem sair dela e com pelo
/// menos [routePerfectTimeFraction] do tempo sobrando): +[routePerfectBonus]
/// s e golpe crítico.
const double routeExposed = 5.0;
const double routePerfectTimeFraction = 0.3;
const double routePerfectBonus = 2.0;

/// Falhou: a rota que faltava pisca este tempo antes de ele lançar a
/// rajada.
const double routeLessonHold = 1.8;

/// DFS — "qual sai da pilha?": tempo para pular, quantas perguntas por
/// busca e quanto cada acerto soma à janela exposta.
const double anticipateWindow = 4.0;
const int anticipateMaxPrompts = 2;
const double anticipateBonusSeconds = 1.0;

/// DFS — cometas de tinta descem a rota, da ilha dele até o player.
const double inkCometInterval = 3.0;
const double inkCometSpeed = 230;

/// Dijkstra — orçamento de custo: o custo da rota mais barata mais
/// [routeCostSlack]. Cada salto gasta o peso da aresta; se o que já foi
/// gasto mais o caminho mais barato dali não cabe, ele escapa.
const int routeCostSlack = 1;

// ---------------------------------------------------------------------------
// Feitiços (boss/cartographer_strikes.dart)
// ---------------------------------------------------------------------------

/// Telegrafia: quanto tempo o mapa mostra por onde o golpe vai passar (na
/// primeira vez de cada golpe, com o cartão da regra; depois, mais curto).
const double strikeGaze = 2.2;
const double strikeGazeShort = 1.3;

/// Quanto tempo da telegrafia mostra o mapa inteiro antes de a câmera
/// voltar a seguir o player (com zoom [strikeCameraZoom], puxando
/// [strikeCameraLean] para o boss).
const double strikeMapView = 1.0;
const double strikeCameraZoom = 0.85;

/// Zoom do Traçado: mais aberto, para o rio correndo pelo mapa aparecer.
const double traceCameraZoom = 0.68;
const double strikeCameraLean = 0.35;

const int strikeDamage = 1;

/// Depois de um feitiço ele cai exausto e fica exposto por pouco tempo.
/// Quem passou pelo feitiço sem levar dano ganha o golpe crítico.
const double strikeExposedDuration = 3.6;

/// Mergulho: quanto dura o salto, a altura do arco, o contato no ar e o
/// pouso — a brecha em que a espada o apara. No pouso saem
/// [strikeDiveShards] estilhaços rasantes para cada lado.
const double strikeDiveCrouch = 0.35;
const double strikeDiveFlight = 0.55;
const double strikeDiveArc = 114;
const double strikeDiveContact = 48;
const double strikeDiveHold = 0.45;
const double strikeDiveImpactRadius = 50;
const int strikeDiveShards = 2;
const double strikeDiveShardSpeed = 260;
const double strikeDiveShardLife = 0.9;

/// Mergulho (Atos II e III): [strikeDiveBaseCount] + o ato mergulhos. Cada
/// um mira a ilha do player (chance [strikeDiveOnPlayer]) ou uma vizinha
/// dela, com o tempo de mira sorteado (no Ato III, mais curto) e uma pausa
/// sorteada antes. Aparar um pouso deixa ele tonto
/// ([strikeParryExposed] s, crítico).
const int strikeDiveBaseCount = 3;
const double strikeDiveOnPlayer = 0.6;
const double strikeDiveAimMin = 0.25;
const double strikeDiveAimMax = 0.7;
const double strikeDiveAimMinLate = 0.2;
const double strikeDiveAimMaxLate = 0.5;
const double strikeDivePauseMin = 0.15;
const double strikeDivePauseMax = 0.9;
const double strikeParryExposed = 4.5;

/// Traçado (todos os atos): um rio de tinta sai da ilha dele e percorre a
/// árvore da busca do ato. A ilha v explode em [traceLead] + chave(v) ×
/// unidade, onde a chave é a camada na BFS ([traceBfsUnit] por camada, as
/// ilhas de uma camada juntas), a ordem de visita na DFS ([traceDfsUnit]
/// por ilha, uma de cada vez, fundo antes de largo) e o custo acumulado no
/// Dijkstra ([traceCostUnit] por ponto: a tempestade atrasa o rio). Ilhas
/// que explodiriam depois de [traceMaxSpan] ficam de fora.
const double traceLead = 1.2;
const double traceBfsUnit = 1.0;
const double traceDfsUnit = 0.7;
const double traceCostUnit = 0.55;
const double traceMaxSpan = 7.0;

/// O rio leva pelo menos [traceMinFlow] s numa aresta (é o aviso: a ilha
/// fica vermelha enquanto ele corre até ela) e no máximo [traceMaxFlow].
const double traceMinFlow = 0.75;
const double traceMaxFlow = 1.2;

/// Na liberação, a ilha dele leva o baque: quem ficou nela leva dano e é
/// empurrado. Ela fica segura depois.
const double traceSourceKnockX = 320;
const double traceSourceKnockY = 300;

/// No Dijkstra do Traçado, tempestades em [traceStorms] arestas ao acaso
/// (para a ordem do custo não ser a das camadas).
const int traceStorms = 4;

/// O tamanho a mais com que ele é desenhado enquanto conjura o Traçado (a
/// "forma gigante", feita só por escala) e quanto ele sobe.
const double traceGrandeur = 0.45;
const double traceRise = 60;

/// Efeitos de cada explosão do rio (escala dos clipes).
const double traceGeyserScale = 2.4;
const double traceRingScale = 2.6;

/// Cartão com o nome do boss antes do Ato I; cartão da vitória.
const double cartographerBossCardDuration = 2.0;
const double cartographerVictoryCardDuration = 4.0;

/// Golpe crítico: dano multiplicado.
const int criticalMultiplier = 2;
