// Os golpes do Cartógrafo: projéteis que correm pelo grafo na ordem de um
// algoritmo e o mergulho dele de ilha em ilha. Mesmo molde do Golpe da
// Raiz da Árvore — telegrafia (o mapa mostra por onde o golpe vai passar),
// liberação (ele lança), percurso (o golpe anda pelo grafo) e desfecho
// (ele mergulha e fica exposto; quem passou sem levar dano ganha o
// crítico, e quem apara um mergulho no pouso também).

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
import '../hazards/ink_shard.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';

enum StrikeKind {
  branchVolley(
    'LEQUE EM LARGURA',
    'os estilhacos se dividem em cada ilha, camada por camada · desvie ou corte',
  ),
  deepDive(
    'MERGULHO EM PROFUNDIDADE',
    'ele mergulha pela DFS com o vento · apare com a espada no pouso',
  ),
  costBarrage(
    'BOMBARDEIO DE CUSTO',
    'as bombas caem na ordem do Dijkstra · tempestades atrasam · estoure no ar',
  ),
  finalDive(
    'MERGULHO FINAL',
    'ele mergulha na sua ilha · apare um pouso com a espada',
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
    this.parried = false,
  });

  final int island;
  final double exposed;
  final bool critical;

  /// A espada aparou um mergulho.
  final bool parried;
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

  /// Golpes que já tiveram o cartão com a regra (só a primeira vez).
  final Set<StrikeKind> _explained = {};

  double _timer = 0;
  double _t = 0;
  double _gazeTotal = strikeGaze;

  /// Ilha de onde o golpe sai.
  int _source = 0;
  int get source => _source;

  /// Ilha sobre a qual ele está durante o golpe (para a sombra).
  int? _bossIsland;
  int? get bossIsland => _bossIsland;

  /// O player levou dano durante este golpe (perde o crítico).
  bool _tookHit = false;
  bool get tookHit => _tookHit;

  /// Projéteis do golpe no ar.
  final List<InkShard> _shards = [];
  Iterable<InkShard> get shards => _shards;

  /// Projéteis a caminho de cada ilha (a marca dela fica vermelha).
  final Map<int, int> _incoming = {};

  // --- Mergulho ---------------------------------------------------------------

  bool _diving = false;
  bool _holding = false;
  double _diveT = 0;
  double _crouch = strikeDiveCrouch;
  double _hold = 0;
  int _diveTo = 0;
  bool _diveHit = false;
  Vector2 _diveStart = Vector2.zero();
  void Function()? _afterDive;
  int _dives = 0;

  /// Mergulhos completos neste golpe.
  int get dives => _dives;

  /// No pouso: a espada apara o mergulho.
  bool get canParry => _diving && _holding;

  /// Ilha para onde ele está mergulhando (ou onde pousou).
  int? get diveTarget => _diving ? _diveTo : null;
  bool get isDiving => _diving;

  // --- Leque em Largura -------------------------------------------------

  Map<int, int> _layers = const {};
  Map<int, int> get layers => _layers;
  final Map<int, List<int>> _children = {};
  Map<int, List<int>> get volleyTree => _children;
  int _volleysFired = 0;
  int get volleysFired => _volleysFired;
  bool _ending = false;

  // --- Mergulho em Profundidade --------------------------------------------

  List<int> _tour = const [];
  final Map<int, int> _order = {};
  List<int> get tour => _tour;
  int _move = 0;
  int get diveMove => _move;

  // --- Bombardeio de Custo -----------------------------------------------

  /// (lançamento, ilha, custo), em ordem de lançamento.
  final List<(double, int, int)> _bombs = [];
  List<(double, int, int)> get bombs => _bombs;
  int _nextBomb = 0;
  final Set<int> _bombed = {};
  Set<int> get bombed => _bombed;

  // --- Mergulho Final ------------------------------------------------------

  int _finalLeft = 0;

  /// Ilha que a seta do HUD aponta no Mergulho Final.
  int? get finalTarget => _kind == StrikeKind.finalDive
      ? (_diving ? _diveTo : _bossIsland)
      : null;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  // ---------------------------------------------------------------------------
  // Começo: telegrafia
  // ---------------------------------------------------------------------------

  /// Começa [kind] com o mapa já fixado; [bossIsland] é onde ele está.
  /// Devolve false se o golpe não faz sentido agora (ex.: o player numa
  /// ilha isolada).
  bool begin(StrikeKind kind, {int bossIsland = 0}) {
    _kind = kind;
    _t = 0;
    _reset();
    _bossIsland = bossIsland;

    final ok = switch (kind) {
      StrikeKind.branchVolley => _planVolley(bossIsland),
      StrikeKind.deepDive => _planDive(bossIsland),
      StrikeKind.costBarrage => _planBarrage(bossIsland),
      StrikeKind.finalDive => _planFinal(),
    };
    if (!ok) {
      _kind = null;
      _reset();
      return false;
    }

    // O cartão com a regra só na primeira vez; depois, só o nome.
    final first = _explained.add(kind) || kind == StrikeKind.finalDive;
    _stage = StrikeStage.gaze;
    _gazeTotal = kind == StrikeKind.finalDive
        ? strikeFinalGaze
        : first
        ? strikeGaze
        : strikeGazeShort;
    _timer = _gazeTotal;
    if (first) {
      overlay
        ..letterbox = true
        ..mode = kind == StrikeKind.finalDive
            ? CinematicTextMode.card
            : CinematicTextMode.banner
        ..title = kind.title
        ..caption = kind.caption;
    }
    overlay.flash(_color, alpha: 0.3, duration: 0.5);
    dim.target = first ? 0.35 : 0.15;
    time.hitStop(0.06);
    // O mapa inteiro só por um instante; depois a câmera volta ao player.
    cameraDirector
      ..frame(
        focus: Vector2(layout.orbitCenter.x, layout.orbitCenter.y - 60),
        zoom: grafosSearchZoom,
      )
      ..kickZoom(amount: 0.04, duration: 0.5);
    audio.strikeCharge();
    announce(kind.title);
    _refreshTags();
    return true;
  }

  void _reset() {
    _clearShards();
    _incoming.clear();
    _diving = false;
    _holding = false;
    _afterDive = null;
    _dives = 0;
    _layers = const {};
    _children.clear();
    _volleysFired = 0;
    _ending = false;
    _tour = const [];
    _order.clear();
    _move = 0;
    _bombs.clear();
    _nextBomb = 0;
    _bombed.clear();
    _finalLeft = 0;
    _tookHit = false;
    presentation.clearStrike();
  }

  Color get _color => switch (_kind) {
    StrikeKind.branchVolley => grafosEdgeBfs,
    StrikeKind.deepDive => grafosEdgeDfs,
    StrikeKind.costBarrage => grafosLightning,
    StrikeKind.finalDive => grafosHudDanger,
    null => grafosEdgeBfs,
  };

  /// Leque em Largura: ele salta para uma ilha a 2–3 saltos do player e a
  /// árvore da BFS a partir dela diz por onde os estilhaços se dividem.
  bool _planVolley(int bossIsland) {
    final graph = archipelago.graph;
    final fromPlayer = graph.distancesFrom(playerVertex);
    final candidates = [
      for (final MapEntry(key: v, value: d) in fromPlayer.entries)
        if (d >= 2 && d <= 3 && graph.degree(v) >= 2) v,
    ];
    final source = candidates.isEmpty
        ? bossIsland
        : candidates[_random.nextInt(candidates.length)];
    final layers = graph.distancesFrom(source);
    if (layers.values.fold(0, math.max) < 1) return false;
    _source = source;
    _layers = layers;
    for (final MapEntry(key: v, value: d) in layers.entries) {
      if (d == 0) continue;
      // Pai na BFS: o vizinho da camada anterior mais perto em x.
      final parents = [
        for (final u in graph.neighbors(v))
          if (layers[u] == d - 1) u,
      ]..sort(
          (a, b) => (islands[a].position.x - islands[v].position.x)
              .abs()
              .compareTo((islands[b].position.x - islands[v].position.x).abs()),
        );
      if (parents.isEmpty) continue;
      _children.putIfAbsent(parents.first, () => []).add(v);
    }
    presentation
      ..strikeEdges = {
        for (final MapEntry(key: p, value: cs) in _children.entries)
          for (final c in cs) edgeOf(p, c),
      }
      ..strikeColor = grafosEdgeBfs;
    _blinkBossTo(source);
    return true;
  }

  /// Mergulho em Profundidade: a volta da DFS a partir da ilha dele, pelas
  /// arestas de saída (a favor do vento). Desce por um vizinho, depois pelo
  /// vizinho dele... e, sem saída, volta pela pilha.
  bool _planDive(int bossIsland) {
    final graph = archipelago.graph;
    final tour = <int>[];
    final visited = <int>{};
    final treeEdges = <Edge>{};
    void visit(int v) {
      if (tour.length > strikeDiveMaxMoves) return;
      visited.add(v);
      _order[v] = _order.length + 1;
      tour.add(v);
      for (final n in graph.neighbors(v)) {
        if (visited.contains(n) || tour.length > strikeDiveMaxMoves) continue;
        treeEdges.add(edgeOf(v, n));
        visit(n);
        if (tour.length <= strikeDiveMaxMoves) tour.add(v);
      }
    }

    visit(bossIsland);
    if (tour.length < 3) return false;
    _source = bossIsland;
    _tour = tour;
    presentation
      ..strikeEdges = treeEdges
      ..strikeColor = grafosEdgeDfs;
    return true;
  }

  /// Bombardeio de Custo: tempestades novas e o Dijkstra a partir da ilha
  /// dele marca quando cada bomba cai.
  bool _planBarrage(int bossIsland) {
    final graph = archipelago.graph;
    if (graph.neighbors(bossIsland).isEmpty) return false;
    _source = bossIsland;
    presentation.storms.clear();
    final edges = graph.edges.toList()..shuffle(_random);
    for (final e in edges.take(strikeBarrageStorms)) {
      presentation.storms[e] = stormWeight;
    }
    presentation.showWeights = true;
    final trace = runSearch(
      graph,
      SearchKind.dijkstra,
      bossIsland,
      weightOf: presentation.weightOf,
    );
    for (final step in trace.steps) {
      if (step.vertex == bossIsland) continue;
      final land = strikeBarrageLead + step.cost! * strikeBarrageUnit;
      _bombs.add((land - strikeBombFlight, step.vertex, step.cost!));
    }
    _bombs.sort((a, b) => a.$1.compareTo(b.$1));
    return _bombs.length >= 2;
  }

  /// Mergulho Final: ele espera na ilha principal e mergulha no player.
  bool _planFinal() {
    if (archipelago.graph.vertexCount < 2) return false;
    _source = _bossIsland ?? 0;
    _finalLeft = strikeFinalDives;
    return true;
  }

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    _shards.removeWhere((s) => s.isDone);
    _checkShards();
    if (_stage == StrikeStage.idle) return;
    if (_diving) _tickDive(dt);
    if (_stage == StrikeStage.idle) return;
    switch (_stage) {
      case StrikeStage.gaze:
        _timer -= dt;
        if (_gazeTotal - _timer >= strikeMapView) _follow();
        if (_timer <= 0) _windup();
      case StrikeStage.windup:
        _follow();
      case StrikeStage.travel:
        _t += dt;
        _follow();
        switch (_kind!) {
          case StrikeKind.branchVolley:
            _travelVolley();
          case StrikeKind.costBarrage:
            _travelBarrage();
          case StrikeKind.deepDive || StrikeKind.finalDive:
            break;
        }
        _refreshTags();
      case StrikeStage.aftermath:
        _timer -= dt;
        if (_timer <= 0) _finish(_result);
      case StrikeStage.idle:
        break;
    }
  }

  /// A câmera segue o player, puxando para ele (o boss).
  void _follow() {
    final focus = (player.position + boss.position)..scale(0.5);
    cameraDirector.frame(
      focus: focus,
      weight: strikeCameraLean,
      zoom: strikeCameraZoom,
    );
  }

  void _windup() {
    _stage = StrikeStage.windup;
    // As faixas saem para o player ver o mapa; o Mergulho Final mantém o
    // cartão até a liberação.
    if (_kind != StrikeKind.finalDive) {
      overlay
        ..letterbox = false
        ..title = ''
        ..caption = '';
    }
    dim.target = 0;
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
    time.hitStop(0.07);
    world.add(
      clips.make(
        GrafosClip.ring,
        boss.position.clone(),
        scale: 3,
        priority: grafosPriorityHazards,
      ),
    );
    cameraDirector
      ..shake(amplitude: 7, duration: 0.4)
      ..punch(Vector2(0, 1), amount: 10);
    audio.shock();
    switch (_kind!) {
      case StrikeKind.branchVolley:
        announce('DESVIE OU CORTE OS ESTILHACOS!');
      case StrikeKind.deepDive:
        _move = 0;
        _diveAlongTour();
      case StrikeKind.costBarrage:
        announce('AS BOMBAS VEM NA ORDEM DO CUSTO!');
      case StrikeKind.finalDive:
        beacon
          ..island = _bossIsland
          ..color = grafosHudDanger;
        _nextFinalDive();
    }
  }

  // --- Mergulho (o motor dos quatro golpes) ---------------------------------

  /// Ele agacha mirando a ilha [to] (marca vermelha no chão), salta num
  /// arco e pousa: o pouso machuca quem está perto e solta estilhaços
  /// rasantes para os dois lados. Depois do pouso vem uma brecha curta em
  /// que a espada o apara; sem aparo, [then] continua o golpe.
  void _dive(
    int to, {
    double crouch = strikeDiveCrouch,
    required void Function() then,
  }) {
    _diving = true;
    _holding = false;
    _diveT = 0;
    _crouch = crouch;
    _diveTo = to;
    _diveHit = false;
    _afterDive = then;
    _diveStart = boss.position.clone();
    final island = islands[to];
    boss
      ..cancelAttack()
      ..show(CartographerPose.diving)
      ..diveFrame = cartographerDiveCrouch
      ..pinTo(_diveStart)
      ..faceDirection(island.position.x - _diveStart.x);
    world.add(
      LandingMark(
        ground: () => island.position,
        halfWidth: island.size.x / 2 * 0.6,
        duration: crouch + strikeDiveFlight,
      ),
    );
  }

  void _tickDive(double dt) {
    _diveT += dt;
    final target = islands[_diveTo].position;
    if (_holding) {
      boss.pinTo(target);
      _hold -= dt;
      if (_hold <= 0) {
        _holding = false;
        _diving = false;
        _dives++;
        final then = _afterDive;
        _afterDive = null;
        then?.call();
      }
      return;
    }
    if (_diveT < _crouch) {
      boss
        ..pinTo(_diveStart)
        ..diveFrame = cartographerDiveCrouch;
      return;
    }
    if (_diveT - dt < _crouch) audio.diveDash();
    final k = ((_diveT - _crouch) / strikeDiveFlight).clamp(0.0, 1.0);
    final ease = k * k * (3 - 2 * k);
    final at = _diveStart + (target - _diveStart) * ease;
    at.y -= math.sin(k * math.pi) * strikeDiveArc;
    boss
      ..pinTo(at)
      ..faceDirection(target.x - _diveStart.x)
      ..diveFrame = k < 0.45 ? cartographerDiveLeap : cartographerDiveStretch;
    if (!_diveHit &&
        boss.bodyCenter.distanceTo(_playerBody()) < strikeDiveContact) {
      _diveHit = true;
      _hurt('mergulho', player.position.x < at.x ? -1 : 1);
    }
    if (k < 1) return;
    _land();
  }

  void _land() {
    final v = _diveTo;
    final ground = islands[v].position;
    _bossIsland = v;
    boss
      ..pinTo(ground)
      ..diveFrame = cartographerDiveLand;
    world.add(
      clips.make(GrafosClip.impact, ground + Vector2(0, 2), scale: 1.2, priority: grafosPriorityHazards),
    );
    world.add(
      clips.make(GrafosClip.ring, ground, scale: 1.6, priority: grafosPriorityHazards),
    );
    cameraDirector.shake(amplitude: 6, duration: 0.25);
    audio.geyser();
    // Quem está perto do pouso leva o impacto.
    final p = player.position;
    if (_onIsland(v) && (p.x - ground.x).abs() < strikeDiveImpactRadius) {
      _hurt('pouso do mergulho', p.x < ground.x ? -1 : 1);
    }
    // Estilhaços rasantes para os dois lados: pule por cima.
    for (final dir in const [-1.0, 1.0]) {
      for (var i = 0; i < strikeDiveShards; i++) {
        _addShard(
          InkShard.straight(
            clips: clips,
            from: ground + Vector2(dir * 24, -14.0 - i * 18),
            velocity: Vector2(dir * strikeDiveShardSpeed * (1 - i * 0.2), 0),
            duration: strikeDiveShardLife,
          ),
        );
      }
    }
    audio.shardFire();
    _holding = true;
    _hold = strikeDiveHold;
  }

  /// A espada encostou nele: no pouso, apara o mergulho.
  bool _parry() {
    if (!canParry) return false;
    final v = _diveTo;
    _holding = false;
    _diving = false;
    _afterDive = null;
    world.add(
      clips.make(GrafosClip.parry, boss.bodyCenter, scale: 2, priority: grafosPriorityHazards),
    );
    time.hitStop(0.12);
    cameraDirector
      ..shake(amplitude: 9, duration: 0.4)
      ..kickZoom(amount: 0.06, duration: 0.4);
    overlay.flash(grafosEdgePath, alpha: 0.35, duration: 0.3);
    audio.parry();
    announce('APARADO! ELE ESTA TONTO');
    _finish(
      StrikeResult(
        island: v,
        exposed: _kind == StrikeKind.finalDive
            ? strikeFinalExposed
            : strikeParryExposed,
        critical: true,
        parried: true,
      ),
    );
    return true;
  }

  /// Fim do golpe: ele mergulha em [island] e cai exausto lá.
  void _endWithDive(int island) {
    _ending = true;
    _dive(
      island,
      then: () => _aftermath(
        StrikeResult(
          island: island,
          exposed: strikeExposedDuration,
          critical: !_tookHit,
        ),
      ),
    );
  }

  // --- Leque em Largura --------------------------------------------------

  void _travelVolley() {
    while (_volleysFired < strikeVolleyStarts.length &&
        _t >= strikeVolleyStarts[_volleysFired]) {
      _volleysFired++;
      boss.attack(onRelease: () {});
      world.add(
        clips.make(GrafosClip.ring, islands[_source].position, scale: 2, priority: grafosPriorityHazards),
      );
      _branchFrom(_source);
    }
    if (_ending || _diving) return;
    if (_volleysFired < strikeVolleyStarts.length || _shards.isNotEmpty) {
      return;
    }
    // Sem estilhaços, ele mergulha exausto a um salto do player: o vizinho
    // dele na camada anterior (mais perto da origem do leque).
    final here = playerVertex;
    final d = _layers[here];
    var rest = here;
    if (d != null && d > 0) {
      for (final n in archipelago.graph.neighbors(here)) {
        if (_layers[n] == d - 1) {
          rest = n;
          break;
        }
      }
    }
    _endWithDive(rest);
  }

  /// Um estilhaço sai de [v] para cada filho dela na árvore da BFS; ao
  /// chegar, ele se divide de novo.
  void _branchFrom(int v) {
    final kids = _children[v];
    if (kids == null || kids.isEmpty) return;
    for (final child in kids) {
      _incoming[child] = (_incoming[child] ?? 0) + 1;
      _addShard(
        InkShard.flight(
          clips: clips,
          from: _standBody(v),
          to: _standBody(child),
          duration: strikeVolleyHop,
          arc: strikeVolleyArc,
          onArrive: () {
            _incoming[child] = math.max(0, (_incoming[child] ?? 1) - 1);
            if (_stage != StrikeStage.travel) return;
            world.add(
              clips.make(GrafosClip.splash, _standBody(child), scale: 1.1, priority: grafosPriorityHazards),
            );
            _branchFrom(child);
          },
          onPopped: () =>
              _incoming[child] = math.max(0, (_incoming[child] ?? 1) - 1),
        ),
      );
    }
    audio
      ..shardFire()
      ..searchStep(_layers[v] ?? 0);
  }

  // --- Mergulho em Profundidade -------------------------------------------

  void _diveAlongTour() {
    if (_move + 1 >= _tour.length) {
      // Fim da volta: tonto, no chão da última ilha.
      presentation.strikeDone.addAll(_tour);
      _aftermath(
        StrikeResult(
          island: _tour.last,
          exposed: strikeExposedDuration,
          critical: !_tookHit,
        ),
      );
      return;
    }
    _dive(
      _tour[_move + 1],
      then: () {
        final v = _tour[_move + 1];
        // Passou pela última vez por essa ilha: ela fica segura.
        if (!_tour.skip(_move + 2).contains(v)) presentation.strikeDone.add(v);
        _move++;
        _diveAlongTour();
      },
    );
  }

  // --- Bombardeio de Custo -----------------------------------------------

  void _travelBarrage() {
    while (_nextBomb < _bombs.length && _bombs[_nextBomb].$1 <= _t) {
      final (_, v, _) = _bombs[_nextBomb++];
      _launchBomb(v);
    }
    if (_ending || _diving) return;
    if (_nextBomb < _bombs.length || _shards.any((s) => s.bomb)) return;
    // Fim das bombas: ele mergulha na ilha do player.
    announce('ELE MERGULHA! APARE NO POUSO');
    _endWithDive(playerVertex);
  }

  void _launchBomb(int v) {
    final island = islands[v];
    final mark = LandingMark(
      ground: () => island.position,
      halfWidth: island.size.x / 2,
      duration: strikeBombFlight,
    );
    world.add(mark);
    _incoming[v] = (_incoming[v] ?? 0) + 1;
    boss.attack(onRelease: () {});
    _addShard(
      InkShard.flight(
        clips: clips,
        from: boss.handPosition,
        to: island.position - Vector2(0, 12),
        duration: strikeBombFlight,
        arc: strikeBombArc,
        bomb: true,
        onArrive: () {
          _incoming[v] = math.max(0, (_incoming[v] ?? 1) - 1);
          if (_stage != StrikeStage.travel) return;
          _bombLands(v);
        },
        onPopped: () {
          _incoming[v] = math.max(0, (_incoming[v] ?? 1) - 1);
          mark.removeFromParent();
        },
      ),
    );
    audio.bombWhistle();
  }

  void _bombLands(int v) {
    final ground = islands[v].position;
    _bombed.add(v);
    presentation.strikeDone.add(v);
    world.add(clips.make(GrafosClip.bolt, ground, scale: 2.0, priority: grafosPriorityHazards));
    world.add(clips.make(GrafosClip.ring, ground, scale: 1.8, priority: grafosPriorityHazards));
    audio.lightningStrike();
    cameraDirector.shake(amplitude: 4, duration: 0.2);
    if (_onIsland(v)) {
      _hurt('bombardeio de custo', player.position.x < ground.x ? -1 : 1);
    }
  }

  // --- Mergulho Final -------------------------------------------------------

  void _nextFinalDive() {
    if (_finalLeft <= 0) {
      // Cinco mergulhos sem aparo: ele cai exausto onde pousou.
      final v = _bossIsland ?? 0;
      _aftermath(StrikeResult(island: v, exposed: strikeExposedDuration));
      return;
    }
    _finalLeft--;
    final target = playerVertex;
    beacon.island = target;
    _dive(
      target,
      crouch: strikeFinalCrouch,
      then: _nextFinalDive,
    );
  }

  // ---------------------------------------------------------------------------
  // Projéteis
  // ---------------------------------------------------------------------------

  void _addShard(InkShard shard) {
    _shards.add(shard);
    world.add(shard);
  }

  void _checkShards() {
    final body = _playerBody();
    // Cópia: um dano que derruba o player interrompe o golpe e limpa a
    // lista.
    for (final shard in _shards.toList()) {
      if (!shard.hits(body)) continue;
      shard.pop();
      _hurt(shard.bomb ? 'bomba' : 'estilhaco', shard.position.x < player.position.x ? 1 : -1);
      if (_stage == StrikeStage.idle) return;
    }
  }

  void _clearShards() {
    for (final s in _shards) {
      s.pop(splash: false);
    }
    _shards.clear();
  }

  // ---------------------------------------------------------------------------
  // Marcas nas ilhas
  // ---------------------------------------------------------------------------

  void _refreshTags() {
    final incoming = {
      for (final MapEntry(key: v, value: n) in _incoming.entries)
        if (n > 0) v,
    };
    switch (_kind) {
      case StrikeKind.branchVolley:
        // Toda ilha mostra a camada; vermelha quando um estilhaço vem aí.
        presentation.strikeTags = {
          for (final MapEntry(key: v, value: d) in _layers.entries)
            v: ('d$d', incoming.contains(v) ? grafosHudDanger : grafosEdgeBfs),
        };
      case StrikeKind.deepDive:
        // Só a próxima ilha da volta (#n, ou VOLTA pela pilha).
        final next = _move + 1 < _tour.length ? _tour[_move + 1] : null;
        if (next == null) {
          presentation.strikeTags = {};
        } else {
          final back = _tour.take(_move + 1).contains(next);
          presentation.strikeTags = {
            next: (back ? 'VOLTA' : '#${_order[next]}', grafosEdgeDfs),
          };
        }
      case StrikeKind.costBarrage:
        presentation.strikeTags = {
          for (final (_, v, cost) in _bombs)
            if (!_bombed.contains(v))
              v: ('c$cost', incoming.contains(v) ? grafosHudDanger : grafosLightning),
        };
      case StrikeKind.finalDive:
        presentation.strikeTags = {
          if (_diving) _diveTo: ('!', grafosHudDanger),
        };
      case null:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Espada
  // ---------------------------------------------------------------------------

  /// A espada encostou em [target] durante o golpe. Devolve true se o golpe
  /// tratou o contato.
  bool trySword(PositionComponent target) {
    if (_stage != StrikeStage.travel) return false;
    if (target is CartographerBoss) return _parry();
    return false;
  }

  // ---------------------------------------------------------------------------
  // Fim
  // ---------------------------------------------------------------------------

  StrikeResult? _result;

  void _aftermath(StrikeResult result) {
    _stage = StrikeStage.aftermath;
    _timer = 0.4;
    _result = result;
  }

  void _finish(StrikeResult? result) {
    final kind = _kind;
    _stage = StrikeStage.idle;
    _clearShards();
    _incoming.clear();
    _diving = false;
    _holding = false;
    presentation.clearStrike();
    if (kind == StrikeKind.costBarrage) presentation.clearStorms();
    _kind = null;
    beacon.island = null;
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
    final kind = _kind;
    _stage = StrikeStage.idle;
    _clearShards();
    _incoming.clear();
    _diving = false;
    _holding = false;
    _afterDive = null;
    _kind = null;
    presentation.clearStrike();
    if (kind == StrikeKind.costBarrage) presentation.clearStorms();
    beacon.island = null;
    boss.cancelAttack();
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
  }

  // ---------------------------------------------------------------------------
  // Auxiliares
  // ---------------------------------------------------------------------------

  bool _hurt(String reason, double direction) {
    final hit = hurt(strikeDamage, reason, direction);
    if (hit) _tookHit = true;
    return hit;
  }

  Vector2 _playerBody() => player.position - Vector2(0, 26);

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

  /// Altura do corpo do player de pé na ilha [v].
  Vector2 _standBody(int v) {
    final g = islands[v].position;
    return Vector2(g.x, g.y - 26);
  }

  void _blinkBossTo(int island) {
    _bossIsland = island;
    final g = islands[island].position;
    boss
      ..cancelAttack()
      ..teleportTo(Vector2(g.x, g.y - cartographerHoverHeight))
      ..show(CartographerPose.hovering);
    audio.teleport();
  }
}
