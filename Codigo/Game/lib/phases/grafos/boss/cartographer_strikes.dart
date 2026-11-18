// Os golpes do Cartógrafo: cada um é um algoritmo de grafo virando ataque.
// Mesmo molde do Golpe da Raiz da Árvore — telegrafia (o mapa mostra por
// onde o golpe vai passar), liberação (ele lança), percurso (o golpe anda
// pelo grafo na ordem do algoritmo) e o desfecho (ele fica exposto).

import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/player/player.dart';
import '../audio/grafos_audio.dart';
import '../config/grafos_layout_config.dart';
import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';

enum StrikeKind {
  layerWave(
    'ONDA EM LARGURA',
    'a tinta anda em camadas d0, d1, d2... volte para onde ela ja passou',
  ),
  deepDive(
    'MERGULHO EM PROFUNDIDADE',
    'ele desce ate o fundo e volta pela pilha: saia da rota numerada',
  ),
  costWave(
    'ONDA DE CUSTO',
    'o raio cai primeiro onde custa menos: c0, c1, c2... fuja para o que ja caiu',
  ),
  finalStorm(
    'TEMPESTADE FINAL',
    'so o caminho dourado e seguro: corra por ele ate o Cartografo',
  );

  const StrikeKind(this.title, this.caption);

  final String title;
  final String caption;
}

enum StrikeStage { idle, gaze, windup, travel, aftermath }

/// Como o golpe terminou: em que ilha ele ficou exposto, por quanto tempo e
/// se o primeiro golpe da espada é crítico. Null: ele não fica exposto.
class StrikeResult {
  const StrikeResult({
    required this.island,
    required this.exposed,
    this.critical = false,
  });

  final int island;
  final double exposed;
  final bool critical;
}

class CartographerStrikes extends Component {
  CartographerStrikes({
    required this.world,
    required this.layout,
    required this.archipelago,
    required this.islands,
    required this.presentation,
    required this.boss,
    required this.player,
    required this.overlay,
    required this.dim,
    required this.time,
    required this.cameraDirector,
    required this.audio,
    required this.clips,
    required this.beacon,
    required this.hurt,
    required this.announce,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final World world;
  final GrafosLayoutConfig layout;
  final Archipelago archipelago;
  final List<GraphIsland> islands;
  final GraphPresentation presentation;
  final CartographerBoss boss;
  final Player player;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final CameraDirector cameraDirector;
  final GrafosAudio audio;
  final GrafosClips clips;
  final TargetBeacon beacon;

  /// Machuca o player (dano, motivo, direção do empurrão).
  final bool Function(int damage, String reason, double direction) hurt;

  /// Mostra um aviso curto no HUD.
  final void Function(String text) announce;

  final math.Random _random;

  /// Chamado no fim do golpe.
  void Function(StrikeResult? result)? onFinished;

  StrikeStage _stage = StrikeStage.idle;
  StrikeStage get stage => _stage;
  bool get isActive => _stage != StrikeStage.idle;

  StrikeKind? _kind;
  StrikeKind? get kind => _kind;

  double _timer = 0;
  double _t = 0;

  /// Onda: quando cada ilha entra em erupção (segundos depois da liberação).
  final Map<int, double> _eruptAt = {};
  final Set<int> _erupted = {};

  /// Erupções ativas machucando: ilha -> tempo restante.
  final Map<int, double> _active = {};

  /// Mergulho: a volta da DFS (desce e volta pela pilha).
  List<int> _tour = const [];
  int _move = 0;
  bool _moveHit = false;
  Vector2 _from = Vector2.zero();
  Vector2 _to = Vector2.zero();

  /// Tempestade Final: o caminho seguro e a ilha dele.
  List<int> _safePath = const [];
  int? _finalTarget;
  double _pulseTimer = 0;
  bool _pulseWarned = false;

  /// Momento da última liberação (para os testes e o HUD).
  int get eruptions => _erupted.length;
  Map<int, double> get schedule => _eruptAt;
  List<int> get tour => _tour;
  List<int> get safePath => _safePath;
  int? get finalTarget => _finalTarget;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  // ---------------------------------------------------------------------------
  // Começo: telegrafia
  // ---------------------------------------------------------------------------

  /// Começa [kind] com o mapa já fixado. Devolve false se o golpe não faz
  /// sentido agora (ex.: o player numa ilha isolada).
  bool begin(StrikeKind kind) {
    _kind = kind;
    _t = 0;
    _eruptAt.clear();
    _erupted.clear();
    _active.clear();
    _tour = const [];
    _safePath = const [];
    _finalTarget = null;
    presentation.clearStrike();

    final ok = switch (kind) {
      StrikeKind.layerWave => _planLayerWave(),
      StrikeKind.deepDive => _planDive(),
      StrikeKind.costWave => _planCostWave(),
      StrikeKind.finalStorm => _planFinalStorm(),
    };
    if (!ok) {
      _kind = null;
      presentation.clearStrike();
      return false;
    }

    _stage = StrikeStage.gaze;
    _timer = kind == StrikeKind.finalStorm ? strikeFinalGaze : strikeGaze;
    overlay
      ..letterbox = true
      ..mode = kind == StrikeKind.finalStorm
          ? CinematicTextMode.card
          : CinematicTextMode.banner
      ..title = kind.title
      ..caption = kind.caption
      ..flash(_color, alpha: 0.3, duration: 0.5);
    dim.target = 0.35;
    time.hitStop(0.06);
    cameraDirector
      ..frame(
        focus: Vector2(layout.orbitCenter.x, layout.orbitCenter.y - 60),
        zoom: grafosSearchZoom,
      )
      ..kickZoom(amount: 0.04, duration: 0.5);
    audio.strikeCharge();
    announce(kind.title);
    return true;
  }

  Color get _color => switch (_kind) {
    StrikeKind.layerWave => grafosEdgeBfs,
    StrikeKind.deepDive => grafosEdgeDfs,
    StrikeKind.costWave => grafosEdgeDijkstra,
    StrikeKind.finalStorm => grafosLightning,
    null => grafosEdgeBfs,
  };

  bool _planLayerWave() {
    final source = playerVertex;
    final layers = archipelago.graph.distancesFrom(source);
    if (layers.length < 2) return false;
    for (final MapEntry(key: v, value: d) in layers.entries) {
      _eruptAt[v] = d * strikeLayerInterval;
    }
    presentation.strikeTags = {
      for (final MapEntry(key: v, value: d) in layers.entries)
        v: ('d$d', grafosHudDanger),
    };
    return true;
  }

  bool _planCostWave() {
    final graph = archipelago.graph;
    final source = playerVertex;
    if (graph.neighbors(source).isEmpty) return false;
    // Tempestades novas para a onda (o Dijkstra precisa de pesos).
    presentation.storms.clear();
    final edges = graph.edges.toList()..shuffle(_random);
    for (final e in edges.take(strikeCostStorms)) {
      presentation.storms[e] = stormWeight;
    }
    presentation.showWeights = true;
    final trace = runSearch(
      graph,
      SearchKind.dijkstra,
      source,
      weightOf: presentation.weightOf,
    );
    for (final step in trace.steps) {
      _eruptAt[step.vertex] = step.cost! * strikeCostUnit;
    }
    presentation.strikeTags = {
      for (final step in trace.steps)
        step.vertex: ('c${step.cost}', grafosEdgeDijkstra),
    };
    return _eruptAt.length >= 2;
  }

  /// A volta da DFS a partir da ilha do Cartógrafo (a principal): desce por
  /// um vizinho, depois pelo vizinho dele... e, sem saída, volta pela
  /// pilha. É exatamente o caminho que a DFS faz.
  bool _planDive() {
    final graph = archipelago.graph;
    final tour = <int>[];
    final visited = <int>{};
    final order = <int, int>{};
    final treeEdges = <Edge>{};
    void visit(int v) {
      if (tour.length > strikeDiveMaxMoves) return;
      visited.add(v);
      order[v] = order.length + 1;
      tour.add(v);
      for (final n in graph.neighbors(v)) {
        if (visited.contains(n) || tour.length > strikeDiveMaxMoves) continue;
        treeEdges.add(edgeOf(v, n));
        visit(n);
        if (tour.length <= strikeDiveMaxMoves) tour.add(v);
      }
    }

    visit(0);
    if (tour.length < 3) return false;
    _tour = tour;
    presentation
      ..strikeTags = {
        for (final MapEntry(key: v, value: k) in order.entries)
          v: ('#$k', grafosEdgeDfs),
      }
      ..strikeEdges = treeEdges
      ..strikeColor = grafosEdgeDfs;
    return true;
  }

  bool _planFinalStorm() {
    final graph = archipelago.graph;
    final source = playerVertex;
    final distances = graph.distancesFrom(source);
    final far = distances.values.fold(0, math.max);
    if (far < 2) return false;
    final candidates = [
      for (final MapEntry(key: v, value: d) in distances.entries)
        if (d == math.min(far, strikeFinalDistance)) v,
    ];
    final target = candidates[_random.nextInt(candidates.length)];
    final path = graph.shortestPath(source, target);
    if (path.length < 2) return false;
    _finalTarget = target;
    _safePath = path;
    presentation
      ..path = path
      ..target = target
      ..strikeTags = {
        for (var v = 0; v < islands.length; v++)
          if (!path.contains(v)) v: ('!', grafosHudDanger),
      };
    return true;
  }

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (_stage == StrikeStage.idle) return;
    _tickActive(dt);
    switch (_stage) {
      case StrikeStage.gaze:
        _timer -= dt;
        if (_timer <= 0) _windup();
      case StrikeStage.windup:
        break;
      case StrikeStage.travel:
        _t += dt;
        switch (_kind!) {
          case StrikeKind.layerWave || StrikeKind.costWave:
            _travelWave();
          case StrikeKind.deepDive:
            _travelDive(dt);
          case StrikeKind.finalStorm:
            _travelFinal(dt);
        }
      case StrikeStage.aftermath:
        _timer -= dt;
        if (_timer <= 0) _finish(_result);
      case StrikeStage.idle:
        break;
    }
  }

  void _windup() {
    _stage = StrikeStage.windup;
    // As faixas saem para o player ver o mapa; a Tempestade Final mantém o
    // cartão até a liberação.
    if (_kind != StrikeKind.finalStorm) overlay.letterbox = false;
    boss.attack(onRelease: _release);
  }

  void _release() {
    if (_stage != StrikeStage.windup) return;
    _stage = StrikeStage.travel;
    _t = 0;
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    time.hitStop(0.07);
    final at = Vector2(boss.position.x, boss.position.y);
    world.add(clips.make(GrafosClip.ring, at, scale: 3, priority: grafosPriorityHazards));
    world.add(clips.make(GrafosClip.splash, boss.bodyCenter, scale: 2.5, priority: grafosPriorityHazards));
    cameraDirector
      ..shake(amplitude: 7, duration: 0.4)
      ..punch(Vector2(0, 1), amount: 10);
    audio.shock();
    switch (_kind!) {
      case StrikeKind.deepDive:
        _move = 0;
        _startMove();
      case StrikeKind.finalStorm:
        _pulseTimer = strikeFinalPulse * 0.6;
        _pulseWarned = false;
        beacon
          ..island = _finalTarget
          ..color = grafosHudDanger;
        _blinkBossTo(_finalTarget!);
        announce('CORRA PELO CAMINHO DOURADO!');
      case StrikeKind.layerWave || StrikeKind.costWave:
        break;
    }
  }

  // --- Ondas -----------------------------------------------------------------

  void _travelWave() {
    for (final MapEntry(key: v, value: at) in _eruptAt.entries) {
      if (_erupted.contains(v) || _t < at) continue;
      _erupted.add(v);
      _erupt(v);
    }
    final last = _eruptAt.values.fold(0.0, math.max);
    if (_t >= last + strikeEruptWindow + 0.5) {
      _aftermath(
        const StrikeResult(island: 0, exposed: strikeExposedDuration),
        landOnCenter: true,
      );
    }
  }

  void _erupt(int v) {
    final ground = islands[v].position;
    final lightning = _kind == StrikeKind.costWave;
    world.add(
      clips.make(
        lightning ? GrafosClip.bolt : GrafosClip.geyser,
        ground,
        scale: lightning ? 2.2 : 1.7,
        priority: grafosPriorityHazards,
      ),
    );
    world.add(clips.make(GrafosClip.ring, ground, scale: 1.4, priority: grafosPriorityHazards));
    _active[v] = strikeEruptWindow;
    presentation.strikeDone.add(v);
    if (lightning) {
      audio.lightningStrike();
    } else {
      audio.geyser();
    }
    cameraDirector.shake(amplitude: 3, duration: 0.2);
  }

  void _tickActive(double dt) {
    if (_active.isEmpty) return;
    final done = <int>[];
    for (final entry in _active.entries) {
      final v = entry.key;
      if (_onIsland(v)) {
        final away = player.position.x < islands[v].position.x ? -1.0 : 1.0;
        hurt(strikeDamage, _kind?.title.toLowerCase() ?? 'golpe', away);
      }
      _active[v] = entry.value - dt;
      if (_active[v]! <= 0) done.add(v);
    }
    for (final v in done) {
      _active.remove(v);
    }
  }

  /// O player está em cima (ou logo acima) da ilha [v].
  bool _onIsland(int v) {
    final island = islands[v];
    if (!island.isSolid) return false;
    final g = island.position;
    final p = player.position;
    return (p.x - g.x).abs() <= island.size.x / 2 + 6 &&
        p.y <= g.y + 4 &&
        p.y >= g.y - 120;
  }

  // --- Mergulho ----------------------------------------------------------------

  void _startMove() {
    final from = _tour[_move];
    final to = _tour[_move + 1];
    _from = _diveSpot(from);
    _to = _diveSpot(to);
    _t = 0;
    _moveHit = false;
    boss
      ..show(CartographerPose.hovering)
      ..attack(onRelease: () {});
    audio.diveDash();
  }

  Vector2 _diveSpot(int v) {
    final g = islands[v].position;
    return Vector2(g.x, g.y - 6);
  }

  void _travelDive(double dt) {
    final k = (_t / strikeDiveStep).clamp(0.0, 1.0);
    final ease = k * k * (3 - 2 * k);
    final at = _from + (_to - _from) * ease;
    at.y -= math.sin(k * math.pi) * 70;
    boss.pinTo(at);
    if (!_moveHit &&
        boss.bodyCenter.distanceTo(player.position - Vector2(0, 26)) <
            strikeDiveContact) {
      _moveHit = true;
      hurt(strikeDamage, 'mergulho', player.position.x < at.x ? -1 : 1);
    }
    if (k < 1) return;

    final v = _tour[_move + 1];
    world.add(clips.make(GrafosClip.splash, islands[v].position - Vector2(0, 20), scale: 2.2, priority: grafosPriorityHazards));
    world.add(clips.make(GrafosClip.geyser, islands[v].position, scale: 1.1, priority: grafosPriorityHazards));
    _active[v] = strikeEruptWindow * 0.6;
    cameraDirector.shake(amplitude: 4, duration: 0.2);
    audio.geyser();
    // Passou pela última vez por essa ilha: ela fica segura.
    if (!_tour.skip(_move + 2).contains(v)) presentation.strikeDone.add(v);
    _move++;
    if (_move + 1 < _tour.length) {
      _startMove();
      return;
    }
    // Chegou ao fim da volta: tonto, no chão da última ilha.
    presentation.strikeDone.addAll(_tour);
    _aftermath(
      StrikeResult(island: v, exposed: strikeExposedDuration + 0.6),
      landOnCenter: false,
    );
  }

  // --- Tempestade Final ------------------------------------------------------

  void _travelFinal(double dt) {
    _pulseTimer -= dt;
    if (!_pulseWarned && _pulseTimer <= strikeFinalWarning) {
      _pulseWarned = true;
      audio.lightningCharge();
    }
    if (_pulseTimer <= 0) {
      _pulseTimer = strikeFinalPulse;
      _pulseWarned = false;
      for (var v = 0; v < islands.length; v++) {
        if (_safePath.contains(v)) continue;
        world.add(clips.make(GrafosClip.bolt, islands[v].position, scale: 2.2, priority: grafosPriorityHazards));
        _active[v] = strikeEruptWindow * 0.7;
      }
      audio.lightningStrike();
      overlay.flash(grafosLightning, alpha: 0.2, duration: 0.25);
      cameraDirector.shake(amplitude: 5, duration: 0.3);
    }
    if (_t >= strikeFinalDuration) {
      announce('ELE ESCAPOU DA TEMPESTADE');
      beacon.island = null;
      _finish(null);
    }
  }

  /// Chamado pelo diretor quando o player pousa numa ilha.
  void onPlayerLanded(int index) {
    if (_kind != StrikeKind.finalStorm || _stage != StrikeStage.travel) return;
    if (index != _finalTarget) return;
    beacon.island = null;
    _finish(
      StrikeResult(
        island: index,
        exposed: strikeFinalExposed,
        critical: true,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Fim
  // ---------------------------------------------------------------------------

  StrikeResult? _result;

  void _aftermath(StrikeResult result, {required bool landOnCenter}) {
    _stage = StrikeStage.aftermath;
    _timer = 0.5;
    _result = result;
    if (landOnCenter) {
      final g = islands[result.island].position;
      boss
        ..cancelAttack()
        ..anchorPoint.setValues(g.x, g.y - 4);
    }
  }

  void _finish(StrikeResult? result) {
    _stage = StrikeStage.idle;
    _active.clear();
    presentation.clearStrike();
    if (_kind == StrikeKind.costWave) presentation.clearStorms();
    _kind = null;
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    cameraDirector.releaseFrame();
    onFinished?.call(result);
  }

  /// Interrompe na hora (derrota, vitória, pulo de ato).
  void abort() {
    if (_stage == StrikeStage.idle) return;
    _stage = StrikeStage.idle;
    _active.clear();
    _kind = null;
    presentation.clearStrike();
    beacon.island = null;
    boss.cancelAttack();
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
  }

  void _blinkBossTo(int island) {
    final g = islands[island].position;
    boss
      ..cancelAttack()
      ..teleportTo(Vector2(g.x, g.y - 70))
      ..show(CartographerPose.hovering);
    audio.teleport();
  }
}
