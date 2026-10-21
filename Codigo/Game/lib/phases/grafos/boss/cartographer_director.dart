// A luta contra o Cartógrafo Perdido: deriva, mapeamento (BFS ou DFS),
// perseguição pelo caminho mais curto e a janela em que ele fica exposto.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import '../hud/grafos_hud.dart';
import '../world/archipelago.dart';
import '../world/graph_overlay.dart';
import 'cartographer_boss.dart';
import 'cartographer_config.dart';
import 'ink_orb.dart';

enum CartographerStage {
  intro,
  drift,
  freezing,
  search,
  pathHold,
  chase,
  exposed,
  escape,
  defeated,
  victory,
}

/// Cada rodada:
///
/// 1. **Deriva** — as ilhas orbitam (o grafo muda a cada instante) e o
///    Cartógrafo atira tinta.
/// 2. **Mapeamento** — ele fixa o mapa (as órbitas param), vai para uma
///    ilha longe do player e roda uma busca a partir dela até achar o
///    player, passo a passo na tela. As rodadas alternam **BFS** e **DFS**.
/// 3. **Perseguição** — o player só o alcança chegando à ilha dele em no
///    máximo `d` saltos, onde `d` é a distância mínima (BFS) entre os dois.
///    Na rodada BFS o caminho desenhado *é* um caminho mínimo; na DFS o
///    caminho desenhado costuma ser mais longo, e o player tem de descobrir
///    um mais curto sozinho.
/// 4. **Exposto** — encontrado, ele perde o escudo e apanha da espada.
///    Se o player estourar os saltos ou o tempo, ele foge com uma rajada.
class CartographerDirector extends Component {
  CartographerDirector({
    required this.world,
    required this.layout,
    required this.archipelago,
    required this.presentation,
    required this.boss,
    required this.player,
    required this.hud,
    required this.cameraDirector,
    required this.onVictory,
    required this.onRestart,
    math.Random? random,
  }) : _random = random ?? math.Random();

  final World world;
  final GrafosLayoutConfig layout;
  final Archipelago archipelago;
  final GraphPresentation presentation;
  final CartographerBoss boss;
  final Player player;
  final GrafosHud hud;
  final CameraDirector cameraDirector;
  final void Function() onVictory;

  /// Põe o player de volta na ilha principal depois de uma derrota.
  final void Function() onRestart;

  final math.Random _random;

  CartographerStage _stage = CartographerStage.intro;
  CartographerStage get stage => _stage;

  double _timer = cartographerIntroDuration;
  double _inkTimer = inkOrbInterval;
  int _round = 0;
  int get round => _round;

  int hp = cartographerMaxHp;
  bool get isDefeated => hp <= 0;
  double get hpFraction => hp / cartographerMaxHp;

  double _exposedTotal = cartographerExposedDuration;
  double get exposedFraction => _stage == CartographerStage.exposed
      ? (_timer / _exposedTotal).clamp(0.0, 1.0)
      : 0;

  SearchKind get kind => _round.isEven ? SearchKind.bfs : SearchKind.dfs;

  SearchTrace? _trace;
  SearchTrace? get trace => _trace;
  int _stepIndex = 0;

  /// Ilha do Cartógrafo na rodada atual.
  int? _target;
  int? get target => _target;

  /// Menor número de saltos até ele quando a perseguição começou.
  int _hopBudget = 0;
  int get hopBudget => _hopBudget;
  int _hops = 0;
  int get hops => _hops;

  final List<InkOrb> _orbs = [];

  String get actLabel => switch (_stage) {
    CartographerStage.intro => 'O MAPA SE DESFAZ',
    CartographerStage.victory => 'MAPA COMPLETO',
    CartographerStage.defeated => 'PERDIDO',
    CartographerStage.drift ||
    CartographerStage.freezing => 'RODADA ${_round + 1} · DERIVA',
    _ => 'RODADA ${_round + 1} · ${kind.label}',
  };

  /// Do mapa fixado até o fim da perseguição, cada pouso numa ilha nova
  /// é um salto.
  bool get _countingHops =>
      _stage == CartographerStage.search ||
      _stage == CartographerStage.pathHold ||
      _stage == CartographerStage.chase;

  /// Vértice em que o player está (ou a última ilha em que pousou).
  int get playerVertex =>
      archipelago.standingIsland ?? archipelago.nearestIsland(player.position);

  @override
  void onMount() {
    super.onMount();
    _enterIntro();
  }

  // ---------------------------------------------------------------------------
  // Estágios
  // ---------------------------------------------------------------------------

  void _enterIntro() {
    _stage = CartographerStage.intro;
    _timer = cartographerIntroDuration;
    archipelago.targetSpeed = 1;
    boss
      ..teleportTo(_centerHover())
      ..show(CartographerPose.hovering);
    hud.announce('O CARTOGRAFO PERDIDO');
    hud.strip
      ..clear()
      ..hint = 'so e alcancavel por caminhos curtos';
  }

  void _enterDrift() {
    _stage = CartographerStage.drift;
    _timer = cartographerDriftDuration;
    _inkTimer = inkOrbInterval * 0.6;
    archipelago.targetSpeed = math.min(
      cartographerOrbitSpeedMax,
      1 + _round * cartographerOrbitSpeedStep,
    );
    presentation
      ..clearSearch()
      ..target = null;
    hud.strip
      ..clear()
      ..hint = 'o arquipelago se move · as arestas mudam';
    boss
      ..teleportTo(_centerHover())
      ..show(CartographerPose.hovering);
    cameraDirector.releaseFrame();
  }

  void _enterFreezing() {
    _stage = CartographerStage.freezing;
    archipelago.targetSpeed = 0;
    boss.cancelAttack();
    hud.strip.hint = 'o Cartografo fixa o mapa';
  }

  void _enterSearch() {
    final graph = archipelago.graph;
    final source = playerVertex;
    final distances = graph.distancesFrom(source);
    final reachable = distances.values.fold(0, math.max);
    if (reachable == 0) {
      // O player está numa ilha isolada: não há caminho, o mapa volta a
      // girar até o grafo se ligar de novo.
      hud.announce('nenhum caminho · o mapa gira');
      _round--;
      _enterEscape(fire: false);
      return;
    }

    final target = _pickTarget(source, distances);
    _target = target;
    // Os saltos contam desde que o mapa foi fixado: quem já sai pulando
    // durante a busca está gastando o mesmo caminho.
    _hopBudget = distances[target]!;
    _hops = 0;
    final trace = runSearch(graph, kind, target, goal: source);
    _trace = trace;
    _stepIndex = 0;

    presentation
      ..clearSearch()
      ..kind = kind
      ..target = target
      ..playerVertex = source
      ..trail.add(source);
    hud.strip
      ..clear()
      ..kind = kind
      ..hops = 0
      ..hopBudget = _hopBudget
      ..hint = kind == SearchKind.bfs
          ? 'BFS: visita por camadas, usando uma FILA'
          : 'DFS: mergulha fundo, usando uma PILHA';
    hud.announce(
      kind == SearchKind.bfs ? 'BUSCA EM LARGURA' : 'BUSCA EM PROFUNDIDADE',
    );

    _blinkTo(target);
    _stage = CartographerStage.search;
    _timer = cartographerSearchStep;
    cameraDirector.frame(
      focus: Vector2(layout.orbitCenter.x, layout.orbitCenter.y - 60),
      zoom: grafosSearchZoom,
    );
  }

  /// Um vértice longe do player: a distância desejada cresce com as
  /// rodadas. Na DFS, prefere alvos em que o caminho da DFS é mais longo
  /// que o mínimo, para a diferença aparecer.
  int _pickTarget(int source, Map<int, int> distances) {
    final eccentricity = distances.values.fold(0, math.max);
    final desired = math.min(
      cartographerMaxTargetDistance,
      cartographerMinTargetDistance + _round ~/ 2,
    );
    final wanted = math.min(desired, eccentricity);
    var candidates = [
      for (final MapEntry(key: v, value: d) in distances.entries)
        if (d == wanted) v,
    ];
    if (kind == SearchKind.dfs) {
      // Entre os alvos a até `wanted` saltos, os mais distantes em que a
      // DFS dá a volta mais longa.
      final floor = math.min(cartographerMinTargetDistance, wanted);
      var best = 0;
      final longer = <int>[];
      for (final MapEntry(key: v, value: d) in distances.entries) {
        if (d < floor || d > wanted) continue;
        final dfsHops =
            runSearch(
              archipelago.graph,
              SearchKind.dfs,
              v,
              goal: source,
            ).pathTo(source).length -
            1;
        if (dfsHops <= d) continue;
        if (d > best) {
          best = d;
          longer.clear();
        }
        if (d == best) longer.add(v);
      }
      if (longer.isNotEmpty) candidates = longer;
    }
    return candidates[_random.nextInt(candidates.length)];
  }

  void _applySearchStep(SearchStep step) {
    presentation
      ..visitOrder[step.vertex] = step.order
      ..depth[step.vertex] = step.depth
      ..current = step.vertex
      ..frontier = step.frontier.toSet();
    final parent = step.parent;
    if (parent != null) presentation.treeEdges.add(edgeOf(parent, step.vertex));
    hud.strip
      ..frontier = step.frontier
      ..visited = [...hud.strip.visited, step.vertex];
  }

  void _enterPathHold() {
    final trace = _trace!;
    final source = trace.goal!;
    final path = trace.pathTo(source);
    presentation
      ..path = path
      ..current = null;
    final length = path.length - 1;
    final minimum = archipelago.graph.distance(source, _target!) ?? length;
    hud.strip.hint = kind == SearchKind.bfs
        ? 'BFS acha o caminho minimo: $length saltos'
        : length > minimum
        ? 'DFS achou um caminho de $length saltos... e o menor?'
        : 'DFS achou um caminho de $length saltos';
    _stage = CartographerStage.pathHold;
    _timer = cartographerPathHold;
  }

  void _enterChase() {
    final target = _target!;
    if (kind == SearchKind.dfs) presentation.path = const [];
    _stage = CartographerStage.chase;
    _timer = math.max(
      cartographerChaseTimeMin,
      cartographerChaseTime - _round * cartographerChaseTimeStep,
    );
    _inkTimer = inkOrbInterval * 2;
    hud.strip
      ..kind = null
      ..hops = _hops
      ..hopBudget = _hopBudget
      ..timeLeft = _timer
      ..hint = kind == SearchKind.bfs
          ? 'siga o caminho minimo ate ${_label(target)}'
          : 'ache um caminho de $_hopBudget saltos ate ${_label(target)}';
    cameraDirector
      ..releaseFrame()
      ..frame(focus: player.position, weight: 0, zoom: grafosChaseZoom);
  }

  void _found() {
    _stage = CartographerStage.exposed;
    _exposedTotal = cartographerExposedDuration;
    _timer = _exposedTotal;
    final g = archipelago.geometry[_target!];
    boss
      ..cancelAttack()
      ..anchorPoint.setValues(g.x, g.groundY - 4)
      ..show(CartographerPose.exposed);
    hud.announce('ENCONTRADO EM $_hops SALTOS!');
    hud.strip
      ..hopBudget = null
      ..hops = null
      ..timeLeft = null
      ..hint = 'ataque! ele perdeu o escudo';
    cameraDirector
      ..releaseFrame()
      ..shake(amplitude: 5, duration: 0.3);
    _clearOrbs();
  }

  void _fail(String reason) {
    hud.announce(reason);
    _enterEscape(fire: true);
  }

  void _enterEscape({required bool fire}) {
    _stage = CartographerStage.escape;
    _timer = cartographerRecoverDuration;
    hud.strip
      ..hopBudget = null
      ..hops = null
      ..timeLeft = null;
    cameraDirector.releaseFrame();
    if (!fire) {
      boss
        ..cancelAttack()
        ..show(CartographerPose.blinking);
      return;
    }
    // Ele lança a rajada e só então some.
    boss.attack(
      onRelease: () {
        if (_stage != CartographerStage.escape) return;
        _fireBurst();
        boss.show(CartographerPose.blinking);
      },
    );
  }

  void _enterDefeated() {
    _stage = CartographerStage.defeated;
    _timer = cartographerDefeatDuration;
    _clearOrbs();
    presentation.clearSearch();
    hud.strip
      ..clear()
      ..hint = 'o Cartografo redesenha o mapa';
    hud.announce('DERROTA');
    archipelago.targetSpeed = 0.5;
    boss
      ..cancelAttack()
      ..show(CartographerPose.hovering);
    cameraDirector.releaseFrame();
  }

  void _restart() {
    hp = cartographerMaxHp;
    _round = 0;
    player.resetCombat();
    onRestart();
    _enterDrift();
  }

  void _enterVictory() {
    _stage = CartographerStage.victory;
    _clearOrbs();
    presentation
      ..clearSearch()
      ..target = null;
    hud.strip
      ..clear()
      ..hint = 'o Cartografo encontrou o caminho de casa';
    hud.announce('MAPA COMPLETO');
    archipelago.targetSpeed = 0.4;
    boss
      ..cancelAttack()
      ..show(CartographerPose.defeated);
    _pinBossToTarget();
    cameraDirector
      ..releaseFrame()
      ..shake(amplitude: 10, duration: 0.5);
    onVictory();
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
    _orbs.removeWhere((o) => o.isRemoved);
    _checkOrbHits();
    boss.faceTowards(player.position.x);
    if (!_countingHops) {
      presentation.playerVertex = archipelago.standingIsland;
    }

    switch (_stage) {
      case CartographerStage.intro:
        _timer -= dt;
        if (_timer <= 0) _enterDrift();
      case CartographerStage.drift:
        _timer -= dt;
        _tickInk(dt, inkOrbInterval);
        if (_timer <= 0) _enterFreezing();
      case CartographerStage.freezing:
        if (archipelago.speed == 0) _enterSearch();
      case CartographerStage.search:
        _timer -= dt;
        if (_timer <= 0) {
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
        hud.strip.timeLeft = math.max(0, _timer);
        _tickInk(dt, inkOrbInterval * 2);
        if (_timer <= 0) _fail('TEMPO ESGOTADO');
      case CartographerStage.exposed:
        _timer -= dt;
        if (_timer <= 0) _enterEscape(fire: false);
      case CartographerStage.escape:
        _timer -= dt;
        if (_timer <= 0) {
          _round++;
          _enterDrift();
        }
      case CartographerStage.defeated:
        _timer -= dt;
        if (_timer <= 0) _restart();
      case CartographerStage.victory:
        _pinBossToTarget();
    }
  }

  /// O player pousou na ilha [index] (chamado pelo jogo).
  void onPlayerLanded(int index) {
    if (!_countingHops) return;
    if (presentation.trail.isNotEmpty && presentation.trail.last == index) {
      return;
    }
    _hops++;
    presentation
      ..trail.add(index)
      ..playerVertex = index;
    hud.strip.hops = _hops;
    if (index == _target) {
      _found();
    } else if (_hops >= _hopBudget) {
      _fail('CAMINHO LONGO DEMAIS');
    }
  }

  /// A espada encostou em algo.
  void onSwordContact(PositionComponent target) {
    if (target is InkOrb) {
      if (!target.isDangerous) return;
      world.add(CombatFlash.hit(target.position.clone()));
      target.pop();
      return;
    }
    if (target is! CartographerBoss || isDefeated) return;
    if (!boss.canBeHit) {
      boss.flashDeflect();
      world.add(CombatFlash.miss(boss.bodyCenter));
      final away = player.position.x < boss.position.x ? -1.0 : 1.0;
      player.position.x += away * cartographerDeflectRecoil;
      return;
    }
    final heavy = player.attack.swing == SwordSwing.second;
    hp = math.max(
      0,
      hp - (heavy ? cartographerFinisherDamage : cartographerSwingDamage),
    );
    boss.flashHit();
    world.add(CombatFlash.hit(boss.bodyCenter));
    cameraDirector.shake(amplitude: heavy ? 6 : 3, duration: 0.2);
    if (isDefeated) _enterVictory();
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
  }

  void _checkOrbHits() {
    final body = _playerBody();
    for (final orb in _orbs) {
      if (!orb.isDangerous || orb.isRemoved) continue;
      if (orb.position.distanceTo(body) > inkOrbRadius + 16) continue;
      if (!player.takeCombatDamage(inkOrbDamage, reason: 'tinta')) continue;
      world.add(CombatFlash.hit(orb.position.clone()));
      player.knockback(direction: orb.velocity.x, speedX: 160, speedY: 220);
      cameraDirector.shake(amplitude: 6, duration: 0.25);
      orb.pop();
      if (player.isDefeated) {
        _enterDefeated();
        return;
      }
    }
  }

  void _clearOrbs() {
    for (final orb in _orbs) {
      orb.removeFromParent();
    }
    _orbs.clear();
  }

  // ---------------------------------------------------------------------------
  // Auxiliares
  // ---------------------------------------------------------------------------

  Vector2 _playerBody() => player.position - Vector2(0, 26);

  Vector2 _centerHover() => Vector2(
    layout.center.x,
    layout.center.groundY - cartographerHoverHeight - 90,
  );

  void _blinkTo(int island) {
    final g = archipelago.geometry[island];
    boss
      ..cancelAttack()
      ..teleportTo(Vector2(g.x, g.groundY - cartographerHoverHeight))
      ..show(CartographerPose.hovering);
  }

  String _label(int v) => GrafosLayoutConfig.vertexLabel(v);
}
