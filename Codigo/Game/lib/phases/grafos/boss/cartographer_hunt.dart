// A caçada: o Cartógrafo salta de ilha em ilha, rápido, na ordem da busca
// do ato (BFS, DFS ou Dijkstra) a partir de uma ilha longe do player. A
// fila, a pilha ou o heap no HUD dizem para onde ele vai: quem lê a
// estrutura chega antes e o embosca quando ele reaparece. Quem fica na
// ilha dele sem atacar leva o corte do compasso; de longe, ele conjura uma
// gota de tinta.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/player/player.dart';
import '../audio/grafos_audio.dart';
import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import '../hazards/ink_shard.dart';
import '../hud/grafos_hud.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';

enum HuntPhase {
  idle,

  /// Faixa explicando a estrutura; ele some do centro.
  intro,

  /// Reaparecendo numa ilha: a janela da emboscada.
  arriving,

  /// Cortando ou conjurando na ilha.
  acting,

  /// Sumindo na tinta.
  leaving,

  /// Sumido, a caminho da próxima ilha (ela já está marcada).
  travel,
}

/// Como a caçada acabou: a espada o pegou ao reaparecer ([ambushed]) ou ele
/// terminou os saltos. [island] é onde ele está; [clean], se o player não
/// levou dano na caçada.
class HuntResult {
  const HuntResult({
    required this.island,
    required this.ambushed,
    required this.clean,
  });

  final int island;
  final bool ambushed;
  final bool clean;
}

class CartographerHunt extends Component {
  CartographerHunt({
    required this.archipelago,
    required this.islands,
    required this.presentation,
    required this.boss,
    required this.player,
    required this.hud,
    required this.overlay,
    required this.time,
    required this.cameraDirector,
    required this.audio,
    required this.clips,
    required this.beacon,
    required this.chaseTag,
    required this.addToWorld,
    required this.hurt,
    required this.castInk,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final Archipelago archipelago;
  final List<GraphIsland> islands;
  final GraphPresentation presentation;
  final CartographerBoss boss;
  final Player player;
  final GrafosHud hud;
  final CinematicOverlay overlay;
  final CinematicTime time;
  final CameraDirector cameraDirector;
  final GrafosAudio audio;
  final GrafosClips clips;
  final TargetBeacon beacon;
  final ChaseTag chaseTag;

  /// Põe um componente no mundo (marcas, efeitos).
  final void Function(Component component) addToWorld;

  /// Machuca o player (dano, motivo, direção do empurrão).
  final bool Function(int damage, String reason, double direction) hurt;

  /// Lança uma gota de tinta da ponta do mapa dele, mirando o player.
  final void Function() castInk;

  final math.Random _random;

  /// Chamado quando a caçada acaba (não no [abort]).
  void Function(HuntResult result)? onFinished;

  HuntPhase _phase = HuntPhase.idle;
  HuntPhase get phase => _phase;
  bool get isActive => _phase != HuntPhase.idle;

  CartographerAct _act = cartographerActs.first;
  SearchKind get kind => _act.search;
  int _round = 0;

  SearchTrace? _trace;
  SearchTrace? get trace => _trace;

  /// As ilhas em que ele vai pousar, na ordem da busca (a primeira é onde
  /// ele começa).
  List<int> _order = const [];
  List<int> get order => _order;

  /// Índice, em [order], da ilha em que ele está (ou da última que deixou).
  int _index = -1;
  int get hopIndex => _index;

  double _timer = 0;
  double _travelTotal = 1;

  /// Buscas que já tiveram a faixa explicando a caçada (só a primeira
  /// caçada de cada uma; nas outras a introdução é curta e sem faixa).
  final Set<SearchKind> _explained = {};
  double _sinceArrival = 0;
  bool _slashHit = false;

  /// O player levou dano durante a caçada (a emboscada não é perfeita).
  bool _tookHit = false;
  bool get tookHit => _tookHit;

  /// Ilha em que ele está (ou em que ficou por último).
  int get bossIsland => _index >= 0 ? _order[_index] : _start;
  int _start = 0;

  /// Ilha em que ele está à vista agora (null sumido).
  int? get currentIsland =>
      _phase == HuntPhase.arriving || _phase == HuntPhase.acting
      ? _order[_index]
      : null;

  /// A próxima ilha da ordem (a marcada enquanto ele está sumido).
  int? get nextIsland => _index + 1 < _order.length ? _order[_index + 1] : null;

  /// Para onde a seta do HUD aponta: a ilha em que ele está ou, sumido, a
  /// próxima.
  int? get pointerIsland => switch (_phase) {
    HuntPhase.idle => null,
    HuntPhase.intro => _start,
    HuntPhase.arriving || HuntPhase.acting => _order[_index],
    HuntPhase.leaving || HuntPhase.travel => nextIsland,
  };

  /// Logo depois de reaparecer a espada o pega: a emboscada.
  bool get ambushOpen =>
      (_phase == HuntPhase.arriving || _phase == HuntPhase.acting) &&
      _sinceArrival <= huntAmbushWindow;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  // ---------------------------------------------------------------------------
  // Começo
  // ---------------------------------------------------------------------------

  /// Começa a caçada do ato [act] com o mapa fixado. Devolve false se não
  /// há para onde ele saltar (o player está numa ilha isolada).
  bool begin({
    required CartographerAct act,
    required int actIndex,
    required int round,
    required int roundInAct,
  }) {
    final graph = archipelago.graph;
    final from = playerVertex;
    final distances = graph.distancesFrom(from);
    bool hasExit(int v) => graph.neighbors(v).isNotEmpty;
    var candidates = [
      for (final MapEntry(key: v, value: d) in distances.entries)
        if (d >= huntStartMinHops && d <= huntStartMaxHops && hasExit(v)) v,
    ];
    if (candidates.isEmpty) {
      candidates = [
        for (final MapEntry(key: v, value: d) in distances.entries)
          if (d >= 1 && hasExit(v)) v,
      ];
    }
    if (candidates.isEmpty) return false;
    final start = candidates[_random.nextInt(candidates.length)];

    _act = act;
    _round = round;
    if (act.weighted) {
      presentation
        ..storms.clear()
        ..storms.addAll(_stormsFor(start, from))
        ..showWeights = true;
    }
    final trace = runSearch(
      graph,
      act.search,
      start,
      weightOf: presentation.weightOf,
    );
    final hops = math.min(huntMaxHops, huntBaseHops + roundInAct + actIndex);
    final order = [for (final s in trace.steps.take(hops + 1)) s.vertex];
    if (order.length < 2) {
      presentation.clearStorms();
      return false;
    }

    _trace = trace;
    _order = order;
    _start = start;
    _index = -1;
    _tookHit = false;
    _phase = HuntPhase.intro;
    final first = _explained.add(act.search);
    _timer = first ? huntIntro : huntIntroShort;

    presentation
      ..clearSearch()
      ..kind = act.search;
    hud.strip
      ..clear()
      ..kind = act.search
      ..hint = switch (act.search) {
        SearchKind.bfs => 'BFS: ele salta para quem SAI da fila · chegue antes',
        SearchKind.dfs => 'DFS: ele salta para o TOPO da pilha · chegue antes',
        SearchKind.dijkstra =>
          'DIJKSTRA: ele salta para o MENOR custo · tempestade atrasa',
      };
    final title = switch (act.search) {
      SearchKind.bfs => 'CACADA EM LARGURA',
      SearchKind.dfs => 'CACADA EM PROFUNDIDADE',
      SearchKind.dijkstra => 'CACADA DO MENOR CUSTO',
    };
    if (first) {
      overlay
        ..letterbox = true
        ..mode = CinematicTextMode.banner
        ..title = title
        ..caption = switch (act.search) {
          SearchKind.bfs => 'FILA: ele salta na ordem em que as ilhas entraram',
          SearchKind.dfs => 'PILHA: ele salta para a ultima ilha que entrou',
          SearchKind.dijkstra =>
            'HEAP: ele salta para a ilha de menor custo acumulado',
        };
    } else {
      hud.announce(title);
    }
    audio.announce();
    boss
      ..cancelAttack()
      ..warpOut();
    audio.teleport();
    _mark(start, _timer);
    cameraDirector.frame(
      focus: Vector2(
        archipelago.layout.orbitCenter.x,
        archipelago.layout.orbitCenter.y - 60,
      ),
      zoom: grafosSearchZoom,
    );
    return true;
  }

  /// Tempestades (Ato III): todas as arestas de um caminho de menos saltos
  /// entre ele e o player e mais algumas ao acaso — a ordem do Dijkstra
  /// deixa de ser a das camadas.
  Map<Edge, int> _stormsFor(int start, int playerAt) {
    final graph = archipelago.graph;
    final hopsPath = graph.shortestPath(start, playerAt);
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

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (_phase == HuntPhase.idle) return;
    _checkSlash();
    switch (_phase) {
      case HuntPhase.intro:
        _timer -= dt;
        _tickPointer();
        if (_timer <= 0) {
          overlay
            ..letterbox = false
            ..title = ''
            ..caption = '';
          _arrive(0);
        }
      case HuntPhase.arriving:
        _sinceArrival += dt;
        if (_sinceArrival > huntAmbushWindow) _perform();
      case HuntPhase.acting:
        _sinceArrival += dt;
        if (!boss.isActing) _leave();
      case HuntPhase.leaving:
        _timer -= dt;
        _tickPointer();
        if (_timer <= 0) {
          _phase = HuntPhase.travel;
          _timer = _travelTotal - cartographerWarpDuration;
        }
      case HuntPhase.travel:
        _timer -= dt;
        _tickPointer();
        if (_timer <= 0) _arrive(_index + 1);
      case HuntPhase.idle:
        break;
    }
    if (_phase != HuntPhase.intro && _phase != HuntPhase.idle) _follow();
  }

  /// A câmera segue o player, puxando para ele (ou para a próxima ilha).
  void _follow() {
    final at = pointerIsland;
    final goal = at == null ? boss.position : islands[at].position;
    final focus = (player.position + goal)..scale(0.5);
    cameraDirector.frame(focus: focus, weight: 0.45, zoom: grafosChaseZoom);
  }

  void _tickPointer() {
    chaseTag.timeFraction = _travelTotal <= 0
        ? 0
        : (_remaining / _travelTotal).clamp(0.0, 1.0);
  }

  /// Quanto falta para ele reaparecer.
  double get _remaining => switch (_phase) {
    HuntPhase.intro => _timer,
    HuntPhase.leaving => _timer + _travelTotal - cartographerWarpDuration,
    HuntPhase.travel => _timer,
    _ => 0,
  };

  // ---------------------------------------------------------------------------
  // Cada ilha
  // ---------------------------------------------------------------------------

  /// Ele reaparece na ilha [index] da ordem: é a vez dela na busca.
  void _arrive(int index) {
    _index = index;
    _phase = HuntPhase.arriving;
    _sinceArrival = 0;
    _slashHit = false;
    final v = _order[index];
    final ground = islands[v].position;
    boss
      ..warpTo(Vector2(ground.x, ground.y + 2))
      ..faceTowards(player.position.x);
    audio.teleport();
    _applyStep(_trace!.steps[index]);
    presentation.strikeTags = {};
    chaseTag.next = null;
    beacon
      ..island = v
      ..color = grafosVertexTarget;
    addToWorld(
      clips.make(GrafosClip.splash, ground - Vector2(0, 20), scale: 1.2, priority: grafosPriorityHazards, opacity: 0.8),
    );
    hud.strip.hideNext =
        _act.hideTop && index % huntHideTopEvery == huntHideTopEvery - 1;
  }

  /// A janela da emboscada passou: corta quem está na ilha dele; de longe,
  /// conjura uma gota de tinta (numa ilha sim, noutra não).
  void _perform() {
    _phase = HuntPhase.acting;
    final v = _order[_index];
    if (_playerNear(v)) {
      boss
        ..faceTowards(player.position.x)
        ..slash(
          onStrike: () {
            audio.diveDash();
            cameraDirector.shake(amplitude: 3, duration: 0.2);
          },
        );
      return;
    }
    if (_index % huntCastEvery != huntCastEvery - 1) return;
    boss.cast(
      onRelease: () {
        if (_phase == HuntPhase.acting) castInk();
      },
    );
  }

  /// Some e marca a próxima ilha; na última, a caçada acaba.
  void _leave() {
    final next = nextIsland;
    if (next == null) {
      _finish(
        HuntResult(island: _order[_index], ambushed: false, clean: !_tookHit),
      );
      return;
    }
    boss.warpOut();
    audio.teleport();
    _phase = HuntPhase.leaving;
    _timer = cartographerWarpDuration;
    _travelTotal = cartographerWarpDuration + _travelTime(next);
    _mark(next, _travelTotal);
  }

  /// Tempo sumido até [next]: cai a cada rodada; no Dijkstra, cresce com o
  /// custo que falta (as tempestades atrasam).
  double _travelTime(int next) {
    final base = math.max(
      huntTravelMin,
      huntTravel - _round * huntTravelStep,
    );
    if (!_act.weighted) return base;
    final steps = _trace!.steps;
    final here = steps[_index].cost ?? 0;
    final there = steps[_index + 1].cost ?? here;
    return base + math.max(0, there - here - 1) * huntCostUnit;
  }

  /// Marca a ilha [v] (vai reaparecer lá em [seconds]).
  void _mark(int v, double seconds) {
    final island = islands[v];
    addToWorld(
      LandingMark(
        ground: () => island.position,
        halfWidth: island.size.x / 2 * 0.7,
        duration: seconds,
      ),
    );
    presentation.strikeTags = {v: ('!', grafosHudDanger)};
    chaseTag
      ..next = v
      ..timeFraction = 1;
    beacon
      ..island = v
      ..color = grafosHudDanger;
  }

  /// A busca tira [step] da fronteira: o mapa e o HUD mostram a ordem, a
  /// árvore e o que ficou na fila/pilha/heap.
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

  // ---------------------------------------------------------------------------
  // Corte e espada
  // ---------------------------------------------------------------------------

  /// O player está na ilha [v] (ou perto dele, na altura do chão).
  bool _playerNear(int v) {
    final ground = islands[v].position;
    final p = player.position;
    return (p.x - ground.x).abs() <= huntSlashRange &&
        p.y <= ground.y + 4 &&
        p.y >= ground.y - 90;
  }

  /// No frame do corte: machuca quem está na frente dele, na altura do chão
  /// (pular por cima desvia).
  void _checkSlash() {
    if (_slashHit || !boss.slashActive || _index < 0) return;
    final ground = islands[_order[_index]].position;
    final p = player.position;
    final ahead = (p.x - boss.position.x) * boss.facing;
    final above = ground.y - p.y;
    if (ahead < -huntSlashBack || ahead > huntSlashReach) return;
    if (above > huntSlashHeight || above < -10) return;
    _slashHit = true;
    hurt(huntSlashDamage, 'corte do compasso', boss.facing);
  }

  /// O player levou dano durante a caçada.
  void markHit() => _tookHit = true;

  /// A espada encostou nele: na janela da emboscada, ela o pega.
  bool trySword(PositionComponent target) {
    if (target is! CartographerBoss || !ambushOpen) return false;
    final v = _order[_index];
    addToWorld(
      clips.make(GrafosClip.parry, boss.bodyCenter, scale: 2, priority: grafosPriorityHazards),
    );
    time.hitStop(0.12);
    cameraDirector
      ..shake(amplitude: 9, duration: 0.4)
      ..kickZoom(amount: 0.06, duration: 0.4);
    overlay.flash(grafosEdgePath, alpha: 0.35, duration: 0.3);
    audio.parry();
    _finish(HuntResult(island: v, ambushed: true, clean: !_tookHit));
    return true;
  }

  // ---------------------------------------------------------------------------
  // Fim
  // ---------------------------------------------------------------------------

  void _finish(HuntResult result) {
    _clear();
    onFinished?.call(result);
  }

  /// Interrompe na hora (derrota, vitória, pulo de ato).
  void abort() {
    if (_phase == HuntPhase.idle) return;
    _clear();
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
  }

  void _clear() {
    _phase = HuntPhase.idle;
    presentation
      ..clearSearch()
      ..strikeTags = {};
    hud.strip
      ..clear()
      ..hideNext = false;
    beacon.island = null;
    chaseTag.next = null;
    boss.cancelAttack();
    cameraDirector.releaseFrame();
  }
}
