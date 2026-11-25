// A luta contra o Cartógrafo Perdido em três atos. Cada rodada: deriva, o
// golpe do ato, a caçada (ele salta de ilha em ilha na ordem da BFS, da DFS
// ou do Dijkstra; quem lê a estrutura o embosca) e as janelas em que ele
// fica exposto.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../hub/phone/hub_shop.dart';
import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../audio/grafos_audio.dart';
import '../config/grafos_layout_config.dart';
import '../fx/grafos_clips.dart';
import '../grafos_fx_config.dart';
import '../graph/archipelago_graph.dart';
import '../graph/graph_search.dart';
import '../hazards/ink_shard.dart';
import '../hazards/wind_streaks.dart';
import '../hud/grafos_hud.dart';
import '../world/archipelago.dart';
import '../world/chase_guides.dart';
import '../world/graph_island.dart';
import '../world/graph_overlay.dart';
import 'cartographer_acts.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';
import 'cartographer_hunt.dart';
import 'cartographer_route.dart';
import 'cartographer_strikes.dart';
import 'ink_orb.dart';

enum CartographerStage {
  cinematic,
  drift,
  freezing,
  hunt,
  route,
  strike,
  exposed,
  escape,
  defeated,
  victory,
}

/// O que vem depois da janela exposta: a caçada (o golpe veio antes dela)
/// ou o fim da rodada.
enum _AfterExposed { hunt, escape }

/// A luta tem três atos ([cartographerActs]); a vida do Cartógrafo tem um
/// piso por ato e, quando chega nele, o mapa se redesenha e começa o
/// próximo ato (com cinemática, trilha nova e regras novas no grafo).
///
/// Cada rodada:
///
/// 1. **Deriva** — as ilhas orbitam (o grafo muda a cada instante) e o
///    Cartógrafo atira tinta.
/// 2. **Golpe** — ele fixa o mapa e lança um golpe do ato, sorteado sem
///    repetir: o Traçado (o rio de tinta na ordem da busca do ato,
///    [CartographerStrikes]) em todos os atos; a rota da busca do ato
///    ([CartographerRoute]: a busca roda a partir da ilha do player e a
///    rota leva até ele) e o Mergulho nos Atos II e III. Alcançado (ou
///    aparado, ou exausto), ele fica exposto.
/// 3. **Caçada** ([CartographerHunt]) — ele salta de ilha em ilha na ordem
///    da busca do ato; quem chega antes e o acerta ao reaparecer o embosca.
///    Se ele escapa, lança a rajada de tinta.
/// 4. **Exposto** — sem o escudo, ele apanha da espada (até 2 golpes).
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
    this.onAwaitRetry,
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

  /// Chamado quando o cartão de derrota termina, com a função que recomeça a
  /// luta. Sem ele, a luta recomeça sozinha.
  final void Function(void Function() restart)? onAwaitRetry;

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

  late final CartographerRoute route = CartographerRoute(
    archipelago: archipelago,
    islands: islands,
    presentation: presentation,
    boss: boss,
    player: player,
    hud: hud,
    overlay: overlay,
    cameraDirector: cameraDirector,
    audio: audio,
    clips: clips,
    beacon: beacon,
    chaseTag: chaseTag,
    addToWorld: world.add,
    addOrb: (orb) {
      _orbs.add(orb);
      world.add(orb);
    },
    fireBurst: _fireBurst,
    random: _random,
  )..onFinished = _onRouteFinished;

  late final CartographerHunt hunt = CartographerHunt(
    archipelago: archipelago,
    islands: islands,
    presentation: presentation,
    boss: boss,
    player: player,
    hud: hud,
    overlay: overlay,
    time: time,
    cameraDirector: cameraDirector,
    audio: audio,
    clips: clips,
    beacon: beacon,
    chaseTag: chaseTag,
    addToWorld: world.add,
    hurt: _hurtPlayer,
    castInk: () => _fireAt(_playerBody(), 0, from: boss.castHandPosition),
    random: _random,
  )..onFinished = _onHuntFinished;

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
      (_stage == CartographerStage.victory && overlay.isActive);

  double _exposedTotal = huntAmbushExposed;

  /// Golpes da espada que já acertaram na janela exposta atual.
  int _hitsThisStun = 0;
  int get hitsThisStun => _hitsThisStun;
  double get exposedFraction => _stage == CartographerStage.exposed
      ? (_timer / _exposedTotal).clamp(0.0, 1.0)
      : 0;

  SearchKind get kind => act.search;

  /// Ilha sobre a qual ele está (para a sombra).
  int get bossIsland => switch (_stage) {
    CartographerStage.strike => strikes.bossIsland ?? _bossIsland,
    CartographerStage.hunt => hunt.bossIsland,
    CartographerStage.route => route.target ?? _bossIsland,
    _ => _bossIsland,
  };
  int _bossIsland = 0;

  /// Ilha que a seta do HUD aponta (null: nenhuma): na caçada, onde ele
  /// está ou, sumido, a próxima ilha; na rota, a dele; no Mergulho, o alvo;
  /// exposto, onde ele caiu (com a câmera perto, muitas vezes fora da tela).
  int? get huntTarget => switch (_stage) {
    CartographerStage.hunt => hunt.pointerIsland,
    CartographerStage.route => route.pointerIsland,
    CartographerStage.strike => strikes.diveMarker,
    CartographerStage.exposed => _bossIsland,
    _ => null,
  };

  /// Golpes do ato que ainda não saíram nesta volta do sorteio.
  final List<CartographerAttack> _bag = [];

  /// Golpe escolhido pela tecla de debug para a próxima fixação.
  CartographerAttack? _forced;

  /// Golpe da rodada atual (null fora dele).
  CartographerAttack? _attack;
  CartographerAttack? get attack => _attack;

  _AfterExposed _afterExposed = _AfterExposed.escape;

  /// O próximo golpe da espada é crítico.
  bool _critical = false;
  bool get critical => _critical;

  /// Primeira cinemática: o nome do boss antes do cartão do Ato I.
  bool _bossCard = false;

  /// Onde ele caiu derrotado (fica lá, girando com a ilha).
  int _restIsland = 0;

  // Perigos.
  final List<InkOrb> _orbs = [];
  bool _gustArmed = true;

  /// Quantas vezes o vento empurrou o player de volta.
  int gusts = 0;
  final Map<int, double> _isolatedUnderPlayer = {};

  /// Final épico: as ilhas acendem em ondas a partir da ilha dele.
  final List<(double, int)> _victoryWave = [];
  double _victoryClock = 0;

  String get actLabel => switch (_stage) {
    CartographerStage.cinematic => act.label,
    CartographerStage.victory => 'MAPA COMPLETO',
    CartographerStage.defeated => 'PERDIDO',
    CartographerStage.drift ||
    CartographerStage.freezing => '${act.numeral} · DERIVA',
    CartographerStage.strike => '${act.numeral} · ${strikes.title}',
    CartographerStage.route => '${act.numeral} · ${route.title}',
    CartographerStage.hunt => '${act.numeral} · CACADA ${kind.label}',
    _ => '${act.numeral} · ${kind.label}',
  };

  /// Vértice em que o player está (ou a última ilha em que pousou).
  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  @override
  Future<void> onLoad() async {
    await add(strikes);
    await add(route);
    await add(hunt);
  }

  // ---------------------------------------------------------------------------
  // Atos
  // ---------------------------------------------------------------------------

  void _beginAct(int index) {
    _act = index;
    _roundInAct = 0;
    _clearHazards();
    strikes.abort();
    route.abort();
    hunt.abort();
    _bag.clear();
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
    // Na abertura do ato ele toma a forma gigante, na cor da busca nova.
    boss
      ..auraColor = searchColorOf(kind)
      ..grandeur = actGrandeur
      ..fury();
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
    boss.grandeur = 0;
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
      ..clearStrike();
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

  /// Desligado nos testes que olham só a caçada: sem golpes antes dela.
  bool strikesEnabled = true;

  /// Mapa parado: o golpe do ato e depois a caçada.
  void _afterFreeze() {
    if (strikesEnabled && act.attacks.isNotEmpty) {
      final attack = _nextAttack();
      if (_beginAttack(attack)) return;
    }
    _enterHunt();
  }

  /// O próximo golpe do sorteio: todos os do ato saem antes de algum
  /// repetir.
  CartographerAttack _nextAttack() {
    final forced = _forced;
    if (forced != null) {
      _forced = null;
      return forced;
    }
    if (_bag.isEmpty) _bag.addAll([...act.attacks]..shuffle(_random));
    return _bag.removeLast();
  }

  bool _beginAttack(CartographerAttack attack) {
    _attack = attack;
    _afterExposed = _AfterExposed.hunt;
    final started = switch (attack) {
      CartographerAttack.dfsRoute => _beginRoute(SearchKind.dfs),
      CartographerAttack.dijkstraRoute => _beginRoute(SearchKind.dijkstra),
      CartographerAttack.dive => _beginStrike(StrikeKind.dive),
      CartographerAttack.trace => _beginStrike(StrikeKind.trace),
    };
    if (!started) _attack = null;
    return started;
  }

  bool _beginRoute(SearchKind kind) {
    final started = route.begin(
      kind: kind,
      actIndex: _act,
      round: _round,
      roundInAct: _roundInAct,
    );
    if (!started) return false;
    _stage = CartographerStage.route;
    _critical = false;
    boss.critical = false;
    return true;
  }

  bool _beginStrike(StrikeKind kind) {
    if (!strikes.begin(
      kind,
      bossIsland: _bossIsland,
      actIndex: _act,
      search: act.search,
    )) {
      return false;
    }
    _stage = CartographerStage.strike;
    hud.strip
      ..clear()
      ..hint = strikes.caption;
    return true;
  }

  void _onStrikeFinished(StrikeResult result) {
    if (_stage != CartographerStage.strike) return;
    _attack = null;
    _expose(
      island: result.island,
      seconds: result.exposed,
      critical: result.critical,
      message: result.parried
          ? 'APARADO! GOLPE CRITICO'
          : result.critical
          ? 'SEM DANO! GOLPE CRITICO'
          : 'ELE CAIU EXAUSTO · ATAQUE!',
    );
  }

  /// Fim da rota: alcançado, ele fica exposto; senão (ele já lançou a
  /// rajada), a caçada começa.
  void _onRouteFinished(RouteResult? result) {
    if (_stage != CartographerStage.route) return;
    _attack = null;
    if (result == null) {
      _enterHunt();
      return;
    }
    _clearOrbs();
    _expose(
      island: result.island,
      seconds: result.exposed,
      critical: result.critical,
      message: result.message,
    );
  }

  void _enterHunt() {
    final started = hunt.begin(
      act: act,
      actIndex: _act,
      round: _round,
      roundInAct: _roundInAct,
    );
    if (!started) {
      // O player está numa ilha da qual não sai aresta: o mapa volta a
      // girar até o grafo se ligar de novo.
      hud.announce('nenhum caminho · o mapa gira');
      _round--;
      _roundInAct--;
      _enterEscape(fire: false);
      return;
    }
    _stage = CartographerStage.hunt;
    _afterExposed = _AfterExposed.escape;
    _critical = false;
    boss.critical = false;
  }

  /// Fim da caçada: emboscado, ele fica exposto (crítico); senão, lança a
  /// rajada de tinta e some.
  void _onHuntFinished(HuntResult result) {
    if (_stage != CartographerStage.hunt) return;
    _bossIsland = result.island;
    if (result.ambushed) {
      _clearOrbs();
      _expose(
        island: result.island,
        seconds: huntAmbushExposed + (result.clean ? huntCleanBonus : 0),
        critical: true,
        message: result.clean
            ? 'EMBOSCADA PERFEITA! GOLPE CRITICO'
            : 'EMBOSCADA! GOLPE CRITICO',
      );
      return;
    }
    hud.announce('ELE ESCAPOU');
    _enterEscape(fire: true);
  }

  void _expose({
    required int island,
    required double seconds,
    required bool critical,
    required String message,
  }) {
    _stage = CartographerStage.exposed;
    _hitsThisStun = 0;
    _critical = critical;
    boss.critical = critical;
    _exposedTotal = seconds;
    _timer = seconds;
    _bossIsland = island;
    final g = archipelago.geometry[island];
    boss
      ..cancelAttack()
      ..anchorPoint.setValues(g.x, g.groundY + 2)
      ..show(CartographerPose.exposed);
    hud.announce(message);
    hud.strip.hint = 'ataque! ele perdeu o escudo';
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

  /// Fim da janela exposta: se o golpe veio antes da caçada, ela começa
  /// agora (o mapa continua fixado); senão, a rodada acaba.
  void _endExposed() {
    if (_afterExposed == _AfterExposed.hunt && !actBroken) {
      boss.show(CartographerPose.hovering);
      _enterHunt();
      return;
    }
    _enterEscape(fire: false);
  }

  void _enterEscape({required bool fire}) {
    _stage = CartographerStage.escape;
    _timer = cartographerRecoverDuration;
    _critical = false;
    boss.critical = false;
    beacon.island = null;
    chaseTag.next = null;
    hud.strip.hideNext = false;
    cameraDirector.releaseFrame();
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
    route.abort();
    hunt.abort();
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

  /// O cartão de derrota acabou: pergunta ao jogo (janela de derrota) ou
  /// recomeça direto.
  void _awaitRetry() {
    final ask = onAwaitRetry;
    if (ask == null) {
      _restart();
    } else {
      ask(_restart);
    }
  }

  void _restart() {
    hp = cartographerMaxHp;
    _round = 0;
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
    route.abort();
    hunt.abort();
    _clearHazards();
    final target = _bossIsland;
    _resetBoard();
    _setWind(null);
    hud.strip
      ..clear()
      ..hint = 'o Cartografo encontrou o caminho de casa';
    hud.announce('MAPA COMPLETO');
    archipelago.targetSpeed = 0.4;
    mood.target = 0;
    _restIsland = target;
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
    final g = archipelago.geometry[_restIsland];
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
    _checkOrbHits();
    if (act.directed) _checkGust();
    if (act.crumble) _checkCrumble(dt);
    _updateAdjacency();
    if (_stage != CartographerStage.strike) {
      boss.faceTowards(player.position.x);
    }
    presentation.playerVertex = archipelago.standingIsland;
    if (player.isOnGround) _gustArmed = true;

    // Os mobs batem direto no Player, sem passar por [_hurtPlayer]: se um
    // deles zerar a vida, ninguém avisaria o diretor e a luta travaria.
    if (player.isDefeated &&
        _stage != CartographerStage.defeated &&
        _stage != CartographerStage.victory) {
      _enterDefeated();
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
        if (_timer <= 0) _enterFreezing();
      case CartographerStage.freezing:
        if (archipelago.speed == 0) _afterFreeze();
      case CartographerStage.strike ||
          CartographerStage.hunt ||
          CartographerStage.route:
        break;
      case CartographerStage.exposed:
        _timer -= dt;
        if (_timer <= 0) _endExposed();
      case CartographerStage.escape:
        _timer -= dt;
        if (_timer <= 0) _endEscape();
      case CartographerStage.defeated:
        if (_timer > 0) {
          _timer -= dt;
          if (_timer <= 0) _awaitRetry();
        }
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

  /// O player pousou na ilha [index] (chamado pelo jogo).
  void onPlayerLanded(int index) {
    _gustArmed = true;
    if (_stage == CartographerStage.route) route.onPlayerLanded(index);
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
    if (_stage == CartographerStage.hunt && hunt.trySword(target)) return;
    if (_stage == CartographerStage.strike && strikes.trySword(target)) return;
    if (target is! CartographerBoss || isDefeated) return;
    if (!boss.canBeHit ||
        actBroken ||
        _hitsThisStun >= cartographerMaxHitsPerStun) {
      boss.flashDeflect();
      audio.deflect();
      world.add(CombatFlash.miss(boss.bodyCenter));
      final away = player.position.x < boss.position.x ? -1.0 : 1.0;
      player.position.x += away * cartographerDeflectRecoil;
      return;
    }
    final heavy = player.attack.swing == SwordSwing.second;
    final critical = _critical;
    var damage = (heavy ? cartographerFinisherDamage : cartographerSwingDamage) +
        PlayerCombatBonuses.instance.bonusDamage;
    if (critical) {
      damage *= criticalMultiplier;
      _critical = false;
      boss.critical = false;
      hud.announce('CRITICO!');
      time.hitStop(0.07);
      world.add(clips.make(GrafosClip.splash, boss.bodyCenter, scale: 3, priority: grafosPriorityHazards));
    }
    hp = math.max(act.hpFloor, hp - damage);
    // A janela aceita [cartographerMaxHitsPerStun] golpes; no último ele
    // se recompõe logo em seguida.
    _hitsThisStun++;
    if (_stage == CartographerStage.exposed &&
        _hitsThisStun >= cartographerMaxHitsPerStun) {
      _timer = math.min(_timer, cartographerRecoverAfterLastHit);
    }
    boss
      ..flashHit()
      ..hurt();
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

  void _fireBurst() {
    final half = (inkBurstCount - 1) / 2;
    for (var i = 0; i < inkBurstCount; i++) {
      _fireAt(_playerBody(), (i - half) * inkBurstSpread / half);
    }
  }

  /// Uma gota de [from] (a mão dele, se omitido) mirando [aim], desviada
  /// [spread] radianos.
  void _fireAt(Vector2 aim, double spread, {Vector2? from}) {
    from ??= boss.handPosition;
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

  void _clearHazards() {
    _clearOrbs();
    _isolatedUnderPlayer.clear();
  }

  /// O player caiu do arquipélago: perde [cartographerFallDamage] vida (e,
  /// se zerar, a luta recomeça). Depois da luta a queda não custa nada.
  void onPlayerFell() {
    if (_stage == CartographerStage.defeated ||
        _stage == CartographerStage.victory) {
      return;
    }
    if (!player.takeCombatDamage(cartographerFallDamage, reason: 'queda')) {
      return;
    }
    if (hunt.isActive) hunt.markHit();
    cameraDirector.shake(amplitude: 6, duration: 0.25);
    if (player.isDefeated) _enterDefeated();
  }

  /// Dano no player vindo de [direction]; se ele cair, a luta recomeça.
  bool _hurtPlayer(int damage, String reason, double direction) {
    if (_stage == CartographerStage.defeated ||
        _stage == CartographerStage.victory ||
        _stage == CartographerStage.cinematic) {
      return false;
    }
    if (!player.takeCombatDamage(damage, reason: reason)) return false;
    if (hunt.isActive) hunt.markHit();
    player.knockback(direction: direction, speedX: 160, speedY: 220);
    cameraDirector.shake(amplitude: 6, duration: 0.25);
    world.add(CombatFlash.hit(_playerBody()));
    if (player.isDefeated) _enterDefeated();
    return true;
  }

  /// Lista de adjacência da ilha do player no HUD — só com o mapa fixado
  /// (com as ilhas girando ela muda a cada instante e só vira ruído).
  void _updateAdjacency() {
    if (_stage == CartographerStage.cinematic ||
        _stage == CartographerStage.victory ||
        _stage == CartographerStage.defeated ||
        !archipelago.isFrozen) {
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

  /// A próxima fixação do mapa lança [attack] (só nos atos que têm golpes).
  void debugNextAttack(CartographerAttack attack) {
    if (act.attacks.isEmpty) return;
    _forced = attack;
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

  Vector2 _centerHover() => Vector2(
    layout.center.x,
    layout.center.groundY - cartographerHoverHeight - 90,
  );

  String _label(int v) => GrafosLayoutConfig.vertexLabel(v);
}
