// A luta contra o Cartógrafo Perdido em três atos. Cada rodada: deriva,
// golpe do ato, mapeamento (BFS, DFS ou Dijkstra), perseguição pelo
// caminho certo e a janela em que ele fica exposto.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/graph/dijkstra.dart';
import '../../../shared/player/player.dart';
import '../audio/grafos_audio.dart';
import '../config/grafos_layout_config.dart';
import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';
import '../graph/archipelago_graph.dart';
import '../graph/graph_search.dart';
import '../hazards/degree_stain.dart';
import '../hazards/ink_shard.dart';
import '../hazards/storm_bolt.dart';
import '../hazards/wind_streaks.dart';
import '../hud/grafos_hud.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';
import 'cartographer_strikes.dart';
import 'ink_orb.dart';

enum CartographerStage {
  cinematic,
  drift,
  freezing,
  strike,
  search,
  pathHold,
  chase,
  exposed,
  escape,
  defeated,
  victory,
}

/// O que vem depois da janela exposta.
enum _AfterExposed { escape, search }

/// A luta tem três atos ([cartographerActs]); a vida do Cartógrafo tem um
/// piso por ato e, quando chega nele, o mapa se redesenha e começa o
/// próximo ato (com cinemática, trilha nova e regras novas no grafo).
///
/// Cada rodada:
///
/// 1. **Deriva** — as ilhas orbitam (o grafo muda a cada instante) e o
///    Cartógrafo atira tinta. No Ato I ele também marca a ilha de maior
///    grau, que dispara um estilhaço por aresta (Mancha de Grau).
/// 2. **Golpe** — ele fixa o mapa e lança o golpe do ato
///    ([CartographerStrikes]): o Leque em Largura (BFS), o Mergulho em
///    Profundidade (DFS) ou o Bombardeio de Custo (Dijkstra). Depois ele
///    mergulha e fica exposto um pouco; aparar o mergulho dá o crítico.
/// 3. **Mapeamento** — ele vai para uma ilha longe do player e roda a busca
///    do ato a partir da ilha do player, passo a passo na tela. No Ato II,
///    às vezes para e pergunta quem sai da pilha.
/// 4. **Perseguição** — a busca vira uma **rota** numerada da ilha do
///    player até a dele (1 é o próximo salto). Seguir a rota leva até ele;
///    sair dela faz a busca refazer a rota a partir da ilha nova, e isso
///    custa tempo. Nos Atos I e II cometas de tinta vêm pela rota.
/// 5. **Exposto** — encontrado, ele perde o escudo e apanha da espada.
///
/// No Ato III, com a vida baixa, ele ainda lança o Mergulho Final.
class CartographerDirector extends Component {
  CartographerDirector({
    required this.world,
    required this.layout,
    required this.archipelago,
    required this.islands,
    required this.presentation,
    required this.boss,
    required this.player,
    required this.hud,
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.mood,
    required this.time,
    required this.wind,
    required this.audio,
    required this.clips,
    required this.beacon,
    required this.chaseTag,
    required this.onVictory,
    required this.onRestart,
    this.onIslandCollapsed,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final World world;
  final GrafosLayoutConfig layout;
  final Archipelago archipelago;
  final List<GraphIsland> islands;
  final GraphPresentation presentation;
  final CartographerBoss boss;
  final Player player;
  final GrafosHud hud;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;

  /// Escurece só o céu, mais a cada ato.
  final ArenaDim mood;
  final CinematicTime time;
  final WindStreaks wind;
  final GrafosAudio audio;
  final GrafosClips clips;
  final TargetBeacon beacon;
  final ChaseTag chaseTag;
  final void Function() onVictory;

  /// Põe o player de volta na ilha principal depois de uma derrota.
  final void Function() onRestart;

  /// Uma ilha isolada cedeu sob o player (o jogo troca o checkpoint).
  final void Function(int island)? onIslandCollapsed;

  final math.Random _random;

  late final CartographerStrikes strikes = CartographerStrikes(
    world: world,
    layout: layout,
    archipelago: archipelago,
    islands: islands,
    presentation: presentation,
    boss: boss,
    player: player,
    overlay: overlay,
    dim: dim,
    time: time,
    cameraDirector: cameraDirector,
    audio: audio,
    clips: clips,
    beacon: beacon,
    hurt: _hurtPlayer,
    announce: hud.announce,
    random: _random,
  )..onFinished = _onStrikeFinished;

  CartographerStage _stage = CartographerStage.cinematic;
  CartographerStage get stage => _stage;

  double _timer = 0;
  double _inkTimer = inkOrbInterval;
  bool _started = false;

  int _act = 0;
  int get actIndex => _act;
  CartographerAct get act => cartographerActs[_act];

  /// Rodadas desde o começo da luta (dificuldade) e dentro do ato.
  int _round = 0;
  int get round => _round;
  int _roundInAct = 0;

  int hp = cartographerMaxHp;
  bool get isDefeated => hp <= 0;
  double get hpFraction => hp / cartographerMaxHp;
  bool get actBroken => hp <= act.hpFloor;

  /// Marcas da barra de vida: o piso de cada ato.
  List<double> get thresholds => [
    for (final a in cartographerActs)
      if (a.hpFloor > 0) a.hpFloor / cartographerMaxHp,
  ];

  /// O HUD some nas cinemáticas grandes (atos, derrota, vitória); na busca
  /// e nos golpes ele fica, porque é ele que explica a estrutura.
  bool get hudHidden =>
      _stage == CartographerStage.cinematic ||
      _stage == CartographerStage.defeated ||
      (_stage == CartographerStage.victory && overlay.isActive) ||
      (strikes.kind == StrikeKind.finalDive && overlay.isActive);

  double _exposedTotal = cartographerExposedDuration;
  double get exposedFraction => _stage == CartographerStage.exposed
      ? (_timer / _exposedTotal).clamp(0.0, 1.0)
      : 0;
  _AfterExposed _afterExposed = _AfterExposed.escape;

  SearchKind get kind => act.search;

  SearchTrace? _trace;
  SearchTrace? get trace => _trace;
  int _stepIndex = 0;

  /// Caminho que a busca achou, da ilha do player até a do Cartógrafo.
  List<int> _route = const [];
  List<int> get route => _route;

  /// Ilha do Cartógrafo na rodada atual.
  int? _target;
  int? get target => _target;

  /// Ilha sobre a qual ele está (para a sombra).
  int get bossIsland => _stage == CartographerStage.strike
      ? strikes.bossIsland ?? _bossIsland
      : _bossIsland;
  int _bossIsland = 0;

  /// Alvo da perseguição, para a seta fora da tela (null fora dela).
  int? get chaseTarget =>
      _stage == CartographerStage.chase ? _target : strikes.finalTarget;

  /// Saltos dados na perseguição, quantas vezes o player saiu da rota e o
  /// tempo total dela.
  int _hops = 0;
  int get hops => _hops;
  int _detours = 0;
  int get detours => _detours;
  double _chaseTotal = 1;

  /// Rota da perseguição: o que falta, da ilha do player até a dele.
  List<int> get chaseRoute => presentation.path;

  /// Bônus de janela exposta ganho nesta rodada (antecipação).
  double _bonus = 0;
  double get bonus => _bonus;

  /// Rota perfeita: o próximo golpe é crítico.
  bool _critical = false;
  bool get critical => _critical;

  // Antecipe a pilha.
  int _promptsLeft = 0;
  int? _promptAnswer;
  int? get promptAnswer => _promptAnswer;
  double _promptTimer = 0;
  bool get isPrompting => _promptAnswer != null;

  /// Faixa explicando a busca no começo dela.
  double _searchBanner = 0;

  /// Primeira cinemática: o nome do boss antes do cartão do Ato I.
  bool _bossCard = false;

  bool _finalDiveDone = false;
  bool get finalDiveDone => _finalDiveDone;

  // Perigos.
  final List<InkOrb> _orbs = [];
  final List<DegreeStain> _stains = [];
  final List<StormBolt> _bolts = [];

  /// Estilhaços da Mancha de Grau no ar.
  final List<InkShard> _stainShards = [];
  Iterable<InkShard> get stainShards => _stainShards;
  double _stainTimer = 0;
  bool _stainDone = false;
  double _boltTimer = 0;
  double _cometTimer = 0;
  bool _gustArmed = true;

  /// Quantas vezes o vento empurrou o player de volta.
  int gusts = 0;
  final Map<int, double> _isolatedUnderPlayer = {};

  /// Final épico: as ilhas acendem em ondas a partir da ilha dele.
  final List<(double, int)> _victoryWave = [];
  double _victoryClock = 0;

  Iterable<DegreeStain> get stains => _stains;
  Iterable<StormBolt> get bolts => _bolts;

  String get actLabel => switch (_stage) {
    CartographerStage.cinematic => act.label,
    CartographerStage.victory => 'MAPA COMPLETO',
    CartographerStage.defeated => 'PERDIDO',
    CartographerStage.drift ||
    CartographerStage.freezing => '${act.numeral} · DERIVA',
    CartographerStage.strike =>
      '${act.numeral} · ${strikes.kind?.title ?? 'GOLPE'}',
    CartographerStage.chase => '${act.numeral} · PERSEGUICAO',
    _ => '${act.numeral} · ${kind.label}',
  };

  /// Os saltos contam só na perseguição, a partir de onde o player está
  /// quando ela começa.
  bool get _countingHops => _stage == CartographerStage.chase;

  /// Vértice em que o player está (ou a última ilha em que pousou).
  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  @override
  Future<void> onLoad() async {
    await add(strikes);
  }

  // ---------------------------------------------------------------------------
  // Atos
  // ---------------------------------------------------------------------------

  void _beginAct(int index) {
    _act = index;
    _roundInAct = 0;
    _clearHazards();
    strikes.abort();
    _resetBoard();
    _setWind(act.directed ? true : null);
    archipelago.targetSpeed = 1;
    hud.strip.clear();
    mood.target = grafosMoodByAct[index.clamp(0, grafosMoodByAct.length - 1)];
    audio.act(index);

    _stage = CartographerStage.cinematic;
    _timer = cartographerActCinematicDuration;
    _bossIsland = 0;
    boss
      ..cancelAttack()
      ..teleportTo(_centerHover())
      ..show(CartographerPose.hovering);
    _bossCard = index == 0 && _round == 0;
    if (_bossCard) _timer += cartographerBossCardDuration;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = _bossCard ? cartographerName : act.label
      ..caption = _bossCard ? 'so e alcancado por caminhos minimos' : act.tagline
      ..flash(searchColorOf(kind), alpha: 0.3 + 0.12 * index, duration: 0.6);
    dim.target = 0.6;
    time.hitStop(0.08);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: boss.bodyCenter, zoom: cartographerCinematicZoom)
      ..shake(amplitude: 2.0 + 2 * index, duration: 1.2)
      ..kickZoom(amount: 0.05, duration: 0.6);
    world.add(
      clips.make(
        GrafosClip.ring,
        islands[0].position,
        scale: 4,
        priority: grafosPriorityHazards,
      ),
    );
  }

  void _endCinematic() {
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    cameraDirector.releaseFrame();
    _enterDrift();
  }

  /// Fim do ato: o próximo começa (com 1 de vida de volta ao player).
  void _advanceAct() {
    if (_act + 1 >= cartographerActs.length) {
      _enterVictory();
      return;
    }
    player.hp = math.min(playerMaxHp, player.hp + 1);
    _beginAct(_act + 1);
  }

  void _setWind(bool? clockwise) {
    final rule = clockwise == null
        ? null
        : WindRule(
            centerX: layout.orbitCenter.x,
            centerY: layout.orbitCenter.y,
            clockwise: clockwise,
          );
    archipelago.wind = rule;
    wind.wind = rule;
  }

  /// Limpa tudo o que uma rodada deixa no mapa.
  void _resetBoard() {
    presentation
      ..clearSearch()
      ..clearStorms()
      ..clearStrike()
      ..target = null
      ..stained = null;
    if (archipelago.blocked.isNotEmpty) {
      archipelago.blocked.clear();
      archipelago.rebuildGraph();
    }
    beacon.island = null;
    chaseTag.next = null;
  }

  // ---------------------------------------------------------------------------
  // Estágios da rodada
  // ---------------------------------------------------------------------------

  void _enterDrift() {
    _stage = CartographerStage.drift;
    _timer = cartographerDriftDuration;
    _inkTimer = inkOrbInterval * 0.6;
    _stainTimer = degreeStainDelay;
    _stainDone = !act.degreeStain;
    archipelago.targetSpeed = math.min(
      cartographerOrbitSpeedMax,
      1 + _round * cartographerOrbitSpeedStep,
    );
    _resetBoard();
    if (act.directed) _setWind(_roundInAct.isEven);
    hud.strip
      ..clear()
      ..hint = switch (act) {
        CartographerAct(directed: true) =>
          'o vento gira · setas sao arestas de mao unica',
        CartographerAct(weighted: true) =>
          'ilhas isoladas (grau 0) cedem sob seus pes',
        _ => 'o arquipelago se move · as arestas mudam',
      };
    _bossIsland = 0;
    boss
      ..teleportTo(_centerHover())
      ..show(CartographerPose.hovering);
    cameraDirector.releaseFrame();
  }

  void _enterFreezing() {
    _stage = CartographerStage.freezing;
    archipelago.targetSpeed = 0;
    boss.cancelAttack();
    audio.mapFreeze();
    hud.strip.hint = 'o Cartografo fixa o mapa';
  }

  /// Desligado nos testes que olham só a busca e a perseguição.
  bool strikesEnabled = true;

  /// Mapa parado: o golpe do ato (ou a Mergulho Final) e depois a busca.
  void _afterFreeze() {
    if (!strikesEnabled) {
      _enterSearch();
      return;
    }
    if (act.weighted && hp <= finalDiveHp && !_finalDiveDone) {
      _finalDiveDone = true;
      if (_beginStrike(StrikeKind.finalDive)) return;
    }
    // Golpe nas rodadas pares do ato; nas ímpares, direto para a busca.
    final strike = act.strike;
    if (strike != null && _roundInAct.isEven && _beginStrike(strike)) return;
    _enterSearch();
  }

  StrikeKind? _activeStrike;

  bool _beginStrike(StrikeKind kind) {
    if (!strikes.begin(kind, bossIsland: _bossIsland)) return false;
    _activeStrike = kind;
    _stage = CartographerStage.strike;
    hud.strip
      ..clear()
      ..hint = kind.caption;
    return true;
  }

  void _onStrikeFinished(StrikeResult? result) {
    if (_stage != CartographerStage.strike) return;
    final finalDive = _activeStrike == StrikeKind.finalDive;
    _activeStrike = null;
    if (result == null) {
      _enterEscape(fire: true);
      return;
    }
    _expose(
      island: result.island,
      seconds: result.exposed,
      critical: result.critical,
      then: finalDive ? _AfterExposed.escape : _AfterExposed.search,
      message: result.parried
          ? 'APARADO! GOLPE CRITICO'
          : result.critical
          ? 'SEM DANO! GOLPE CRITICO'
          : 'ELE CAIU EXAUSTO · ATAQUE!',
    );
  }

  void _enterSearch() {
    final graph = archipelago.graph;
    final source = playerVertex;
    final distances = graph.distancesFrom(source);
    final reachable = distances.values.fold(0, math.max);
    if (reachable == 0) {
      // O player está numa ilha da qual não sai aresta: não há caminho, o
      // mapa volta a girar até o grafo se ligar de novo.
      hud.announce('nenhum caminho · o mapa gira');
      _round--;
      _roundInAct--;
      _enterEscape(fire: false);
      return;
    }

    final target = _pickTarget(source, distances);
    _target = target;
    if (act.weighted) {
      presentation
        ..storms.addAll(_stormsFor(source, target))
        ..showWeights = true;
    }
    _hops = 0;
    _bonus = 0;
    _critical = false;
    boss.critical = false;
    _promptsLeft = act.anticipate ? anticipateMaxPrompts : 0;
    final trace = runSearch(
      graph,
      kind,
      source,
      goal: target,
      weightOf: presentation.weightOf,
    );
    _trace = trace;
    _route = trace.pathTo(target);
    _stepIndex = 0;

    presentation
      ..clearSearch()
      ..kind = kind
      ..target = target
      ..playerVertex = source;
    hud.strip
      ..clear()
      ..kind = kind
      ..hint = switch (kind) {
        SearchKind.bfs => 'BFS: visita por camadas, usando uma FILA',
        SearchKind.dfs => 'DFS: mergulha fundo, usando uma PILHA',
        SearchKind.dijkstra =>
          'DIJKSTRA: tira sempre o menor custo do HEAP',
      };
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.banner
      ..title = switch (kind) {
        SearchKind.bfs => 'BUSCA EM LARGURA',
        SearchKind.dfs => 'BUSCA EM PROFUNDIDADE',
        SearchKind.dijkstra => 'DIJKSTRA',
      }
      ..caption = switch (kind) {
        SearchKind.bfs =>
          'FILA: o primeiro que entra e o primeiro que sai',
        SearchKind.dfs => 'PILHA: o ultimo que entra e o primeiro que sai',
        SearchKind.dijkstra =>
          'HEAP: sai sempre quem tem o menor custo acumulado',
      };
    _searchBanner = cartographerSearchBanner;
    audio.announce();

    _blinkTo(target);
    beacon
      ..island = target
      ..color = grafosVertexTarget;
    _stage = CartographerStage.search;
    _timer = cartographerSearchStep + cartographerSearchBanner * 0.5;
    cameraDirector.frame(
      focus: Vector2(layout.orbitCenter.x, layout.orbitCenter.y - 60),
      zoom: grafosSearchZoom,
    );
  }

  /// Um vértice longe do player: a distância desejada cresce com o ato e
  /// as rodadas. Na DFS, prefere alvos em que o caminho da DFS é mais longo
  /// que o mínimo; no Dijkstra, alvos em que o caminho mais barato não é o
  /// de menos saltos — para a diferença aparecer.
  int _pickTarget(int source, Map<int, int> distances) {
    final eccentricity = distances.values.fold(0, math.max);
    final desired = math.min(
      cartographerMaxTargetDistance,
      cartographerMinTargetDistance + (_act + _roundInAct) ~/ 2,
    );
    final wanted = math.min(desired, eccentricity);
    var candidates = [
      for (final MapEntry(key: v, value: d) in distances.entries)
        if (d == wanted) v,
    ];
    final floor = math.min(cartographerMinTargetDistance, wanted);
    if (kind == SearchKind.dfs) {
      var best = 0;
      final longer = <int>[];
      for (final MapEntry(key: v, value: d) in distances.entries) {
        if (d < floor || d > wanted) continue;
        final dfsHops =
            runSearch(
              archipelago.graph,
              SearchKind.dfs,
              source,
              goal: v,
            ).pathTo(v).length -
            1;
        if (dfsHops <= d) continue;
        if (d > best) {
          best = d;
          longer.clear();
        }
        if (d == best) longer.add(v);
      }
      if (longer.isNotEmpty) candidates = longer;
    } else if (kind == SearchKind.dijkstra) {
      final detour = [
        for (final MapEntry(key: v, value: d) in distances.entries)
          if (d >= floor && d <= wanted && _stormsChangeRoute(source, v)) v,
      ];
      if (detour.isNotEmpty) {
        final far = detour.map((v) => distances[v]!).reduce(math.max);
        candidates = [
          for (final v in detour)
            if (distances[v] == far) v,
        ];
      }
    }
    return candidates[_random.nextInt(candidates.length)];
  }

  /// Tempestades da rodada: todas as arestas de um caminho de menos saltos
  /// (para ele deixar de ser o mais barato) e mais algumas ao acaso.
  Map<Edge, int> _stormsFor(int source, int target) {
    final graph = archipelago.graph;
    final hopsPath = graph.shortestPath(source, target);
    final storms = <Edge, int>{
      for (var i = 0; i + 1 < hopsPath.length; i++)
        edgeOf(hopsPath[i], hopsPath[i + 1]): stormWeight,
    };
    final others = [
      for (final e in graph.edges)
        if (!storms.containsKey(e)) e,
    ]..shuffle(_random);
    for (final e in others.take(stormExtraEdges)) {
      storms[e] = stormWeight;
    }
    return storms;
  }

  /// Com as tempestades em cima do caminho de menos saltos, existe outro
  /// mais barato?
  bool _stormsChangeRoute(int source, int target) {
    final graph = archipelago.graph;
    final hopsPath = graph.shortestPath(source, target);
    final stormy = {
      for (var i = 0; i + 1 < hopsPath.length; i++)
        edgeOf(hopsPath[i], hopsPath[i + 1]),
    };
    int weight(Edge e) => stormy.contains(e) ? stormWeight : 1;
    final cheapest = dijkstra(graph.weighted(weight), source, target: target)
        .distanceTo(target);
    return cheapest < (hopsPath.length - 1) * stormWeight;
  }

  /// Caminho mais barato (Ato III) ou com menos saltos de [from] até [to].
  List<int> _bestPath(int from, int to) {
    if (!act.weighted) return archipelago.graph.shortestPath(from, to);
    final graph = archipelago.graph.weighted(
      (e) => presentation.weightOf(e.$1, e.$2),
    );
    return dijkstra(graph, from, target: to).pathTo(to);
  }

  void _applySearchStep(SearchStep step) {
    final before = presentation.frontier;
    presentation
      ..visitOrder[step.vertex] = step.order
      ..depth[step.vertex] = step.depth
      ..current = step.vertex
      ..frontier = step.frontier.toSet();
    final cost = step.cost;
    if (cost != null) presentation.cost[step.vertex] = cost;
    final parent = step.parent;
    if (parent != null) {
      presentation
        ..treeEdges.add(edgeOf(parent, step.vertex))
        ..pulses.add(EdgePulse(parent, step.vertex));
    }
    // Os vizinhos que acabaram de entrar na fronteira também ganham luz.
    for (final next in step.frontier) {
      if (before.contains(next)) continue;
      if (archipelago.graph.hasEdge(step.vertex, next)) {
        presentation.pulses.add(EdgePulse(step.vertex, next));
      }
    }
    hud.strip
      ..frontier = step.frontier
      ..frontierCosts = step.frontierCosts
      ..visited = [...hud.strip.visited, step.vertex];
    audio.searchStep(step.depth);
  }

  /// Antecipe a pilha: antes de tirar o próximo vértice, se ele e pelo
  /// menos mais um vértice da pilha estão a um salto do player, o
  /// Cartógrafo para e espera o player pular para quem sai primeiro.
  bool _maybePrompt() {
    if (_promptsLeft <= 0 || _stepIndex == 0) return false;
    final steps = _trace!.steps;
    if (_stepIndex >= steps.length) return false;
    final next = steps[_stepIndex].vertex;
    if (next == _target) return false;
    final standing = archipelago.standingIsland;
    if (standing == null || !player.isOnGround) return false;
    final graph = archipelago.graph;
    final frontier = steps[_stepIndex - 1].frontier;
    final choices = {
      for (final v in frontier)
        if (graph.hasEdge(standing, v)) v,
    };
    if (!choices.contains(next) || choices.length < 2) return false;

    _promptsLeft--;
    _promptAnswer = next;
    _promptTimer = anticipateWindow;
    presentation.prompt = choices;
    hud.strip
      ..hideNext = true
      ..hint = 'qual sai da ${kind.frontierLabel}? pule para ele';
    hud.announce('QUAL SAI PRIMEIRO?');
    audio.prompt();
    return true;
  }

  void _resolvePrompt(int? landed) {
    final answer = _promptAnswer;
    if (answer == null) return;
    _promptAnswer = null;
    presentation.prompt = {};
    hud.strip
      ..hideNext = false
      ..hint = 'DFS: mergulha fundo, usando uma PILHA';
    if (landed == answer) {
      _bonus += anticipateBonusSeconds;
      audio.anticipated(right: true);
      hud.announce('ACERTOU! +${anticipateBonusSeconds.toInt()}s EXPOSTO');
      world.add(CombatFlash.hit(islands[answer].bodyCenter.clone()));
    } else {
      audio.anticipated(right: false);
      hud.announce(
        landed == null
            ? 'ERA ${_label(answer)} · o topo sai primeiro'
            : 'ERRADO · era ${_label(answer)}, o topo',
      );
    }
    // A busca segue na hora com o vértice que saiu.
    _timer = 0;
  }

  void _enterPathHold() {
    final path = _route;
    presentation
      ..path = path
      ..current = null;
    final length = path.length - 1;
    final source = _trace!.source;
    final minimum = archipelago.graph.distance(source, _target!) ?? length;
    hud.strip.hint = switch (kind) {
      SearchKind.bfs => 'BFS acha o caminho minimo: $length saltos',
      SearchKind.dfs when length > minimum =>
        'DFS achou um caminho de $length saltos... e o menor?',
      SearchKind.dfs => 'DFS achou um caminho de $length saltos',
      SearchKind.dijkstra => () {
        final cost = pathCost(path, presentation.weightOf);
        return length > minimum
            ? 'custo $cost em $length saltos: o de $minimum saltos custa mais'
            : 'Dijkstra: custo minimo $cost';
      }(),
    };
    _stage = CartographerStage.pathHold;
    _timer = cartographerPathHold;
  }

  /// Perseguição: a rota da busca, da ilha do player até a dele. Cada ilha
  /// da rota mostra o número do salto; seguir a rota leva até ele, e sair
  /// dela faz a busca refazer a rota de onde o player está.
  void _enterChase() {
    final target = _target!;
    _stage = CartographerStage.chase;
    _inkTimer = inkOrbInterval * 2;
    _cometTimer = inkCometInterval * 0.5;
    _boltTimer = lightningInterval * 0.5;
    _hops = 0;
    _detours = 0;

    final from = playerVertex;
    presentation
      ..trail.clear()
      ..trail.add(from)
      ..playerVertex = from
      ..pulses.clear();
    final route = _routeFrom(from);
    final perHop = math.max(
      cartographerChasePerHopMin,
      cartographerChasePerHop - _round * cartographerChasePerHopStep,
    );
    _timer = cartographerChaseLead + perHop * math.max(1, route.length - 1);
    _chaseTotal = _timer;
    if (route.isEmpty) {
      hud.announce(
        act.directed ? 'o vento nao leva ate ele' : 'nenhum caminho ate ele',
      );
      _enterEscape(fire: false);
      return;
    }
    if (route.length == 1) {
      _found();
      return;
    }
    _setRoute(route);

    hud.strip
      ..kind = null
      ..hint = switch (kind) {
        SearchKind.bfs => 'BFS: a rota com menos saltos · siga os numeros',
        SearchKind.dfs =>
          'DFS: a rota que a pilha achou · so a favor do vento',
        SearchKind.dijkstra =>
          'DIJKSTRA: a rota mais barata · tempestade custa $stormWeight',
      };
    beacon
      ..island = target
      ..color = grafosEdgePath;
    hud.announce('VA! SIGA A ROTA ATE ${_label(target)}');
    audio.go();
    overlay.flash(grafosEdgePath, alpha: 0.15, duration: 0.3);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: player.position, weight: 0, zoom: grafosChaseZoom);
  }

  /// A rota do ato a partir de [from]: BFS (menos saltos), DFS (o caminho
  /// que a pilha acha, a favor do vento) ou Dijkstra (menor custo).
  List<int> _routeFrom(int from) {
    final target = _target!;
    final graph = archipelago.graph;
    return switch (kind) {
      SearchKind.bfs => graph.shortestPath(from, target),
      SearchKind.dfs =>
        runSearch(graph, SearchKind.dfs, from, goal: target).pathTo(target),
      SearchKind.dijkstra => _bestPath(from, target),
    };
  }

  /// Mostra [route] (o que falta andar) no mapa, no HUD e na seta acima do
  /// player.
  void _setRoute(List<int> route, {bool rerouted = false}) {
    presentation
      ..path = route
      ..hopFrom = route.first
      ..nextHop = route.length > 1 ? route[1] : null;
    if (rerouted) presentation.rerouted = 0;
    hud.strip
      ..route = route
      ..walked = List.of(presentation.trail)
      ..routeNote = act.weighted
          ? 'custo ${pathCost(route, presentation.weightOf)}'
          : '';
    chaseTag.next = route.length > 1 ? route[1] : null;
  }

  /// O player saiu da rota (ou uma ponte dela caiu): a busca roda de novo
  /// a partir de [from], com uma luz correndo pela rota nova.
  void _reroute(int from, {required String reason, bool penalty = true}) {
    final route = _routeFrom(from);
    if (route.isEmpty) {
      presentation.lesson = const [];
      _fail(act.directed ? 'O VENTO NAO LEVA DAQUI ATE ELE' : 'SEM CAMINHO');
      return;
    }
    if (penalty) {
      _detours++;
      _timer -= cartographerDetourPenalty;
      chaseTag.alarm();
    }
    _setRoute(route, rerouted: true);
    for (var i = 0; i + 1 < route.length; i++) {
      presentation.pulses.add(EdgePulse(route[i], route[i + 1]));
    }
    audio.recalc();
    hud.announce(
      penalty
          ? '$reason · ${kind.label} REFEZ A ROTA  -${cartographerDetourPenalty.toStringAsFixed(1)}s'
          : '$reason · ${kind.label} REFEZ A ROTA',
    );
  }

  void _updateChaseGuides() {
    hud.strip.timeLeft = math.max(0, _timer);
    chaseTag.timeFraction = (_timer / _chaseTotal).clamp(0.0, 1.0);
  }

  void _found() {
    final perfect =
        _detours == 0 && _timer / _chaseTotal >= perfectRouteTimeFraction;
    _expose(
      island: _target!,
      seconds: cartographerExposedDuration +
          _bonus +
          (perfect ? perfectRouteBonusSeconds : 0),
      critical: perfect,
      then: _AfterExposed.escape,
      message: perfect
          ? 'ROTA PERFEITA! GOLPE CRITICO'
          : 'ENCONTRADO EM $_hops SALTOS!',
    );
    _clearOrbs();
    _clearBolts();
  }

  void _expose({
    required int island,
    required double seconds,
    required bool critical,
    required _AfterExposed then,
    required String message,
  }) {
    _stage = CartographerStage.exposed;
    _afterExposed = then;
    _critical = critical;
    boss.critical = critical;
    _exposedTotal = seconds;
    _timer = seconds;
    _bossIsland = island;
    final g = archipelago.geometry[island];
    boss
      ..cancelAttack()
      ..anchorPoint.setValues(g.x, g.groundY - 4)
      ..show(CartographerPose.exposed);
    hud.announce(message);
    hud.strip
      ..clearRoute()
      ..hint = 'ataque! ele perdeu o escudo';
    presentation
      ..clearGuide()
      ..path = const [];
    beacon.island = null;
    chaseTag.next = null;
    audio.found();
    overlay.flash(grafosEdgePath, alpha: critical ? 0.35 : 0.18, duration: 0.4);
    world.add(
      clips.make(GrafosClip.ring, Vector2(g.x, g.groundY), scale: 2.5, priority: grafosPriorityHazards),
    );
    cameraDirector
      ..releaseFrame()
      ..shake(amplitude: critical ? 8 : 5, duration: 0.3);
  }

  void _endExposed() {
    if (_afterExposed == _AfterExposed.search && !actBroken) {
      boss.show(CartographerPose.hovering);
      _enterSearch();
      return;
    }
    _enterEscape(fire: false);
  }

  /// O tempo acabou: a rota que faltava pisca antes de ele fugir.
  void _failWithLesson(int from, String reason) {
    final path = _routeFrom(from);
    presentation
      ..lesson = path
      ..path = const []
      ..clearGuide();
    if (path.length > 1) {
      final names = path.map(_label).join(' > ');
      hud.strip.hint = 'de ${_label(from)} faltava: $names';
    }
    _fail(reason);
  }

  void _fail(String reason) {
    hud.announce(reason);
    _enterEscape(fire: true);
  }

  void _enterEscape({required bool fire}) {
    _stage = CartographerStage.escape;
    _timer = cartographerRecoverDuration +
        (presentation.lesson.isEmpty ? 0 : cartographerLessonHold);
    _promptAnswer = null;
    presentation
      ..prompt = {}
      ..path = const []
      ..clearGuide();
    _critical = false;
    boss.critical = false;
    beacon.island = null;
    chaseTag.next = null;
    hud.strip
      ..clearRoute()
      ..hideNext = false;
    cameraDirector.releaseFrame();
    _clearBolts();
    if (!fire) {
      boss
        ..cancelAttack()
        ..show(CartographerPose.blinking);
      audio.teleport();
      return;
    }
    // Ele lança a rajada e só então some.
    boss.attack(
      onRelease: () {
        if (_stage != CartographerStage.escape) return;
        _fireBurst();
        audio.escape();
        boss.show(CartographerPose.blinking);
      },
    );
  }

  void _endEscape() {
    if (actBroken) {
      _advanceAct();
      return;
    }
    _round++;
    _roundInAct++;
    _enterDrift();
  }

  void _enterDefeated() {
    _stage = CartographerStage.defeated;
    _timer = cartographerDefeatDuration;
    strikes.abort();
    _clearHazards();
    _resetBoard();
    hud.strip
      ..clear()
      ..hint = 'o Cartografo redesenha o mapa';
    hud.announce('DERROTA');
    archipelago.targetSpeed = 0.5;
    boss
      ..cancelAttack()
      ..show(CartographerPose.hovering);
    audio.defeat();
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'DERROTA'
      ..caption = 'o Cartografo redesenha o mapa'
      ..flash(grafosHudDanger, alpha: 0.5, duration: 0.6);
    dim.target = 1;
    time
      ..hitStop(0.15)
      ..slowMotion(1.2, 0.3);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: player.position - Vector2(0, 30), zoom: 1.2)
      ..shake(amplitude: 8, duration: 0.5);
  }

  void _restart() {
    hp = cartographerMaxHp;
    _round = 0;
    _finalDiveDone = false;
    player.resetCombat();
    onRestart();
    for (final island in islands) {
      island.calm();
    }
    _beginAct(0);
  }

  void _enterVictory() {
    _stage = CartographerStage.victory;
    _timer = cartographerVictoryCardDuration;
    strikes.abort();
    _clearHazards();
    final target = _target ?? _bossIsland;
    _resetBoard();
    _setWind(null);
    hud.strip
      ..clear()
      ..hint = 'o Cartografo encontrou o caminho de casa';
    hud.announce('MAPA COMPLETO');
    archipelago.targetSpeed = 0.4;
    mood.target = 0;
    _target = target;
    boss
      ..cancelAttack()
      ..critical = false
      ..show(CartographerPose.defeated);
    _pinBossToTarget();
    audio.victory();
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'MAPA COMPLETO'
      ..caption = 'o Cartografo encontrou o caminho de casa'
      ..flash(grafosEdgePath, alpha: 0.6, duration: 1.2);
    time
      ..hitStop(0.25)
      ..slowMotion(2.2, 0.2);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: islands[target].position, zoom: grafosSearchZoom)
      ..shake(amplitude: 12, duration: 0.8)
      ..roll(0.05, duration: 0.6);
    // As ilhas acendem em ondas, da ilha dele para fora (uma BFS de luz).
    _victoryClock = 0;
    _victoryWave
      ..clear()
      ..addAll([
        for (final MapEntry(key: v, value: d)
            in archipelago.graph.distancesFrom(target).entries)
          (0.3 + d * 0.35, v),
      ]);
    presentation.kind = SearchKind.bfs;
    onVictory();
  }

  void _tickVictory(double dt) {
    _victoryClock += dt;
    final due = _victoryWave.where((e) => e.$1 <= _victoryClock).toList();
    for (final (_, v) in due) {
      presentation.visitOrder[v] = presentation.visitOrder.length;
      world.add(clips.make(GrafosClip.ring, islands[v].position, scale: 2, priority: grafosPriorityHazards));
      world.add(clips.make(GrafosClip.splash, islands[v].bodyCenter, scale: 1.6, priority: grafosPriorityHazards, opacity: 0.8));
    }
    _victoryWave.removeWhere((e) => e.$1 <= _victoryClock);
  }

  /// Derrotado, ele fica caído no chão da ilha dele e gira junto com ela.
  void _pinBossToTarget() {
    final target = _target;
    if (target == null) return;
    final g = archipelago.geometry[target];
    boss.pinTo(Vector2(g.x, g.groundY));
  }

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (!_started) {
      _started = true;
      _beginAct(0);
    }
    _orbs.removeWhere((o) => o.isRemoved);
    _stains.removeWhere((s) => s.isRemoved);
    _bolts.removeWhere((b) => b.isRemoved);
    _stainShards.removeWhere((w) => w.isDone);
    _checkOrbHits();
    _checkStains();
    _checkStainShards();
    _checkBolts();
    if (act.directed) _checkGust();
    if (act.crumble) _checkCrumble(dt);
    _updateAdjacency();
    if (_stage != CartographerStage.strike) {
      boss.faceTowards(player.position.x);
    }
    if (!_countingHops) {
      presentation.playerVertex = archipelago.standingIsland;
    }
    if (player.isOnGround) _gustArmed = true;
    if (_searchBanner > 0) {
      _searchBanner -= dt;
      if (_searchBanner <= 0 && _stage != CartographerStage.cinematic) {
        overlay
          ..letterbox = false
          ..title = ''
          ..caption = '';
      }
    }

    switch (_stage) {
      case CartographerStage.cinematic:
        _timer -= dt;
        if (_bossCard && _timer <= cartographerActCinematicDuration) {
          _bossCard = false;
          overlay
            ..title = act.label
            ..caption = act.tagline
            ..flash(searchColorOf(kind), alpha: 0.3, duration: 0.5);
          audio.announce();
        }
        if (_timer <= 0) _endCinematic();
      case CartographerStage.drift:
        _timer -= dt;
        _tickInk(dt, inkOrbInterval);
        _tickStain(dt);
        if (_timer <= 0) _enterFreezing();
      case CartographerStage.freezing:
        if (archipelago.speed == 0) _afterFreeze();
      case CartographerStage.strike:
        break;
      case CartographerStage.search:
        if (isPrompting) {
          _promptTimer -= dt;
          if (_promptTimer <= 0) _resolvePrompt(null);
          break;
        }
        _timer -= dt;
        if (_timer <= 0) {
          if (_maybePrompt()) break;
          final steps = _trace!.steps;
          if (_stepIndex < steps.length) {
            _applySearchStep(steps[_stepIndex++]);
            _timer = cartographerSearchStep;
          } else {
            _enterPathHold();
          }
        }
      case CartographerStage.pathHold:
        _timer -= dt;
        if (_timer <= 0) _enterChase();
      case CartographerStage.chase:
        _timer -= dt;
        if (act.inkComets) {
          _tickComets(dt);
        } else {
          _tickInk(dt, inkOrbInterval * 2);
        }
        if (act.lightning) _tickLightning(dt);
        _updateChaseGuides();
        _leanCamera();
        if (_stage == CartographerStage.chase && _timer <= 0) {
          _failWithLesson(playerVertex, 'TEMPO ESGOTADO');
        }
      case CartographerStage.exposed:
        _timer -= dt;
        if (_timer <= 0) _endExposed();
      case CartographerStage.escape:
        _timer -= dt;
        if (_timer <= 0) _endEscape();
      case CartographerStage.defeated:
        _timer -= dt;
        if (_timer <= 0) _restart();
      case CartographerStage.victory:
        _pinBossToTarget();
        _tickVictory(dt);
        if (_timer > 0) {
          _timer -= dt;
          if (_timer <= 0) {
            overlay
              ..letterbox = false
              ..title = ''
              ..caption = '';
            cameraDirector.releaseFrame();
          }
        }
    }
  }

  /// Na perseguição a câmera puxa para o lado do alvo, para ele não sumir.
  void _leanCamera() {
    final target = _target;
    if (target == null) return;
    final goal = islands[target].position;
    final focus = (player.position + goal)..scale(0.5);
    cameraDirector.frame(focus: focus, weight: 0.45, zoom: grafosChaseZoom);
  }

  /// O player pousou na ilha [index] (chamado pelo jogo).
  void onPlayerLanded(int index) {
    _gustArmed = true;
    if (_stage == CartographerStage.strike) return;
    if (_stage == CartographerStage.search && isPrompting) {
      if (presentation.prompt.contains(index)) _resolvePrompt(index);
      presentation.playerVertex = index;
      return;
    }
    if (!_countingHops) return;
    final trail = presentation.trail;
    if (trail.isNotEmpty && trail.last == index) return;
    _hops++;
    presentation
      ..trail.add(index)
      ..playerVertex = index;
    if (index == _target) {
      _found();
      return;
    }
    final route = presentation.path;
    final at = route.indexOf(index);
    if (at > 0) {
      // Seguiu a rota (ou pulou direto para uma ilha mais à frente nela).
      _setRoute(route.sublist(at));
      audio.routeStep();
      world.add(
        clips.make(
          GrafosClip.ring,
          islands[index].position,
          scale: 1.2,
          priority: grafosPriorityHazards,
          opacity: 0.7,
        ),
      );
      return;
    }
    _reroute(index, reason: 'FORA DA ROTA');
  }

  /// A espada encostou em algo.
  void onSwordContact(PositionComponent target) {
    if (target is InkOrb) {
      if (!target.isDangerous) return;
      world.add(CombatFlash.hit(target.position.clone()));
      audio.inkPop();
      target.pop();
      return;
    }
    if (target is InkShard) {
      if (target.isDone) return;
      world.add(CombatFlash.hit(target.position.clone()));
      audio.inkPop();
      target.pop();
      return;
    }
    if (_stage == CartographerStage.strike && strikes.trySword(target)) return;
    if (target is! CartographerBoss || isDefeated) return;
    if (!boss.canBeHit || actBroken) {
      boss.flashDeflect();
      audio.deflect();
      world.add(CombatFlash.miss(boss.bodyCenter));
      final away = player.position.x < boss.position.x ? -1.0 : 1.0;
      player.position.x += away * cartographerDeflectRecoil;
      return;
    }
    final heavy = player.attack.swing == SwordSwing.second;
    final critical = _critical;
    var damage = heavy ? cartographerFinisherDamage : cartographerSwingDamage;
    if (critical) {
      damage *= criticalMultiplier;
      _critical = false;
      boss.critical = false;
      hud.announce('CRITICO!');
      time.hitStop(0.07);
      world.add(clips.make(GrafosClip.splash, boss.bodyCenter, scale: 3, priority: grafosPriorityHazards));
    }
    hp = math.max(act.hpFloor, hp - damage);
    boss.flashHit();
    audio.bossHit(critical: critical);
    world.add(CombatFlash.hit(boss.bodyCenter));
    final away = player.position.x < boss.position.x ? 1.0 : -1.0;
    cameraDirector
      ..shake(
        amplitude: critical ? 9 : (heavy ? 6 : 3),
        duration: critical ? 0.35 : 0.2,
      )
      ..punch(Vector2(away, 0), amount: critical ? 12 : 5);
    if (isDefeated) {
      _enterVictory();
    } else if (actBroken) {
      _onActBroken();
    }
  }

  void _onActBroken() {
    hud.announce('O MAPA SE REDESENHA!');
    audio.bossBreak();
    strikes.abort();
    overlay.flash(searchColorOf(kind), alpha: 0.45, duration: 0.5);
    time.hitStop(0.1);
    cameraDirector.shake(amplitude: 9, duration: 0.5);
    world.add(clips.make(GrafosClip.ring, boss.position, scale: 4, priority: grafosPriorityHazards));
    _enterEscape(fire: false);
  }

  // ---------------------------------------------------------------------------
  // Tinta
  // ---------------------------------------------------------------------------

  /// A cada [interval] ele toca o ataque; a gota sai quando a mão estica,
  /// mirando onde o player está nesse instante. Se a etapa mudar antes
  /// disso (o mapa fixou, ele foi encontrado), o lançamento é cancelado.
  void _tickInk(double dt, double interval) {
    _inkTimer -= dt;
    if (_inkTimer > 0) return;
    // Sem tempo para a mão chegar à frente antes de a etapa acabar: não
    // começa um ataque que não vai lançar nada.
    if (_timer < cartographerAttackReleaseDelay) return;
    _inkTimer = interval;
    final stage = _stage;
    boss.attack(
      onRelease: () {
        if (_stage == stage) _fireAt(_playerBody(), 0);
      },
    );
  }

  /// Na perseguição, um cometa sai da ilha dele e corre pela rota, de ilha
  /// em ilha, de encontro ao player.
  void _tickComets(double dt) {
    _cometTimer -= dt;
    if (_cometTimer > 0) return;
    _cometTimer = inkCometInterval;
    final route = presentation.path.reversed.toList();
    if (route.length < 2) return;
    final points = [for (final v in route) _standBody(v)];
    final orb = InkOrb(
      position: points.first.clone(),
      velocity: Vector2.zero(),
      route: points.skip(1).toList(),
      routeSpeed: inkCometSpeed,
    );
    _orbs.add(orb);
    world.add(orb);
    audio.inkThrow();
  }

  void _fireBurst() {
    final half = (inkBurstCount - 1) / 2;
    for (var i = 0; i < inkBurstCount; i++) {
      _fireAt(_playerBody(), (i - half) * inkBurstSpread / half);
    }
  }

  void _fireAt(Vector2 aim, double spread) {
    final from = boss.handPosition;
    final direction = (aim - from)..normalize();
    final angle = math.atan2(direction.y, direction.x) + spread;
    final orb = InkOrb(
      position: from,
      velocity: Vector2(math.cos(angle), math.sin(angle)) * inkOrbSpeed,
    );
    _orbs.add(orb);
    world.add(orb);
    audio.inkThrow();
  }

  void _checkOrbHits() {
    final body = _playerBody();
    for (final orb in _orbs) {
      if (!orb.isDangerous || orb.isRemoved) continue;
      if (orb.position.distanceTo(body) > inkOrbRadius + 16) continue;
      if (!_hurtPlayer(inkOrbDamage, 'tinta', orb.velocity.x)) continue;
      world.add(CombatFlash.hit(orb.position.clone()));
      orb.pop();
      if (_stage == CartographerStage.defeated) return;
    }
  }

  void _clearOrbs() {
    for (final orb in _orbs) {
      orb.removeFromParent();
    }
    _orbs.clear();
  }

  // ---------------------------------------------------------------------------
  // Perigos dos atos
  // ---------------------------------------------------------------------------

  /// Mancha de Grau: uma por deriva, na ilha de maior grau (empate: a mais
  /// perto do player).
  void _tickStain(double dt) {
    if (_stainDone) return;
    _stainTimer -= dt;
    if (_stainTimer > 0) return;
    _stainDone = true;
    spawnStain();
  }

  /// Marca a ilha de maior grau agora (também pela tecla de debug).
  void spawnStain() {
    final graph = archipelago.graph;
    var best = -1;
    var bestDegree = -1;
    var bestDistance = double.infinity;
    for (var v = 0; v < graph.vertexCount; v++) {
      final degree = graph.degree(v);
      final distance = islands[v].position.distanceTo(player.position);
      if (degree > bestDegree ||
          (degree == bestDegree && distance < bestDistance)) {
        best = v;
        bestDegree = degree;
        bestDistance = distance;
      }
    }
    if (best < 0 || bestDegree <= 0) return;
    final hub = best;
    final stain = DegreeStain(island: islands[hub], degree: bestDegree)
      ..onRain = () {
        audio.stainRain();
        cameraDirector.shake(amplitude: 3, duration: 0.4);
        _stainBurst(hub);
      };
    _stains.add(stain);
    world.add(stain);
    presentation.stained = hub;
    hud.strip.hint =
        'grau(${_label(hub)}) = $bestDegree: um estilhaco por aresta';
    hud.announce('MANCHA DE GRAU · ${_label(hub)}');
    audio.stainWarning();
  }

  /// A ilha marcada explode e dispara um estilhaço por aresta (são
  /// [ArchipelagoGraph.degree] deles), cada um até a ilha vizinha.
  void _stainBurst(int hub) {
    final island = islands[hub];
    world.add(
      clips.make(GrafosClip.geyser, island.position, scale: 1.4, priority: grafosPriorityHazards),
    );
    final graph = archipelago.graph;
    var count = 0;
    for (var n = 0; n < graph.vertexCount; n++) {
      if (n == hub || !graph.linked(hub, n)) continue;
      final to = islands[n].position - Vector2(0, 26);
      final shard = InkShard.flight(
        clips: clips,
        from: island.position - Vector2(0, 40),
        to: to,
        duration: degreeStainFlow,
        arc: 70,
        onArrive: () => world.add(
          clips.make(GrafosClip.splash, to, scale: 1.2, priority: grafosPriorityHazards),
        ),
      );
      _stainShards.add(shard);
      world.add(shard);
      count++;
    }
    hud.announce('GRAU ${graph.degree(hub)}: $count ESTILHACOS!');
    audio
      ..geyser()
      ..shardFire();
  }

  void _checkStainShards() {
    final body = _playerBody();
    for (final shard in _stainShards.toList()) {
      if (!shard.hits(body)) continue;
      shard.pop();
      final away = shard.position.x < player.position.x ? 1.0 : -1.0;
      _hurtPlayer(degreeStainDamage, 'mancha de grau', away);
      if (_stage == CartographerStage.defeated) return;
    }
  }

  void _checkStains() {
    for (final stain in _stains) {
      if (stain.isRemoved) continue;
      if (!stain.isRaining) continue;
      if (!stain.covers(player.position)) continue;
      final away = player.position.x < stain.island.position.x ? -1.0 : 1.0;
      _hurtPlayer(degreeStainDamage, 'mancha de grau', away);
      if (_stage == CartographerStage.defeated) return;
    }
    if (_stains.every((s) => s.isRemoved || s.phase == StainPhase.done)) {
      presentation.stained = null;
    }
  }

  void _clearStainShards() {
    for (final shard in _stainShards) {
      shard.pop(splash: false);
    }
    _stainShards.clear();
  }

  /// Ato II: pular contra a mão de uma aresta faz o vento empurrar de volta.
  void _checkGust() {
    if (!_gustArmed || player.isOnGround) return;
    final from = archipelago.standingIsland;
    if (from == null) return;
    final graph = archipelago.graph;
    final geometry = archipelago.geometry;
    final p = player.position;
    for (var b = 0; b < geometry.length; b++) {
      if (b == from) continue;
      final g = geometry[b];
      if ((p.x - g.x).abs() > g.halfWidth + 10) continue;
      if (p.y > g.groundY || p.y < g.groundY - 140) continue;
      if (!graph.linked(from, b) || graph.hasEdge(from, b)) continue;
      _gustArmed = false;
      gusts++;
      final back = geometry[from].x < g.x ? -1.0 : 1.0;
      player.knockback(
        direction: back,
        speedX: windGustSpeedX,
        speedY: windGustSpeedY,
      );
      audio.gust();
      hud.announce('CONTRA O VENTO! ${_label(b)} -> ${_label(from)} so');
      cameraDirector.shake(amplitude: 3, duration: 0.25);
      return;
    }
  }

  /// Ato III: ilha isolada (grau 0) com o player em cima treme e cede.
  void _checkCrumble(double dt) {
    final graph = archipelago.graph;
    final standing = player.isOnGround ? archipelago.standingIsland : null;
    for (final island in islands) {
      final i = island.index;
      if (i == 0 || island.isCollapsed) continue;
      final underPlayer = i == standing && graph.degree(i) == 0;
      if (!underPlayer) {
        if (_isolatedUnderPlayer.remove(i) != null) island.calm();
        continue;
      }
      final t = (_isolatedUnderPlayer[i] ?? 0) + dt;
      _isolatedUnderPlayer[i] = t;
      island.warn();
      if (t >= crumbleDelay) {
        _isolatedUnderPlayer.remove(i);
        island.collapse(crumbleDuration);
        audio.crumble();
        hud.announce('GRAU 0: A ILHA ${_label(i)} CEDE');
        cameraDirector.shake(amplitude: 5, duration: 0.4);
        onIslandCollapsed?.call(i);
      }
    }
  }

  /// Ato III, na perseguição: raios nas arestas com tempestade.
  void _tickLightning(double dt) {
    _boltTimer -= dt;
    if (_boltTimer > 0 || presentation.storms.isEmpty) return;
    _boltTimer = lightningInterval;
    final storms = presentation.storms.keys.toList();
    // Prefere a tempestade mais perto do player.
    storms.sort((a, b) => _edgeDistance(a).compareTo(_edgeDistance(b)));
    final edge = storms[_random.nextInt(math.min(2, storms.length))];
    spawnBolt(edge);
  }

  /// Raio na aresta [edge] (também usado pelos testes).
  StormBolt spawnBolt(Edge edge) {
    final bolt = StormBolt(from: _standBody(edge.$1), to: _standBody(edge.$2))
      ..onStrike = () {
        audio.lightningStrike();
        overlay.flash(grafosLightning, alpha: 0.25, duration: 0.25);
        cameraDirector.shake(amplitude: 4, duration: 0.25);
      };
    _bolts.add(bolt);
    world.add(bolt);
    audio.lightningCharge();
    return bolt;
  }

  double _edgeDistance(Edge e) {
    final mid = (_standBody(e.$1) + _standBody(e.$2))..scale(0.5);
    return mid.distanceTo(_playerBody());
  }

  void _checkBolts() {
    final body = _playerBody();
    for (final bolt in _bolts) {
      if (bolt.isRemoved || !bolt.isStriking || bolt.spent) continue;
      if (!bolt.hits(body)) continue;
      bolt.spent = true;
      final away = player.position.x < (bolt.from.x + bolt.to.x) / 2
          ? -1.0
          : 1.0;
      _hurtPlayer(lightningDamage, 'raio', away);
      if (_stage == CartographerStage.defeated) return;
    }
  }

  void _clearBolts() {
    for (final bolt in _bolts) {
      bolt.dismiss();
    }
    _bolts.clear();
  }

  void _clearHazards() {
    _clearOrbs();
    _clearBolts();
    _clearStainShards();
    for (final stain in _stains) {
      stain.dismiss();
    }
    _stains.clear();
    _isolatedUnderPlayer.clear();
    presentation.stained = null;
  }

  /// Dano no player vindo de [direction]; se ele cair, a luta recomeça.
  bool _hurtPlayer(int damage, String reason, double direction) {
    if (_stage == CartographerStage.defeated ||
        _stage == CartographerStage.victory ||
        _stage == CartographerStage.cinematic) {
      return false;
    }
    if (!player.takeCombatDamage(damage, reason: reason)) return false;
    player.knockback(direction: direction, speedX: 160, speedY: 220);
    cameraDirector.shake(amplitude: 6, duration: 0.25);
    world.add(CombatFlash.hit(_playerBody()));
    if (player.isDefeated) _enterDefeated();
    return true;
  }

  /// Lista de adjacência da ilha do player no HUD.
  void _updateAdjacency() {
    if (_stage == CartographerStage.cinematic ||
        _stage == CartographerStage.victory ||
        _stage == CartographerStage.defeated) {
      hud.strip.adjacency = '';
      return;
    }
    final v = archipelago.standingIsland;
    if (v == null) return;
    final graph = archipelago.graph;
    final out = graph.neighbors(v);
    final items = [
      for (final n in out)
        presentation.showWeights
            ? '${_label(n)}(${presentation.weightOf(v, n)})'
            : _label(n),
    ];
    final arrow = graph.isDirected ? '->' : ':';
    hud.strip.adjacency = items.isEmpty
        ? 'ADJ ${_label(v)} $arrow nada (grau 0)'
        : 'ADJ ${_label(v)} $arrow ${items.join(' ')}';
  }

  // ---------------------------------------------------------------------------
  // Debug
  // ---------------------------------------------------------------------------

  /// Leva a vida ao piso do ato (o próximo começa depois da fuga).
  void skipAct() {
    if (_stage == CartographerStage.victory ||
        _stage == CartographerStage.defeated) {
      return;
    }
    hp = act.hpFloor;
    if (isDefeated) {
      _enterVictory();
      return;
    }
    _onActBroken();
  }

  /// Fixa o mapa agora (pula o resto da deriva).
  void forceSearch() {
    if (_stage == CartographerStage.drift) _enterFreezing();
  }

  /// Ato III: a próxima fixação do mapa lança a Mergulho Final.
  void debugFinalDive() {
    if (!act.weighted) return;
    hp = math.min(hp, finalDiveHp);
    _finalDiveDone = false;
    forceSearch();
  }

  /// Tira [amount] de vida, respeitando o piso do ato.
  void debugDamage(int amount) {
    if (isDefeated) return;
    hp = math.max(act.hpFloor, hp - amount);
    if (isDefeated) {
      _enterVictory();
    } else if (actBroken) {
      _onActBroken();
    }
  }

  // ---------------------------------------------------------------------------
  // Auxiliares
  // ---------------------------------------------------------------------------

  Vector2 _playerBody() => player.position - Vector2(0, 26);

  /// Altura do corpo do player de pé na ilha [v].
  Vector2 _standBody(int v) {
    final g = archipelago.geometry[v];
    return Vector2(g.x, g.groundY - 26);
  }

  Vector2 _centerHover() => Vector2(
    layout.center.x,
    layout.center.groundY - cartographerHoverHeight - 90,
  );

  void _blinkTo(int island) {
    final g = archipelago.geometry[island];
    _bossIsland = island;
    boss
      ..cancelAttack()
      ..teleportTo(Vector2(g.x, g.groundY - cartographerHoverHeight))
      ..show(CartographerPose.hovering);
    audio.teleport();
  }

  String _label(int v) => GrafosLayoutConfig.vertexLabel(v);
}
