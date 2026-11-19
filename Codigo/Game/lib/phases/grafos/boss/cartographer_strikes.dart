// Os feitiços do Cartógrafo que não são rotas: o Eco de Camadas (runas
// explodindo camada por camada da BFS) e o Mergulho (mergulhos com alvo e
// tempo sorteados, para testar a reação). Mesmo molde do Golpe da Raiz da
// Árvore — telegrafia, liberação (ele conjura), percurso e desfecho (ele
// fica exposto; quem passou sem levar dano, ou aparou um mergulho, ganha o
// crítico).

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
import '../hazards/ink_shard.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';

enum StrikeKind {
  layerEcho(
    'ECO DE CAMADAS',
    'as runas explodem camada por camada da BFS · fuja para uma camada que ja explodiu',
  ),
  dive(
    'MERGULHO',
    'ele mergulha sem aviso na sua ilha ou numa vizinha · desvie ou apare no pouso',
  );

  const StrikeKind(this.title, this.caption);

  final String title;
  final String caption;
}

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

  // --- Eco de Camadas ------------------------------------------------------

  /// Camada (distância BFS) de cada ilha a partir da ilha dele.
  Map<int, int> _layers = const {};
  Map<int, int> get layers => _layers;

  /// (instante da explosão, ilha), em ordem.
  final List<(double, int)> _runes = [];
  List<(double, int)> get runes => _runes;
  int _nextWarn = 0;
  int _nextBurst = 0;
  final Set<int> _warned = {};

  /// Ilhas cujas runas já explodiram (ficam seguras).
  final Set<int> _echoed = {};
  Set<int> get echoed => _echoed;

  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  /// Ilha que a seta do HUD aponta no Mergulho.
  int? get diveMarker =>
      _kind == StrikeKind.dive && _diving ? _diveTo : null;

  // ---------------------------------------------------------------------------
  // Começo: telegrafia
  // ---------------------------------------------------------------------------

  /// Começa [kind] com o mapa já fixado; [bossIsland] é onde ele está e
  /// [actIndex] deixa o Mergulho mais longo e rápido no Ato III. Devolve
  /// false se o golpe não faz sentido agora.
  bool begin(StrikeKind kind, {int bossIsland = 0, int actIndex = 0}) {
    _kind = kind;
    _t = 0;
    _reset();
    _bossIsland = bossIsland;

    final ok = switch (kind) {
      StrikeKind.layerEcho => _planEcho(bossIsland),
      StrikeKind.dive => _planDives(actIndex),
    };
    if (!ok) {
      _kind = null;
      _reset();
      return false;
    }

    // O cartão com a regra só na primeira vez; depois, só o nome.
    final first = _explained.add(kind);
    _stage = StrikeStage.gaze;
    _gazeTotal = first ? strikeGaze : strikeGazeShort;
    _timer = _gazeTotal;
    if (first) {
      overlay
        ..letterbox = true
        ..mode = CinematicTextMode.banner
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
    _diving = false;
    _holding = false;
    _afterDive = null;
    _dives = 0;
    _divesLeft = 0;
    _pause = 0;
    _aims.clear();
    _layers = const {};
    _runes.clear();
    _nextWarn = 0;
    _nextBurst = 0;
    _warned.clear();
    _echoed.clear();
    _tookHit = false;
    presentation.clearStrike();
  }

  Color get _color => switch (_kind) {
    StrikeKind.layerEcho => grafosEdgeBfs,
    StrikeKind.dive => grafosHudDanger,
    null => grafosEdgeBfs,
  };

  /// Eco de Camadas: as camadas da BFS a partir da ilha dele. A camada d
  /// explode em [strikeEchoLead] + (d - 1) × [strikeEchoLayerGap].
  bool _planEcho(int bossIsland) {
    final layers = archipelago.graph.distancesFrom(bossIsland);
    if (layers.values.fold(0, math.max) < 1) return false;
    _source = bossIsland;
    _layers = layers;
    for (final MapEntry(key: v, value: d) in layers.entries) {
      if (d == 0) continue;
      _runes.add((strikeEchoLead + (d - 1) * strikeEchoLayerGap, v));
    }
    _runes.sort((a, b) => a.$1.compareTo(b.$1));
    presentation.strikeColor = grafosEdgeBfs;
    _blinkBossTo(bossIsland);
    return true;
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
          case StrikeKind.layerEcho:
            _travelEcho();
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
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    boss.cast(onRelease: _release);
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
      case StrikeKind.layerEcho:
        announce('AS RUNAS EXPLODEM POR CAMADAS!');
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

  // --- Eco de Camadas ----------------------------------------------------

  void _travelEcho() {
    // Aviso: a marca no chão da ilha antes de a runa explodir.
    while (_nextWarn < _runes.length &&
        _runes[_nextWarn].$1 - strikeEchoWarning <= _t) {
      final (_, v) = _runes[_nextWarn++];
      _warned.add(v);
      final island = islands[v];
      world.add(
        LandingMark(
          ground: () => island.position,
          halfWidth: island.size.x / 2,
          duration: strikeEchoWarning,
        ),
      );
    }
    int? layer;
    while (_nextBurst < _runes.length && _runes[_nextBurst].$1 <= _t) {
      final (_, v) = _runes[_nextBurst++];
      _echoBurst(v);
      layer = _layers[v];
    }
    if (layer != null) {
      // Uma camada inteira de uma vez: ele ergue o mapa a cada uma.
      if (!boss.isActing) boss.cast(onRelease: () {});
      audio
        ..geyser()
        ..searchStep(layer);
      cameraDirector.shake(amplitude: 4, duration: 0.25);
    }
    if (_nextBurst < _runes.length || _stage != StrikeStage.travel) return;
    // Fim das runas: ele cai exausto na ilha dele.
    _aftermath(
      StrikeResult(
        island: _source,
        exposed: strikeExposedDuration,
        critical: !_tookHit,
      ),
    );
  }

  /// A runa da ilha [v] explode: machuca quem está nela.
  void _echoBurst(int v) {
    final ground = islands[v].position;
    _echoed.add(v);
    presentation.strikeDone.add(v);
    world.add(
      clips.make(GrafosClip.geyser, ground, scale: 1.2, priority: grafosPriorityHazards),
    );
    world.add(
      clips.make(GrafosClip.ring, ground, scale: 1.6, priority: grafosPriorityHazards),
    );
    if (_onIsland(v)) {
      _hurt('eco de camadas', player.position.x < ground.x ? -1 : 1);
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
      case StrikeKind.layerEcho:
        // Toda ilha mostra a camada; vermelha quando a runa vai explodir.
        presentation.strikeTags = {
          for (final MapEntry(key: v, value: d) in _layers.entries)
            if (d > 0)
              v: (
                'd$d',
                _warned.contains(v) && !_echoed.contains(v)
                    ? grafosHudDanger
                    : grafosEdgeBfs,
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
