// Conduz a Fúria da Árvore: atos, perigos, derrota e vitória.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../audio/binary_tree_audio.dart';
import '../boss/binary_tree_boss.dart';
import '../boss/root_strike_config.dart';
import '../boss/root_strike_director.dart';
import '../boss/strike_collision.dart';
import '../boss/strike_priorities.dart';
import '../combat/boss_health.dart';
import '../combat/tree_combat_config.dart';
import '../combat/tree_sword_combat.dart';
import '../config/tree_layout_config.dart';
import '../fx/arena_dim.dart';
import '../fx/cinematic_overlay.dart';
import '../fx/cinematic_time.dart';
import '../fx/strike_clip.dart';
import 'burning_node.dart';
import 'ember_wisp.dart';
import 'fury_ambient.dart';
import 'fury_config.dart';
import 'fury_fx.dart';
import 'fury_hud.dart';
import 'root_eruption.dart';

enum FuryStage { cinematic, playing, defeated, victory }

class FuryDirector extends Component {
  FuryDirector({
    required this.world,
    required this.player,
    required this.boss,
    required this.layout,
    required this.strike,
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.time,
    required this.hud,
    required this.audio,
    this.onVictory,
    this.onDefeat,
    this.onAwaitRetry,
  });

  final World world;
  final Player player;
  final BinaryTreeBoss boss;
  final TreeLayoutConfig layout;
  final RootStrikeDirector strike;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final FuryHud hud;
  final BinaryTreeAudio audio;

  /// Chamado uma vez, quando o boss cai.
  final void Function()? onVictory;

  final void Function()? onDefeat;

  /// Chamado quando o cartão de derrota termina, com a função que recomeça a
  /// luta. Sem ele, a luta recomeça sozinha.
  final void Function(void Function() restart)? onAwaitRetry;

  final BossHealth health = BossHealth();

  late final FurySprites _sprites;
  late final StrikeCollision _collision;
  late final FuryAmbient _ambient;
  late final TreeSwordCombat _sword;
  final List<BurningNode> _nodes = [];
  final List<EmberWisp> _wisps = [];
  final List<RootEruption> _eruptions = [];
  final math.Random _random = math.Random();

  FuryStage _stage = FuryStage.cinematic;
  bool _started = false;
  int _act = 0;
  bool _wasExposed = false;
  double _stageTimer = 0;
  double _burnTimer = 0;
  double _wispTimer = 0;
  double _eruptionTimer = 0;

  FuryStage get stage => _stage;
  bool get isVictory => _stage == FuryStage.victory;
  FuryAct get act => furyActs[_act];
  String get actLabel => '${act.numeral} · ${act.name}';

  double get _floorY => layout.floor.hitbox.y;
  double get _width => layout.canvas.width;

  @override
  Future<void> onLoad() async {
    _sprites = await FurySprites.load();
    _collision = StrikeCollision(player);
    for (final node in layout.tree.nodes.where((n) => n.index != 0)) {
      final burning = BurningNode(
        node: node,
        fire: _sprites.fire,
        onIgnite: _onNodeIgnite,
      );
      _nodes.add(burning);
      await world.add(burning);
    }
    _ambient = FuryAmbient(
      arenaWidth: _width,
      floorY: _floorY,
      heart: Offset(boss.position.x, boss.position.y + 120),
    );
    await world.add(_ambient);
    strike
      ..onPlayerDefeated = _onDefeated
      ..onStrikeBegin = health.cover
      ..onImpact = _onStrikeImpact
      ..hold = true;
    _sword = TreeSwordCombat(
      world: world,
      player: player,
      boss: boss,
      health: health,
      cameraDirector: cameraDirector,
      overlay: overlay,
      time: time,
      hud: hud,
      audio: audio,
      clip: _clip,
      canHit: () => _stage == FuryStage.playing,
    )..onActBroken = _onActBroken;
  }

  void skipAct() {
    if (_stage == FuryStage.playing) {
      health.breakAct();
      _onActBroken();
    }
  }

  void onSwordContact(PositionComponent target) => _sword.onContact(target);

  @override
  void update(double dt) {
    super.update(dt);
    if (dt <= 0 || !strike.isMounted) {
      return;
    }
    if (!_started) {
      _started = true;
      _beginAct(0);
    }
    _wisps.removeWhere((w) => w.isRemoved);
    _eruptions.removeWhere((e) => e.isRemoved);
    _sword.update(dt);
    health.tick(dt);
    boss.exposed = health.isExposed;
    strike.guardRoot = _stage == FuryStage.playing;

    // Os mobs batem direto no Player, sem passar por [_hurt]: se um deles
    // zerar a vida, ninguém avisaria o diretor e a luta travaria.
    if (player.isDefeated) _onDefeated();

    switch (_stage) {
      case FuryStage.cinematic:
        _stageTimer -= dt;
        if (_stageTimer <= 0) {
          _endCinematic();
        }
      case FuryStage.defeated:
        if (_stageTimer > 0) {
          _stageTimer -= dt;
          if (_stageTimer <= 0) _awaitRetry();
        }
      case FuryStage.victory:
        break;
      case FuryStage.playing:
        _updatePlaying(dt);
    }
  }

  void _updatePlaying(double dt) {
    if (health.isDefeated) {
      _victory();
      return;
    }
    final actOver = health.actBroken;
    final exposed = health.isExposed;
    if (_wasExposed && !exposed && !actOver) {
      strike.postpone(treeBossRecoverDelay);
    }
    _wasExposed = exposed;
    strike.hold = actOver || exposed;
    if (actOver && !strike.isActive) {
      _advance();
      return;
    }

    _checkHazards();
    if (_stage != FuryStage.playing || strike.isActive || actOver) {
      return;
    }

    _burnTimer -= dt;
    if (_burnTimer <= 0) {
      _burnTimer = act.burnEvery;
      _igniteNodes();
    }
    final wispEvery = act.wispEvery;
    if (wispEvery != null) {
      _wispTimer -= dt;
      if (_wispTimer <= 0) {
        _wispTimer = wispEvery;
        _spawnWisp();
      }
    }
    final eruptionEvery = act.eruptionEvery;
    if (eruptionEvery != null) {
      _eruptionTimer -= dt;
      if (_eruptionTimer <= 0) {
        _eruptionTimer = eruptionEvery;
        _spawnEruption();
      }
    }
  }

  void _beginAct(int index) {
    _act = index;
    health.beginAct(index);
    _wasExposed = false;
    _burnTimer = act.burnEvery * 0.5;
    _wispTimer = (act.wispEvery ?? 0) * 0.4;
    _eruptionTimer = (act.eruptionEvery ?? 0) * 0.6;
    strike.cooldown = act.strikeCooldown;
    _ambient.intensity = index / (furyActs.length - 1);
    audio.act(index);

    _stage = FuryStage.cinematic;
    _stageTimer = furyActCinematicDuration;
    strike.hold = true;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = actLabel
      ..caption = act.tagline
      ..flash(furyFireLight, alpha: 0.35 + 0.15 * index, duration: 0.6);
    dim.target = 0.7;
    time.hitStop(0.08);
    cameraDirector
      ..frame(
        focus: Vector2(boss.position.x, boss.headY + 230),
        zoom: furyCinematicZoom,
      )
      ..shake(
        amplitude: 3 + 2.5 * index,
        duration: furyActCinematicDuration * 0.7,
      )
      ..kickZoom(amount: 0.06, duration: 0.6);
    _clip('boss_glow', boss.position, rootStrikePriorityBossGlow);
    _clip(
      'release_light',
      Vector2(boss.position.x, boss.baseY),
      rootStrikePriorityLight,
    );
  }

  void _endCinematic() {
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    cameraDirector.releaseFrame();
    strike.hold = false;
    _stage = FuryStage.playing;
  }

  void _onStrikeImpact(Vector2 impact) {
    if (_stage != FuryStage.playing || health.actBroken) {
      return;
    }
    health.expose(treeBossExposedDuration);
    audio.bossExposed();
    hud.announce('núcleo exposto · ataque!');
    _clip('boss_glow', boss.position, rootStrikePriorityBossGlow);
  }

  void _onActBroken() {
    if (health.isDefeated) {
      _victory();
      return;
    }
    strike.hold = true;
    hud.announce('a árvore enfurece!');
  }

  void _advance() {
    if (_act + 1 < furyActs.length) {
      _clearHazards();
      player.hp = math.min(playerMaxHp, player.hp + 1);
      _beginAct(_act + 1);
    } else {
      _victory();
    }
  }

  void _igniteNodes() {
    final idle = _nodes.where((n) => n.isIdle).toList();
    if (idle.isEmpty) {
      return;
    }
    double distance(BurningNode n) =>
        (n.node.x - player.position.x).abs() +
        (n.node.y - player.position.y).abs() * 0.5;
    idle.sort((a, b) => distance(a).compareTo(distance(b)));
    final picks = [idle.removeAt(0)];
    idle.shuffle(_random);
    picks.addAll(idle.take(act.burnCount - 1));
    for (final n in picks) {
      n.ignite();
      _clip('node_struck', Vector2(n.node.x, n.node.y), rootStrikePriorityNode);
    }
    audio
      ..nodeWarning()
      ..announce();
    final names = picks.map((n) => '${n.node.index}').join(' E ');
    hud.announce(
      picks.length == 1 ? 'nó $names em chamas!' : 'nós $names em chamas!',
    );
  }

  void _onNodeIgnite(BurningNode n) {
    audio.nodeIgnite();
    _clip('node_burst', Vector2(n.node.x, n.node.y), rootStrikePriorityBurst);
    cameraDirector.shake(amplitude: 3, duration: 0.25);
  }

  void _spawnWisp() {
    final alive = _wisps.where((w) => w.isDangerous).length;
    if (alive >= act.wispMax) {
      return;
    }
    final side = _random.nextBool() ? -1.0 : 1.0;
    final wisp = EmberWisp(
      position: Vector2(
        (player.position.x + side * 320).clamp(-40, _width + 40),
        (player.position.y - 230).clamp(60, _floorY - 200),
      ),
      animation: _sprites.wisp,
      player: player,
      bounds: Rect.fromLTRB(60, 120, _width - 60, _floorY - 60),
      floorY: _floorY,
      canAttack: () => _stage == FuryStage.playing && !strike.isActive,
      onAim: audio.wispAim,
      onDive: audio.wispDive,
    );
    _wisps.add(wisp);
    world.add(wisp);
    audio.wispSpawn();
    if (alive == 0) {
      audio.announce();
      hud.announce('ponteiro selvagem!');
    }
  }

  void _spawnEruption() {
    final xs = [
      for (var x = 90.0; x <= _width - 90; x += furyEruptionSpacing) x,
    ];
    final fromLeft = player.position.x > _width / 2;
    final eruption = RootEruption(
      xs: fromLeft ? xs : xs.reversed.toList(),
      floorY: _floorY,
      fire: _sprites.fire,
      onErupt: _onErupt,
    );
    _eruptions.add(eruption);
    world.add(eruption);
    audio
      ..eruptionRumble()
      ..announce();
    hud.announce('raízes irrompem · pule!');
    cameraDirector.shake(amplitude: 2, duration: furyEruptionTelegraph);
  }

  void _onErupt(double x) {
    final near = (x - player.position.x).abs() < 300;
    audio.eruptionBurst(near: near);
    cameraDirector.shake(amplitude: near ? 6 : 2.5, duration: 0.2);
    _clip('scorch', Vector2(x, _floorY), rootStrikePriorityScorch);
  }

  void _checkHazards() {
    final body = _collision.body;
    for (final n in _nodes) {
      if (n.isBurning && n.dangerZone.overlaps(body)) {
        _hurt(Vector2(n.node.x, n.node.y));
        if (_stage != FuryStage.playing) return;
      }
    }
    for (final w in List.of(_wisps)) {
      if (w.isDangerous &&
          _collision.hitByCircle(w.position, furyWispContactRadius)) {
        if (_hurt(w.position)) {
          w.recoil();
        }
        if (_stage != FuryStage.playing) return;
      }
    }
    for (final e in List.of(_eruptions)) {
      final zone = e.hit(body);
      if (zone != null) {
        _hurt(Vector2(zone.center.dx, zone.bottom));
        if (_stage != FuryStage.playing) return;
      }
    }
  }

  bool _hurt(Vector2 from) {
    if (!player.takeCombatDamage(furyHazardDamage, reason: 'Fúria da Árvore')) {
      return false;
    }
    player.stagger(direction: player.position.x >= from.x ? 1.0 : -1.0);
    world.add(
      CombatFlash.hit(
        player.position - Vector2(0, rootStrikePlayerBodyHeight / 2),
      ),
    );
    overlay.flash(furyDanger, alpha: 0.35, duration: 0.3);
    cameraDirector.shake(amplitude: 8, duration: 0.3);
    time.hitStop(0.06);
    if (player.isDefeated) {
      _onDefeated();
    }
    return true;
  }

  void _onDefeated() {
    if (_stage == FuryStage.defeated || _stage == FuryStage.victory) {
      return;
    }
    onDefeat?.call();
    strike
      ..abort()
      ..hold = true;
    _clearHazards();
    _stage = FuryStage.defeated;
    _stageTimer = furyDefeatDuration;
    audio.defeat();
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'DERROTA'
      ..caption = 'a árvore recomeça a busca'
      ..flash(furyDanger, alpha: 0.6, duration: 0.6);
    dim.target = 1;
    time
      ..hitStop(0.15)
      ..slowMotion(1.2, 0.3);
    cameraDirector
      ..frame(focus: player.position - Vector2(0, 30), zoom: 1.3)
      ..shake(amplitude: 10, duration: 0.6);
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
    health.reset();
    player.resetCombat();
    cameraDirector.releaseFrame();
    _beginAct(0);
  }

  void _victory() {
    if (_stage == FuryStage.victory) {
      return;
    }
    _stage = FuryStage.victory;
    strike
      ..abort()
      ..hold = true;
    health.cover();
    boss.collapse();
    audio.victory();
    _clearHazards();
    _ambient.intensity = 0;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'FURIA CONTIDA'
      ..caption = 'a árvore se aquieta'
      ..flash(rootStrikeVioletHot, alpha: 0.7, duration: 1.2);
    dim.target = 0.5;
    time
      ..hitStop(0.2)
      ..slowMotion(2.0, 0.25);
    cameraDirector
      ..frame(
        focus: Vector2(boss.position.x, boss.headY + 230),
        zoom: furyCinematicZoom,
      )
      ..shake(amplitude: 12, duration: 1.2);
    _clip(
      'impact_light',
      Vector2(boss.position.x, boss.baseY),
      rootStrikePriorityLight,
    );
    onVictory?.call();
  }

  void _clearHazards() {
    for (final n in _nodes) {
      n.extinguish();
    }
    for (final w in _wisps) {
      w.kill();
    }
    for (final e in _eruptions) {
      e.removeFromParent();
    }
    _eruptions.clear();
  }

  void _clip(String name, Vector2 at, int priority) {
    world.add(
      StrikeClip(strike.clips[name], at: at.clone(), priority: priority),
    );
  }
}
