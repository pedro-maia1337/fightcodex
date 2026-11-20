// Os feitiços do Cartógrafo que não são rotas: o Traçado (o golpe-
// assinatura: um rio de tinta percorre o arquipélago na ordem da busca do
// ato e cada ilha explode quando ele chega) e o Mergulho (mergulhos com
// alvo e tempo sorteados, para testar a reação). Mesmo molde do Golpe da
// Raiz da Árvore — telegrafia, liberação (ele conjura), percurso e desfecho
// (ele fica exposto; quem passou sem levar dano, ou aparou um mergulho,
// ganha o crítico).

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
  /// O nome e a regra dependem da busca: ver [traceTitle] e [traceCaption].
  trace('TRACADO', ''),
  dive(
    'MERGULHO',
    'ele mergulha sem aviso na sua ilha ou numa vizinha · desvie ou apare no pouso',
  );

  const StrikeKind(this.title, this.caption);

  final String title;
  final String caption;
}

/// Nome do Traçado com a busca [search].
String traceTitle(SearchKind search) => switch (search) {
  SearchKind.bfs => 'TRACADO EM LARGURA',
  SearchKind.dfs => 'TRACADO EM PROFUNDIDADE',
  SearchKind.dijkstra => 'TRACADO DO MENOR CUSTO',
};

/// A regra do Traçado com a busca [search].
String traceCaption(SearchKind search) => switch (search) {
  SearchKind.bfs =>
    'a tinta se espalha camada por camada · pise onde ela ja passou',
  SearchKind.dfs =>
    'a tinta desce fundo antes de voltar · pise onde ela ja passou',
  SearchKind.dijkstra => 'a tinta segue o menor custo · a tempestade a atrasa',
};

enum StrikeStage { idle, gaze, windup, travel, aftermath }

/// Como o golpe terminou: em que ilha ele ficou exposto, por quanto tempo e
/// se o primeiro golpe da espada é crítico.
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
  void Function(StrikeResult result)? onFinished;

  StrikeStage _stage = StrikeStage.idle;
  StrikeStage get stage => _stage;
  bool get isActive => _stage != StrikeStage.idle;

  StrikeKind? _kind;
  StrikeKind? get kind => _kind;

  /// Busca do Traçado (a do ato).
  SearchKind _search = SearchKind.bfs;
  SearchKind get search => _search;

  /// Nome e regra do golpe em andamento (o Traçado muda com a busca).
  String get title => switch (_kind) {
    StrikeKind.trace => traceTitle(_search),
    final StrikeKind kind => kind.title,
    null => 'GOLPE',
  };
  String get caption => switch (_kind) {
    StrikeKind.trace => traceCaption(_search),
    final StrikeKind kind => kind.caption,
    null => '',
  };

  /// Golpes que já tiveram o cartão com a regra (só a primeira vez; o
  /// Traçado, uma vez por busca).
  final Set<String> _explained = {};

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

  /// Mergulhos que ainda faltam, a pausa antes do próximo e o tempo de
  /// mira sorteado de cada um (para os testes).
  int _divesLeft = 0;
  double _pause = 0;
  final List<double> _aims = [];
  List<double> get aims => _aims;

  /// Mergulhos deste golpe (3 + o ato) e se é o Ato III (mira mais curta).
  int _diveCount = 0;
  bool _late = false;
  int get diveCount => _diveCount;

  // --- Traçado --------------------------------------------------------------

  /// Os trechos do rio, em ordem de começo: de [TraceRiver.from] para
  /// [TraceRiver.to], correndo de [TraceRiver.start] a [TraceRiver.end]
  /// (quando a ilha de destino explode).
  final List<TraceRiver> _rivers = [];
  List<TraceRiver> get rivers => _rivers;
  List<TraceRiver> _byEnd = const [];
  int _nextFlow = 0;
  int _nextBurst = 0;

  /// A marca de cada ilha no Traçado ("d2", "#3", "c4") e a chave da busca
  /// (camada, ordem ou custo), que dá o tom do ping.
  final Map<int, (String, int)> _traceTags = {};

  /// Ilhas para onde o rio está correndo (vermelhas até explodir).
  final Set<int> _warned = {};

  /// Ilhas que já explodiram (ficam seguras).
  final Set<int> _burst = {};
  Set<int> get burst => _burst;

  /// A ilha dele já levou o baque da liberação.
  bool _sourceShocked = false;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  /// Ilha que a seta do HUD aponta no Mergulho.
  int? get diveMarker =>
      _kind == StrikeKind.dive && _diving ? _diveTo : null;

  // ---------------------------------------------------------------------------
  // Começo: telegrafia
  // ---------------------------------------------------------------------------

  /// Começa [kind] com o mapa já fixado; [bossIsland] é onde ele está,
  /// [actIndex] deixa o Mergulho mais longo e rápido no Ato III e [search]
  /// é a busca que o Traçado percorre. Devolve false se o golpe não faz
  /// sentido agora.
  bool begin(
    StrikeKind kind, {
    int bossIsland = 0,
    int actIndex = 0,
    SearchKind search = SearchKind.bfs,
  }) {
    _kind = kind;
    _search = search;
    _t = 0;
    _reset();
    _bossIsland = bossIsland;

    final ok = switch (kind) {
      StrikeKind.trace => _planTrace(bossIsland),
      StrikeKind.dive => _planDives(actIndex),
    };
    if (!ok) {
      _kind = null;
      _reset();
      return false;
    }

    // O cartão com a regra só na primeira vez; depois, só o nome.
    final first = _explained.add(
      kind == StrikeKind.trace ? '${kind.name}.${search.name}' : kind.name,
    );
    _stage = StrikeStage.gaze;
    _gazeTotal = first ? strikeGaze : strikeGazeShort;
    _timer = _gazeTotal;
    if (first) {
      overlay
        ..letterbox = true
        ..mode = CinematicTextMode.banner
        ..title = title
        ..caption = caption;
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
    // Com a faixa na tela o nome já aparece; sem ela, um aviso curto.
    if (!first) announce(title);
    if (kind == StrikeKind.trace) _beginTraceGaze();
    _refreshTags();
    return true;
  }

  void _reset() {
    _clearShards();
    _diving = false;
    _holding = false;
    _afterDive = null;
    _dives = 0;
    _divesLeft = 0;
    _pause = 0;
    _aims.clear();
    _rivers.clear();
    _byEnd = const [];
    _traceTags.clear();
    _nextFlow = 0;
    _nextBurst = 0;
    _warned.clear();
    _burst.clear();
    _sourceShocked = false;
    _tookHit = false;
    boss.grandeur = 0;
    presentation.clearStrike();
  }

  Color get _color => switch (_kind) {
    StrikeKind.trace => searchColorOf(_search),
    StrikeKind.dive => grafosHudDanger,
    null => grafosEdgeBfs,
  };

  /// Traçado: a busca do ato roda a partir da ilha dele e cada ilha da
  /// árvore ganha a hora em que o rio chega (ver [traceLead]). No Dijkstra,
  /// tempestades caem em algumas arestas para a ordem do custo aparecer.
  bool _planTrace(int bossIsland) {
    final graph = archipelago.graph;
    if (_search == SearchKind.dijkstra) {
      final edges = graph.edges.toList()..shuffle(_random);
      presentation
        ..storms.clear()
        ..storms.addAll({
          for (final e in edges.take(traceStorms)) e: stormWeight,
        })
        ..showWeights = true;
    }
    final trace = runSearch(
      graph,
      _search,
      bossIsland,
      weightOf: presentation.weightOf,
    );
    final unit = switch (_search) {
      SearchKind.bfs => traceBfsUnit,
      SearchKind.dfs => traceDfsUnit,
      SearchKind.dijkstra => traceCostUnit,
    };
    final arrival = <int, double>{bossIsland: 0};
    for (final step in trace.steps.skip(1)) {
      final key = switch (_search) {
        SearchKind.bfs => step.depth,
        SearchKind.dfs => step.order,
        SearchKind.dijkstra => step.cost ?? step.depth,
      };
      final end = traceLead + (key - 1) * unit;
      if (end > traceLead + traceMaxSpan) continue;
      final parent = step.parent ?? bossIsland;
      // Na DFS o rio anda uma aresta de cada vez; nas outras, o tempo
      // entre o pai explodir e o filho explodir (a tempestade demora).
      final flow = _search == SearchKind.dfs
          ? math.max(traceMinFlow, traceDfsUnit)
          : (end - (arrival[parent] ?? 0))
                .clamp(traceMinFlow, traceMaxFlow)
                .toDouble();
      arrival[step.vertex] = end;
      _rivers.add(
        TraceRiver(
          from: parent,
          to: step.vertex,
          start: end - flow,
          end: end,
          stormy: presentation.weightOf(parent, step.vertex) > 1,
        ),
      );
      _traceTags[step.vertex] = (
        switch (_search) {
          SearchKind.bfs => 'd${step.depth}',
          SearchKind.dfs => '#${step.order}',
          SearchKind.dijkstra => 'c${step.cost}',
        },
        key,
      );
    }
    if (_rivers.isEmpty) {
      presentation.clearStorms();
      return false;
    }
    _rivers.sort((a, b) => a.start.compareTo(b.start));
    _byEnd = [..._rivers]..sort((a, b) => a.end.compareTo(b.end));
    _source = bossIsland;
    presentation
      ..strikeColor = searchColorOf(_search)
      ..flowColor = searchColorOf(_search);
    _blinkBossTo(bossIsland);
    return true;
  }

  /// Telegrafia do Traçado: ele sobe e cresce sobre a ilha dele, e a ilha
  /// fica marcada (o baque da liberação pega quem ficar nela).
  void _beginTraceGaze() {
    boss
      ..auraColor = searchColorOf(_search)
      ..grandeur = traceGrandeur;
    final island = islands[_source];
    boss.anchorPoint.y =
        island.position.y - cartographerHoverHeight - traceRise;
    world.add(
      LandingMark(
        ground: () => island.position,
        halfWidth: island.size.x / 2,
        duration: _gazeTotal + cartographerCastReleaseDelay,
      ),
    );
  }

  /// Mergulho: ele espera sobre a ilha principal e mergulha
  /// [strikeDiveBaseCount] + ato vezes.
  bool _planDives(int actIndex) {
    if (archipelago.graph.vertexCount < 2) return false;
    _source = _bossIsland ?? 0;
    _diveCount = strikeDiveBaseCount + actIndex;
    _divesLeft = _diveCount;
    _late = actIndex >= 2;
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
          case StrikeKind.trace:
            _travelTrace();
          case StrikeKind.dive:
            _travelDives(dt);
        }
        _refreshTags();
      case StrikeStage.aftermath:
        _timer -= dt;
        if (_timer <= 0) _finish(_result!);
      case StrikeStage.idle:
        break;
    }
  }

  /// A câmera segue o player, puxando para ele (o boss). No Traçado ela
  /// abre um pouco: o rio correndo pelo mapa é o espetáculo.
  void _follow() {
    final focus = (player.position + boss.position)..scale(0.5);
    cameraDirector.frame(
      focus: focus,
      weight: strikeCameraLean,
      zoom: _kind == StrikeKind.trace ? traceCameraZoom : strikeCameraZoom,
    );
  }

  void _windup() {
    _stage = StrikeStage.windup;
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    if (_kind == StrikeKind.trace) {
      // Ergue o mapa, que arde, e despeja o rio (e fica assim até o fim).
      boss.trace(onRelease: _release);
    } else {
      boss.cast(onRelease: _release);
    }
  }

  void _release() {
    if (_stage != StrikeStage.windup) return;
    _stage = StrikeStage.travel;
    _t = 0;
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
      case StrikeKind.trace:
        _shockSource();
      case StrikeKind.dive:
        announce('ELE VAI MERGULHAR · FIQUE ATENTO');
        _pause = _roll(strikeDivePauseMin, strikeDivePauseMax);
    }
  }

  // --- Mergulho (o motor) ---------------------------------------------------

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
        exposed: strikeParryExposed,
        critical: true,
        parried: true,
      ),
    );
    return true;
  }

  // --- Mergulho: alvo e tempo sorteados -------------------------------------

  /// Entre um mergulho e outro, uma pausa sorteada; depois ele agacha
  /// mirando a ilha do player ou uma vizinha, com o tempo de mira sorteado.
  /// Sem nenhum aparo, ele cai exausto onde pousou por último.
  void _travelDives(double dt) {
    if (_diving) return;
    if (_divesLeft <= 0) {
      if (_stage == StrikeStage.travel) {
        _aftermath(
          StrikeResult(
            island: _bossIsland ?? 0,
            exposed: strikeExposedDuration,
            critical: !_tookHit,
          ),
        );
      }
      return;
    }
    _pause -= dt;
    if (_pause > 0) return;
    _divesLeft--;
    final target = _pickDiveTarget();
    final aim = _late
        ? _roll(strikeDiveAimMinLate, strikeDiveAimMaxLate)
        : _roll(strikeDiveAimMin, strikeDiveAimMax);
    _aims.add(aim);
    beacon
      ..island = target
      ..color = grafosHudDanger;
    _dive(
      target,
      crouch: aim,
      then: () => _pause = _roll(strikeDivePauseMin, strikeDivePauseMax),
    );
  }

  /// A ilha do player (chance [strikeDiveOnPlayer]) ou uma vizinha dela.
  int _pickDiveTarget() {
    final here = playerVertex;
    final graph = archipelago.graph;
    final near = [
      for (var v = 0; v < graph.vertexCount; v++)
        if (v != here && graph.linked(here, v) && islands[v].isSolid) v,
    ];
    if (near.isEmpty || _random.nextDouble() < strikeDiveOnPlayer) return here;
    return near[_random.nextInt(near.length)];
  }

  double _roll(double min, double max) =>
      min + _random.nextDouble() * (max - min);

  // --- Traçado ---------------------------------------------------------------

  /// A liberação: a ilha dele leva o baque (quem ficou nela é jogado
  /// longe) e o rio começa a correr.
  void _shockSource() {
    _sourceShocked = true;
    final ground = islands[_source].position;
    world
      ..add(
        clips.make(
          GrafosClip.ring,
          ground.clone(),
          scale: traceRingScale * 1.6,
          priority: grafosPriorityHazards,
        ),
      )
      ..add(
        clips.make(
          GrafosClip.splash,
          ground - Vector2(0, 30),
          scale: 3.5,
          priority: grafosPriorityHazards,
        ),
      );
    overlay.flash(_color, alpha: 0.4, duration: 0.45);
    cameraDirector.kickZoom(amount: 0.07, duration: 0.5);
    if (!_onIsland(_source)) return;
    final direction = player.position.x < ground.x ? -1.0 : 1.0;
    if (_hurt('baque do tracado', direction)) {
      player.knockback(
        direction: direction,
        speedX: traceSourceKnockX,
        speedY: traceSourceKnockY,
      );
    }
  }

  void _travelTrace() {
    // O rio começa a correr para a próxima ilha: ela fica vermelha.
    while (_nextFlow < _rivers.length && _rivers[_nextFlow].start <= _t) {
      final river = _rivers[_nextFlow++];
      final duration = river.end - river.start;
      presentation.flows.add(InkFlow(river.from, river.to, duration));
      _warned.add(river.to);
      final island = islands[river.to];
      world.add(
        LandingMark(
          ground: () => island.position,
          halfWidth: island.size.x / 2,
          duration: duration,
        ),
      );
    }
    while (_nextBurst < _byEnd.length && _byEnd[_nextBurst].end <= _t) {
      _traceBurst(_byEnd[_nextBurst++]);
      if (_stage != StrikeStage.travel) return;
    }
    if (_nextBurst < _byEnd.length) return;
    // O rio chegou ao fim: ele larga o mapa, perde a forma gigante e cai
    // exausto na ilha dele.
    boss
      ..endTrace()
      ..grandeur = 0;
    _aftermath(
      StrikeResult(
        island: _source,
        exposed: strikeExposedDuration,
        critical: !_tookHit,
      ),
    );
  }

  /// O rio chegou à ilha de [river]: ela explode e machuca quem está nela.
  void _traceBurst(TraceRiver river) {
    final v = river.to;
    final ground = islands[v].position;
    _burst.add(v);
    presentation.strikeDone.add(v);
    world
      ..add(
        clips.make(
          GrafosClip.geyser,
          ground.clone(),
          scale: traceGeyserScale,
          priority: grafosPriorityHazards,
        ),
      )
      ..add(
        clips.make(
          GrafosClip.ring,
          ground.clone(),
          scale: traceRingScale,
          priority: grafosPriorityHazards,
        ),
      );
    if (river.stormy) {
      // Chegou por uma tempestade: cai um raio junto.
      world.add(
        clips.make(
          GrafosClip.bolt,
          ground.clone(),
          scale: 2.2,
          priority: grafosPriorityHazards,
        ),
      );
      audio.lightningStrike();
    }
    final key = _traceTags[v]?.$2 ?? 1;
    audio
      ..geyser()
      ..searchStep(math.max(0, key - 1));
    final near = (player.position.x - ground.x).abs() < 260;
    cameraDirector.shake(amplitude: near ? 6 : 3, duration: 0.25);
    if (_onIsland(v) &&
        _hurt('tracado', player.position.x < ground.x ? -1 : 1)) {
      time.hitStop(0.06);
    }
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
      _hurt('estilhaco', shard.position.x < player.position.x ? 1 : -1);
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
    switch (_kind) {
      case StrikeKind.trace:
        // Toda ilha do rio mostra a marca da busca; vermelha enquanto o rio
        // corre até ela. A dele fica com "!" até o baque.
        final color = searchColorOf(_search);
        presentation.strikeTags = {
          if (!_sourceShocked) _source: ('!', grafosHudDanger),
          for (final MapEntry(key: v, value: (tag, _)) in _traceTags.entries)
            v: (
              tag,
              _warned.contains(v) && !_burst.contains(v)
                  ? grafosHudDanger
                  : color,
            ),
        };
      case StrikeKind.dive:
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

  void _finish(StrikeResult result) {
    _stage = StrikeStage.idle;
    _clearShards();
    _diving = false;
    _holding = false;
    boss
      ..endTrace()
      ..grandeur = 0;
    if (_kind == StrikeKind.trace) presentation.clearStorms();
    presentation.clearStrike();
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
    _stage = StrikeStage.idle;
    _clearShards();
    _diving = false;
    _holding = false;
    _afterDive = null;
    if (_kind == StrikeKind.trace) presentation.clearStorms();
    _kind = null;
    boss.grandeur = 0;
    presentation.clearStrike();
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

  /// Vai para cima da ilha [island]: se ele já está à vista nela, só sobe
  /// para a altura de flutuar; senão, reaparece lá saindo da tinta.
  void _blinkBossTo(int island) {
    final g = islands[island].position;
    final at = Vector2(g.x, g.y - cartographerHoverHeight);
    final here = _bossIsland == island && boss.visibility > 0.5;
    _bossIsland = island;
    boss.cancelAttack();
    if (here) {
      boss
        ..anchorPoint.setFrom(at)
        ..show(CartographerPose.hovering);
      return;
    }
    boss.warpTo(at);
    audio.teleport();
  }
}

/// Um trecho do rio do Traçado: corre de [from] para [to] entre [start] e
/// [end] (s depois da liberação); em [end] a ilha [to] explode. [stormy]: a
/// aresta tem tempestade (o rio demora e cai um raio).
class TraceRiver {
  const TraceRiver({
    required this.from,
    required this.to,
    required this.start,
    required this.end,
    this.stormy = false,
  });

  final int from;
  final int to;
  final double start;
  final double end;
  final bool stormy;
}
