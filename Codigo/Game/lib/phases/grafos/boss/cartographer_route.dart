// Os golpes de rota (Atos II e III), feitos a partir da perseguição antiga:
// o Cartógrafo vai para uma ilha longe, a busca roda passo a passo a partir
// da ilha do PLAYER e a rota que ela acha aparece numerada. Seguir a rota
// leva até ele; ele fica exposto.
//
// - Rota em Profundidade (DFS): a rota é a que a pilha achou — quase nunca
//   a menor. No meio da busca ele pergunta quem sai da pilha; na corrida,
//   cometas de tinta descem a rota. Sair dela faz a DFS refazer a rota de
//   onde o player está, e isso custa tempo.
// - Rota do Menor Custo (Dijkstra): tempestades caem sobre o caminho de
//   menos saltos (peso 3). O player tem um orçamento de CUSTO — o da rota
//   mais barata + 1 — e cada salto gasta o peso da aresta. Cortar caminho
//   pela tempestade estoura o orçamento: só a rota do Dijkstra chega.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../audio/grafos_audio.dart';
import '../config/grafos_layout_config.dart';
import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import '../hud/grafos_hud.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';
import 'ink_orb.dart';

enum RoutePhase {
  idle,

  /// A busca roda passo a passo, da ilha do player até a dele.
  search,

  /// A rota achada fica na tela antes da corrida.
  pathHold,

  /// O player corre pela rota numerada.
  chase,

  /// Falhou: a rota que faltava pisca e ele lança a rajada.
  lesson,
}

/// Alcançado: onde ele ficou exposto, por quanto tempo e se o primeiro golpe
/// é crítico (rota perfeita).
class RouteResult {
  const RouteResult({
    required this.island,
    required this.exposed,
    required this.critical,
    required this.message,
  });

  final int island;
  final double exposed;
  final bool critical;
  final String message;
}

class CartographerRoute extends Component {
  CartographerRoute({
    required this.archipelago,
    required this.islands,
    required this.presentation,
    required this.boss,
    required this.player,
    required this.hud,
    required this.overlay,
    required this.cameraDirector,
    required this.audio,
    required this.clips,
    required this.beacon,
    required this.chaseTag,
    required this.addToWorld,
    required this.addOrb,
    required this.fireBurst,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final Archipelago archipelago;
  final List<GraphIsland> islands;
  final GraphPresentation presentation;
  final CartographerBoss boss;
  final Player player;
  final GrafosHud hud;
  final CinematicOverlay overlay;
  final CameraDirector cameraDirector;
  final GrafosAudio audio;
  final GrafosClips clips;
  final TargetBeacon beacon;
  final ChaseTag chaseTag;

  /// Põe um componente no mundo (efeitos).
  final void Function(Component component) addToWorld;

  /// Põe uma gota de tinta no mundo (o diretor checa se ela acerta).
  final void Function(InkOrb orb) addOrb;

  /// A rajada de tinta quando ele escapa.
  final void Function() fireBurst;

  final math.Random _random;

  /// Chamado quando o golpe acaba: alcançado, ou null se ele escapou.
  void Function(RouteResult? result)? onFinished;

  RoutePhase _phase = RoutePhase.idle;
  RoutePhase get phase => _phase;
  bool get isActive => _phase != RoutePhase.idle;

  SearchKind _kind = SearchKind.dfs;
  SearchKind get kind => _kind;
  bool get _weighted => _kind == SearchKind.dijkstra;

  String get title => _weighted ? 'ROTA DO MENOR CUSTO' : 'ROTA EM PROFUNDIDADE';

  double _timer = 0;
  double _banner = 0;
  int _round = 0;

  /// Buscas que já tiveram a faixa explicando a rota: só a primeira rota
  /// de cada uma a mostra; nas outras a busca anda mais rápido.
  final Set<SearchKind> _explained = {};
  bool _first = true;
  double get _step => _first ? routeSearchStep : routeSearchStepFast;

  SearchTrace? _trace;
  SearchTrace? get trace => _trace;
  int _stepIndex = 0;

  /// A rota que a busca achou, da ilha do player até a dele.
  List<int> _route = const [];
  List<int> get route => _route;

  /// Ilha dele.
  int? _target;
  int? get target => _target;

  /// A ilha que a seta do HUD aponta (a dele).
  int? get pointerIsland => isActive ? _target : null;

  /// O que falta da rota, da ilha do player até a dele.
  List<int> get chaseRoute => presentation.path;

  int _hops = 0;
  int get hops => _hops;
  int _detours = 0;
  int get detours => _detours;
  double _chaseTotal = 1;
  double get timeLeft => _timer;

  /// Dijkstra: orçamento de custo e quanto já foi gasto.
  int _budget = 0;
  int get budget => _budget;
  int _spent = 0;
  int get spent => _spent;

  /// Janela exposta a mais ganha com as perguntas da pilha.
  double _bonus = 0;
  double get bonus => _bonus;

  // "Qual sai da pilha?"
  int _promptsLeft = 0;
  int? _promptAnswer;
  int? get promptAnswer => _promptAnswer;
  double _promptTimer = 0;
  bool get isPrompting => _promptAnswer != null;

  double _cometTimer = 0;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  // ---------------------------------------------------------------------------
  // Começo: a busca
  // ---------------------------------------------------------------------------

  /// Começa a rota de [kind] (DFS ou Dijkstra) com o mapa fixado. Devolve
  /// false se não há caminho da ilha do player até uma ilha longe.
  bool begin({
    required SearchKind kind,
    required int actIndex,
    required int round,
    required int roundInAct,
  }) {
    final graph = archipelago.graph;
    final source = playerVertex;
    final distances = graph.distancesFrom(source);
    if (distances.values.fold(0, math.max) == 0) return false;

    _kind = kind;
    _round = round;
    final target = _pickTarget(source, distances, actIndex + roundInAct);
    if (_weighted) {
      presentation
        ..storms.clear()
        ..storms.addAll(_stormsFor(source, target))
        ..showWeights = true;
    }
    final trace = runSearch(
      graph,
      kind,
      source,
      goal: target,
      weightOf: presentation.weightOf,
    );
    if (!trace.foundGoal) {
      presentation.clearStorms();
      return false;
    }

    _target = target;
    _trace = trace;
    _route = trace.pathTo(target);
    _stepIndex = 0;
    _hops = 0;
    _detours = 0;
    _bonus = 0;
    _spent = 0;
    _budget = 0;
    _promptsLeft = kind == SearchKind.dfs ? anticipateMaxPrompts : 0;
    _promptAnswer = null;

    presentation
      ..clearSearch()
      ..kind = kind
      ..target = target
      ..playerVertex = source;
    hud.strip
      ..clear()
      ..kind = kind
      ..hint = _weighted
          ? 'DIJKSTRA: tira sempre o menor custo do HEAP'
          : 'DFS: mergulha fundo, usando uma PILHA';
    _first = _explained.add(kind);
    if (_first) {
      overlay
        ..letterbox = true
        ..mode = CinematicTextMode.banner
        ..title = title
        ..caption = _weighted
            ? 'tempestade custa $stormWeight · so a rota mais barata cabe no orcamento'
            : 'a pilha acha UM caminho, nao o menor · siga a rota dela';
      _banner = routeSearchBanner;
    } else {
      hud.announce(title);
      _banner = 0;
    }
    audio.announce();

    final ground = islands[target].position;
    boss
      ..cancelAttack()
      ..warpTo(Vector2(ground.x, ground.y - cartographerHoverHeight));
    audio.teleport();
    beacon
      ..island = target
      ..color = grafosVertexTarget;
    _phase = RoutePhase.search;
    _timer = _first
        ? routeSearchStep + routeSearchBanner * 0.5
        : routeSearchLeadShort;
    cameraDirector.frame(
      focus: Vector2(
        archipelago.layout.orbitCenter.x,
        archipelago.layout.orbitCenter.y - 60,
      ),
      zoom: grafosSearchZoom,
    );
    return true;
  }

  /// Uma ilha longe do player: a distância cresce com [pressure] (ato +
  /// rodadas). Na DFS, prefere ilhas em que a rota da pilha é mais longa
  /// que a mínima; no Dijkstra, ilhas em que a rota mais barata não é a de
  /// menos saltos — para a diferença aparecer.
  int _pickTarget(int source, Map<int, int> distances, int pressure) {
    final eccentricity = distances.values.fold(0, math.max);
    final desired = math.min(
      routeMaxTargetDistance,
      routeMinTargetDistance + pressure ~/ 2,
    );
    final wanted = math.min(desired, eccentricity);
    var candidates = [
      for (final MapEntry(key: v, value: d) in distances.entries)
        if (d == wanted) v,
    ];
    final floor = math.min(routeMinTargetDistance, wanted);
    final graph = archipelago.graph;
    if (_kind == SearchKind.dfs) {
      var best = 0;
      final longer = <int>[];
      for (final MapEntry(key: v, value: d) in distances.entries) {
        if (d < floor || d > wanted) continue;
        final dfsHops =
            runSearch(graph, SearchKind.dfs, source, goal: v).pathTo(v).length -
            1;
        if (dfsHops <= d) continue;
        if (d > best) {
          best = d;
          longer.clear();
        }
        if (d == best) longer.add(v);
      }
      if (longer.isNotEmpty) candidates = longer;
    } else {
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

  /// Tempestades: todas as arestas de um caminho de menos saltos (para ele
  /// deixar de ser o mais barato) e mais algumas ao acaso.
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

  /// Com tempestades em cima do caminho de menos saltos, existe outro mais
  /// barato?
  bool _stormsChangeRoute(int source, int target) {
    final graph = archipelago.graph;
    final hopsPath = graph.shortestPath(source, target);
    final stormy = {
      for (var i = 0; i + 1 < hopsPath.length; i++)
        edgeOf(hopsPath[i], hopsPath[i + 1]),
    };
    int weight(int a, int b) => stormy.contains(edgeOf(a, b)) ? stormWeight : 1;
    final cheapest = runSearch(
      graph,
      SearchKind.dijkstra,
      source,
      goal: target,
      weightOf: weight,
    ).steps.last.cost!;
    return cheapest < (hopsPath.length - 1) * stormWeight;
  }

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (_phase == RoutePhase.idle) return;
    if (_banner > 0) {
      _banner -= dt;
      if (_banner <= 0) _clearBanner();
    }
    switch (_phase) {
      case RoutePhase.search:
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
            _applyStep(steps[_stepIndex++]);
            _timer = _step;
          } else {
            _enterPathHold();
          }
        }
      case RoutePhase.pathHold:
        _timer -= dt;
        if (_timer <= 0) _enterChase();
      case RoutePhase.chase:
        _timer -= dt;
        if (!_weighted) _tickComets(dt);
        hud.strip.timeLeft = math.max(0, _timer);
        chaseTag.timeFraction = (_timer / _chaseTotal).clamp(0.0, 1.0);
        _leanCamera();
        if (_timer <= 0) _failWithLesson(playerVertex, 'TEMPO ESGOTADO');
      case RoutePhase.lesson:
        _timer -= dt;
        if (_timer <= 0) _finish(null);
      case RoutePhase.idle:
        break;
    }
  }

  void _clearBanner() {
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
  }

  /// A busca tira [step] da fronteira: o mapa e o HUD mostram a ordem, a
  /// árvore e o que ficou na pilha/heap.
  void _applyStep(SearchStep step) {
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

  /// "Qual sai da pilha?": antes de tirar o próximo vértice, se ele e pelo
  /// menos mais um vértice da pilha estão a um salto do player, a busca
  /// para e espera o player pular para quem sai primeiro.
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
      ..hint = 'qual sai da ${_kind.frontierLabel}? pule para ele';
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
      addToWorld(CombatFlash.hit(islands[answer].bodyCenter.clone()));
    } else {
      audio.anticipated(right: false);
      hud.announce(
        landed == null
            ? 'ERA ${_label(answer)} · o topo sai primeiro'
            : 'ERRADO · era ${_label(answer)}, o topo',
      );
    }
    _timer = 0;
  }

  void _enterPathHold() {
    final path = _route;
    final source = _trace!.source;
    final target = _target!;
    presentation
      ..path = path
      ..current = null;
    final length = path.length - 1;
    final graph = archipelago.graph;
    final minimum = graph.distance(source, target) ?? length;
    if (_weighted) {
      final cost = pathCost(path, presentation.weightOf);
      final fewest = graph.shortestPath(source, target);
      final fewestCost = pathCost(fewest, presentation.weightOf);
      hud.strip.hint = fewestCost > cost
          ? 'custo $cost em $length saltos · o de ${fewest.length - 1} saltos custa $fewestCost'
          : 'Dijkstra: custo minimo $cost';
    } else {
      hud.strip.hint = length > minimum
          ? 'DFS achou $length saltos... o menor tem $minimum'
          : 'DFS achou um caminho de $length saltos';
    }
    _phase = RoutePhase.pathHold;
    _timer = _first ? routePathHold : routePathHoldShort;
  }

  // ---------------------------------------------------------------------------
  // A corrida
  // ---------------------------------------------------------------------------

  void _enterChase() {
    final target = _target!;
    _phase = RoutePhase.chase;
    _cometTimer = inkCometInterval * 0.5;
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
      routeChasePerHopMin,
      routeChasePerHop - _round * routeChasePerHopStep,
    );
    _timer = routeChaseLead + perHop * math.max(1, route.length - 1);
    _chaseTotal = _timer;
    if (route.isEmpty) {
      _fail(_weighted ? 'NENHUM CAMINHO ATE ELE' : 'O VENTO NAO LEVA ATE ELE');
      return;
    }
    if (_weighted) {
      _budget = pathCost(route, presentation.weightOf) + routeCostSlack;
    }
    if (route.length == 1) {
      _found();
      return;
    }
    _setRoute(route);
    hud.strip
      ..kind = null
      ..hint = '';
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

  /// A rota de [from] até ele: a que a DFS acha (a favor do vento) ou a mais
  /// barata.
  List<int> _routeFrom(int from) {
    final target = _target!;
    return runSearch(
      archipelago.graph,
      _kind,
      from,
      goal: target,
      weightOf: presentation.weightOf,
    ).pathTo(target);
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
      ..routeNote = _weighted
          ? 'custo $_spent/$_budget · falta ${pathCost(route, presentation.weightOf)}'
          : '';
    chaseTag.next = route.length > 1 ? route[1] : null;
  }

  /// O player pousou na ilha [index].
  void onPlayerLanded(int index) {
    if (_phase == RoutePhase.search && isPrompting) {
      if (presentation.prompt.contains(index)) _resolvePrompt(index);
      presentation.playerVertex = index;
      return;
    }
    if (_phase != RoutePhase.chase) return;
    final trail = presentation.trail;
    if (trail.isNotEmpty && trail.last == index) return;
    final from = trail.isEmpty ? null : trail.last;
    _hops++;
    presentation
      ..trail.add(index)
      ..playerVertex = index;
    if (_weighted && from != null) _pay(from, index);
    if (_phase != RoutePhase.chase) return;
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
      addToWorld(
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
    _reroute(index);
  }

  /// Dijkstra: o salto de [from] para [to] gasta o peso da aresta. Se o
  /// gasto mais o caminho mais barato dali não cabe no orçamento, ele
  /// escapa.
  void _pay(int from, int to) {
    final graph = archipelago.graph;
    final weight = graph.linked(from, to) ? presentation.weightOf(from, to) : 1;
    _spent += weight;
    if (weight > 1) {
      hud.announce('TEMPESTADE: +$weight DE CUSTO');
      cameraDirector.shake(amplitude: 4, duration: 0.25);
      chaseTag.alarm();
    }
    if (to == _target) {
      if (_spent > _budget) {
        _failWithLesson(to, 'ORCAMENTO ESTOUROU: $_spent > $_budget');
      }
      return;
    }
    final rest = _routeFrom(to);
    final need = rest.isEmpty ? _budget + 1 : pathCost(rest, presentation.weightOf);
    if (_spent + need > _budget) {
      _failWithLesson(
        to,
        'NAO CABE: gasto $_spent + falta $need > $_budget',
      );
    }
  }

  /// O player saiu da rota: a busca roda de novo a partir de [from], com
  /// uma luz correndo pela rota nova. Na DFS custa tempo; no Dijkstra, o
  /// custo já é o castigo.
  void _reroute(int from) {
    final route = _routeFrom(from);
    if (route.isEmpty) {
      presentation.lesson = const [];
      _fail(_weighted ? 'SEM CAMINHO' : 'O VENTO NAO LEVA DAQUI ATE ELE');
      return;
    }
    _detours++;
    if (!_weighted) {
      _timer -= routeDetourPenalty;
      chaseTag.alarm();
    }
    _setRoute(route, rerouted: true);
    for (var i = 0; i + 1 < route.length; i++) {
      presentation.pulses.add(EdgePulse(route[i], route[i + 1]));
    }
    audio.recalc();
    hud.announce(
      _weighted
          ? 'FORA DA ROTA · DIJKSTRA REFEZ A ROTA'
          : 'FORA DA ROTA · DFS REFEZ A ROTA  -${routeDetourPenalty.toStringAsFixed(1)}s',
    );
  }

  /// DFS: um cometa sai da ilha dele e desce a rota, de encontro ao player.
  void _tickComets(double dt) {
    _cometTimer -= dt;
    if (_cometTimer > 0) return;
    _cometTimer = inkCometInterval;
    final route = presentation.path.reversed.toList();
    if (route.length < 2) return;
    final points = [
      for (final v in route) islands[v].position - Vector2(0, 26),
    ];
    addOrb(
      InkOrb(
        position: points.first.clone(),
        velocity: Vector2.zero(),
        route: points.skip(1).toList(),
        routeSpeed: inkCometSpeed,
      ),
    );
    audio.inkThrow();
  }

  /// A câmera puxa para o lado dele, para ele não sumir.
  void _leanCamera() {
    final goal = islands[_target!].position;
    final focus = (player.position + goal)..scale(0.5);
    cameraDirector.frame(focus: focus, weight: 0.45, zoom: grafosChaseZoom);
  }

  // ---------------------------------------------------------------------------
  // Fim
  // ---------------------------------------------------------------------------

  void _found() {
    final perfect =
        _detours == 0 && _timer / _chaseTotal >= routePerfectTimeFraction;
    final seconds =
        routeExposed + _bonus + (perfect ? routePerfectBonus : 0);
    _finish(
      RouteResult(
        island: _target!,
        exposed: seconds,
        critical: perfect,
        message: perfect
            ? 'ROTA PERFEITA! GOLPE CRITICO'
            : 'ALCANCADO EM $_hops SALTOS!',
      ),
    );
  }

  /// A rota que faltava, a partir de [from], pisca antes de ele escapar.
  void _failWithLesson(int from, String reason) {
    final path = _routeFrom(from);
    presentation
      ..lesson = path
      ..path = const []
      ..clearGuide();
    if (path.length > 1) {
      hud.strip.hint = 'de ${_label(from)} faltava: ${path.map(_label).join(' > ')}';
    }
    _fail(reason);
  }

  /// Ele escapa: lança a rajada e some; a lição fica na tela um pouco.
  void _fail(String reason) {
    hud.announce(reason);
    _phase = RoutePhase.lesson;
    _timer = routeLessonHold;
    _promptAnswer = null;
    presentation
      ..prompt = {}
      ..path = const []
      ..clearGuide();
    hud.strip
      ..clearRoute()
      ..hideNext = false;
    chaseTag.next = null;
    beacon.island = null;
    cameraDirector.releaseFrame();
    boss.attack(
      onRelease: () {
        if (_phase != RoutePhase.lesson) return;
        fireBurst();
        audio.escape();
      },
    );
  }

  void _finish(RouteResult? result) {
    _clear();
    onFinished?.call(result);
  }

  /// Interrompe na hora (derrota, vitória, pulo de ato).
  void abort() {
    if (_phase == RoutePhase.idle) return;
    _clear();
    boss.cancelAttack();
  }

  void _clear() {
    _phase = RoutePhase.idle;
    _promptAnswer = null;
    _clearBanner();
    _banner = 0;
    presentation
      ..clearSearch()
      ..clearStorms()
      ..target = null;
    hud.strip
      ..clear()
      ..hideNext = false;
    beacon.island = null;
    chaseTag.next = null;
    cameraDirector.releaseFrame();
  }

  String _label(int v) => GrafosLayoutConfig.vertexLabel(v);
}
