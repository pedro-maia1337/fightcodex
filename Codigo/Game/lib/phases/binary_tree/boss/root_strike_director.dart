// Conduz as etapas do Golpe da Raiz, da espera até a explosão.

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/player/player.dart';
import '../audio/binary_tree_audio.dart';
import '../binary_tree_assets.dart';
import '../config/tree_layout_config.dart';
import '../fx/arena_dim.dart';
import '../fx/cinematic_overlay.dart';
import '../fx/cinematic_time.dart';
import '../fx/strike_clips.dart';
import '../fx/strike_route_data.dart';
import 'ai/cart_tree.dart';
import 'ai/strike_route_ai.dart';
import 'binary_tree_boss.dart';
import 'root_strike_config.dart';
import 'strike_camera_framing.dart';
import 'strike_collision.dart';
import 'strike_feedback.dart';
import 'strike_priorities.dart';
import 'strike_scheduler.dart';
import 'strike_sprites.dart';
import 'strike_telegraph.dart';

enum RootStrikeStage { waiting, gaze, windup, travel, aftermath }

class RootStrikeDirector extends Component {
  RootStrikeDirector({
    required this.world,
    required this.boss,
    required this.player,
    required this.layout,
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.time,
    required this.audio,
  });

  final World world;
  final BinaryTreeBoss boss;
  final Player player;
  final TreeLayoutConfig layout;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final BinaryTreeAudio audio;

  late final StrikeClips _clips;
  late final StrikeSprites _sprites;
  late final StrikeTelegraph _telegraph;
  late final StrikeFeedback _feedback;
  late final StrikeCameraFraming _framing;
  late final StrikeCollision _collision;
  late final StrikeRouteAi _routeAi;
  final StrikeScheduler _scheduler = StrikeScheduler();

  double? _lastPlayerX;
  double _playerVelocityX = 0;

  RootStrikeStage _stage = RootStrikeStage.waiting;
  RootStrikeStage get stage => _stage;
  bool get isActive => _stage != RootStrikeStage.waiting;
  double _timer = rootStrikeFirstDelay;

  bool hold = false;
  double cooldown = rootStrikeCooldown;
  void Function()? onPlayerDefeated;

  StrikeClips get clips => _clips;

  StrikeRouteData? _route;
  double _sinceRelease = 0;
  int _nextStrike = 1;
  Vector2? _explosionAt;
  double _explosionHitRemaining = 0;

  @override
  Future<void> onLoad() async {
    _clips = await StrikeClips.load();
    _sprites = StrikeSprites(world: world, clips: _clips);
    _telegraph = StrikeTelegraph(
      sprites: _sprites,
      scheduler: _scheduler,
      overlay: overlay,
    );
    _feedback = StrikeFeedback(
      cameraDirector: cameraDirector,
      overlay: overlay,
      dim: dim,
      time: time,
    );
    _framing = StrikeCameraFraming(
      boss: boss,
      player: player,
      layout: layout,
      cameraDirector: cameraDirector,
    );
    _collision = StrikeCollision(player);
    _routeAi = StrikeRouteAi(
      model: await CartTree.load(binaryTreeStrikeCartPath),
      layout: layout,
    );
  }

  void triggerNow() {
    if (_stage == RootStrikeStage.waiting) {
      _timer = 0;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (dt <= 0) {
      return;
    }

    final playerX = player.position.x;
    _playerVelocityX = _lastPlayerX == null
        ? 0
        : (playerX - _lastPlayerX!) / dt;
    _lastPlayerX = playerX;

    _telegraph.update(dt);
    _scheduler.update(dt);

    switch (_stage) {
      case RootStrikeStage.waiting:
        _timer -= dt;
        if (_timer <= 0 && !player.isDefeated && !hold) {
          _beginStrike();
        }
      case RootStrikeStage.gaze:
        _timer -= dt;
        if (_timer <= 0) {
          _stage = RootStrikeStage.windup;
          boss.playPunch(onRelease: _release);
        }
      case RootStrikeStage.windup:
        break;
      case RootStrikeStage.travel:
        _updateTravel(dt);
      case RootStrikeStage.aftermath:
        _timer -= dt;
        if (_timer <= 0) {
          _stage = RootStrikeStage.waiting;
          _timer = cooldown;
        }
    }

    _updateExplosionHit(dt);

    if (_stage == RootStrikeStage.gaze ||
        _stage == RootStrikeStage.windup ||
        _stage == RootStrikeStage.travel) {
      _framing.frame(_route!);
    }
  }

  void _updateTravel(double dt) {
    _sinceRelease += dt;
    final route = _route!;
    while (_nextStrike < route.nodes.length &&
        _sinceRelease >= route.nodes[_nextStrike].strike!) {
      final depth = _nextStrike++;
      _onNodeReached(route.nodes[depth], depth);
    }
    if (_sinceRelease >= route.arrival) {
      _onArrived(route.impact);
      return;
    }
    final head = route.headAt(_sinceRelease);
    _telegraph.spentY = head.y;
    if (_collision.hitByCircle(head, rootFireballHitRadius)) {
      _hitPlayer(from: head);
    }
  }

  void _updateExplosionHit(double dt) {
    if (_explosionHitRemaining <= 0) {
      return;
    }
    _explosionHitRemaining -= dt;
    final at = _explosionAt;
    if (at != null && _collision.hitByExplosion(at)) {
      _hitPlayer(from: at);
    }
  }

  void _beginStrike() {
    final leaf = _routeAi.chooseLeaf(
      _clips.routes,
      StrikePlayerState.of(player, velocityX: _playerVelocityX),
    );
    final route = _clips.routes[leaf]!;
    _route = route;
    _sinceRelease = 0;
    _nextStrike = 1;

    _sprites.reset();
    _sprites.play(
      'boss_glow',
      at: boss.position,
      priority: rootStrikePriorityBossGlow,
    );
    _telegraph.begin(route, leaf);
    _feedback.begin();
    audio.strikeCharge();
    for (var depth = 0; depth < route.nodes.length; depth++) {
      _scheduler.after(
        route.nodes[depth].reveal,
        () => audio.strikeReveal(depth),
      );
    }

    _stage = RootStrikeStage.gaze;
    _timer = rootStrikeGazeDuration;
  }

  void _release() {
    final route = _route;
    if (route == null) {
      return;
    }
    _feedback.release();
    audio.strikeRelease();

    final slam = Vector2(boss.position.x, boss.baseY);
    _sprites
      ..play('release_burst', at: slam, priority: rootStrikePriorityBurst)
      ..play('release_light', at: slam, priority: rootStrikePriorityLight)
      ..play(
        'fireball_${route.nodes.last.index}',
        path: route.fireball,
        priority: rootStrikePriorityFireball,
      );
    _stage = RootStrikeStage.travel;
  }

  void _onNodeReached(StrikeNodeData node, int depth) {
    _feedback.nodeReached();
    audio.strikeNode(depth);
    _sprites
      ..play('node_struck', at: node.top, priority: rootStrikePriorityNode)
      ..play('node_burst', at: node.top, priority: rootStrikePriorityBurst);
  }

  void _onArrived(Vector2 impact) {
    _feedback.impact();
    audio.strikeImpact();
    _sprites
      ..play('scorch', at: impact, priority: rootStrikePriorityScorch)
      ..play('impact', at: impact, priority: rootStrikePriorityBurst)
      ..play('impact_light', at: impact, priority: rootStrikePriorityLight)
      ..fadeTelegraph(rootTelegraphFadeDuration);
    _telegraph.consumeAll();

    _explosionAt = impact;
    _explosionHitRemaining = rootExplosionHitWindow;

    _scheduler
      ..after(rootStrikeReleaseFrameDelay, _feedback.releaseCamera)
      ..after(rootStrikeOutroDelay, _feedback.end);
    _stage = RootStrikeStage.aftermath;
    _timer = rootStrikeOutroDelay + 0.4;
  }

  void _hitPlayer({required Vector2 from}) {
    if (!player.takeCombatDamage(rootStrikeDamage, reason: 'Golpe da Raiz')) {
      return;
    }
    final direction = player.position.x >= from.x ? 1.0 : -1.0;
    player.stagger(direction: direction);
    world.add(
      CombatFlash.hit(
        player.position - Vector2(0, rootStrikePlayerBodyHeight / 2),
      ),
    );
    _feedback.playerHit();

    if (player.isDefeated) {
      abort();
      final defeated = onPlayerDefeated;
      if (defeated != null) {
        defeated();
      } else {
        player.resetCombat();
      }
    }
  }

  void abort() {
    _sprites.fadeAll(rootTelegraphFadeDuration);
    _explosionHitRemaining = 0;
    _scheduler.clear();
    boss.cancelPunch();
    _feedback
      ..releaseCamera()
      ..end();
    _stage = RootStrikeStage.waiting;
    _timer = rootStrikeFirstDelay;
  }
}
