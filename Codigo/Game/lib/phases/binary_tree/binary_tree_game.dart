import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, Rect;

import '../../shared/debug/debug_marker.dart';
import '../../shared/fx/camera_director.dart';
import '../../shared/fx/image_vignette.dart';
import '../../shared/fx/scene_parallax_layer.dart';
import '../../shared/fx/sprite_burst.dart';
import '../../shared/hud/code_panels.dart';
import '../../shared/mobs/phase_mob.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/physics/static_platform.dart';
import '../../shared/player/player.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/held_keys.dart';
import 'audio/binary_tree_audio.dart';
import 'binary_tree_assets.dart';
import 'binary_tree_fx_config.dart';
import 'binary_tree_phase.dart';
import 'boss/binary_tree_boss.dart';
import 'boss/root_strike_director.dart';
import 'boss/strike_priorities.dart';
import 'combat/tree_combat_config.dart';
import 'config/tree_layout_config.dart';
import 'fx/arena_dim.dart';
import 'fx/cinematic_overlay.dart';
import 'fx/cinematic_time.dart';
import 'fury/fury_config.dart';
import 'fury/fury_director.dart';
import 'fury/fury_hud.dart';

class BinaryTreeGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  BinaryTreeGame({super.onExit});

  @override
  PhaseDefinition get definition => binaryTreePhase;

  @override
  Vector2 get spawnPoint => _spawnPoint.clone();
  late final Vector2 _spawnPoint;

  @override
  bool get isCompleted => fury.isVictory;

  late final TreeLayoutConfig layout;
  late final Player player;
  late final BinaryTreeBoss boss;
  late final CameraDirector cameraDirector;
  late final RootStrikeDirector strikeDirector;
  late final CinematicOverlay cinematicOverlay;
  late final ArenaDim arenaDim;
  late final FuryDirector fury;
  late final PhaseMobSpawner mobSpawner;
  final BinaryTreeAudio audio = BinaryTreeAudio();

  final CinematicTime cinematicTime = CinematicTime();

  final List<StaticPlatform> nodePlatforms = [];
  late final StaticPlatform floorPlatform;

  bool _debugMarkersVisible = true;
  final List<DebugMarker> _debugMarkers = [];

  Set<LogicalKeyboardKey> _pressedKeys = {};

  void debugSetPressedKeysForTest(Set<LogicalKeyboardKey> keys) {
    _pressedKeys = Set.of(keys);
  }

  @override
  void releaseHeldKeys() => _pressedKeys = {};

  bool _interact() {
    if (!handleInteract()) return false;
    _pressedKeys = {};
    return true;
  }

  @override
  void onTouchAction(GameAction action) {
    if (action == GameAction.interact) _interact();
  }

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    layout = await TreeLayoutConfig.load();
    await audio.load();

    camera.viewfinder.visibleGameSize = Vector2(
      layout.canvas.width / binaryTreeCameraZoomFactor,
      layout.canvas.height / binaryTreeCameraZoomFactor,
    );
    camera.viewfinder.position = Vector2(
      layout.canvas.width / 2,
      layout.canvas.height / 2,
    );
    camera.viewfinder.anchor = Anchor.center;

    await _addBackgroundLayers();
    await _addFloor();
    await _addTreePlatforms();
    await _addBoss();

    _spawnPoint = Vector2(layout.spawn.x, layout.spawn.y);
    player = Player(
      position: _spawnPoint.clone(),
      getPressedKeys: () => _pressedKeys,
      deathZoneY: layout.deathZone.y,
      respawnPosition: _spawnPoint.clone(),
      onDeath: registrarMorte,
      onLanded: (footPosition, impactSpeed) {
        _spawnLandingDust(footPosition);
        audio.land(impactSpeed);
      },
      onDamaged: (_, _) => audio.playerHurt(),
      onJumped: (air) => audio.jump(air: air),
      onDashStarted: audio.dash,
      onSwing: audio.swing,
      onSwordContact: (target) {
        if (mobSpawner.handleSwordContact(target)) return;
        fury.onSwordContact(target);
      },
      displayScale: binaryTreePlayerDisplayScale,
      sword: treeSwordTuning,
    );
    world.add(player);

    await _addArenaWalls();
    await _addForeground();

    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: layout.canvas.width,
      worldHeight: layout.canvas.height,
      followVertical: true,
      verticalLookahead: binaryTreeVerticalLookahead,
    );
    await add(cameraDirector);

    await _addRootStrike();
    await _addFury();

    await _addDebugMarkers();

    camera.viewport.add(
      await ImageVignette.load(
        camera: camera,
        assetPath: binaryTreeVignetteAssetPath,
        baseDarken: binaryTreeVignetteBaseDarken,
        opacity: binaryTreeVignetteOpacity,
        priority: binaryTreePriorityVignette,
      ),
    );
  }

  Future<void> _addBackgroundLayers() async {
    await _addParallaxLayer(
      binaryTreeSkyFarAssetPath,
      binaryTreeParallaxFar,
      binaryTreePriorityBackgroundFar,
    );
    await _addParallaxLayer(
      binaryTreeCastlesMidAssetPath,
      binaryTreeParallaxMid,
      binaryTreePriorityBackgroundMid,
    );
    await _addParallaxLayer(
      binaryTreeCanopyNearAssetPath,
      binaryTreeParallaxCanopy,
      binaryTreePriorityBackgroundCanopy,
    );
  }

  Future<void> _addParallaxLayer(
    String assetPath,
    double factor,
    int priority,
  ) async {
    final image = await Flame.images.load(assetPath);
    final nativeWidth = image.width.toDouble();
    final nativeHeight = image.height.toDouble();

    final visibleWidth = layout.canvas.width / binaryTreeCameraZoomFactor;
    final visibleHeight = layout.canvas.height / binaryTreeCameraZoomFactor;
    final maxDeltaX = (layout.canvas.width - visibleWidth) / 2;
    final maxDeltaY = (layout.canvas.height - visibleHeight) / 2;
    final coverageWidth =
        (visibleWidth + 2 * factor * maxDeltaX) *
        binaryTreeParallaxMarginSafety;
    final coverageHeight =
        (visibleHeight + 2 * factor * maxDeltaY) *
        binaryTreeParallaxMarginSafety;
    final sizeX = math.max(coverageWidth, nativeWidth);
    final sizeY = math.max(coverageHeight, nativeHeight);
    final referencePosition = Vector2(
      layout.canvas.width / 2,
      layout.canvas.height / 2,
    );

    await world.add(
      SceneParallaxLayer(
        camera: camera,
        sprite: Sprite(image),
        parallaxFactor: factor,
        size: Vector2(sizeX, sizeY),
        position: Vector2(
          referencePosition.x - sizeX / 2,
          referencePosition.y - sizeY / 2,
        ),
        referencePosition: referencePosition,
        priority: priority,
      ),
    );
  }

  Future<void> _addFloor() async {
    final image = await Flame.images.load(
      binaryTreeAssetRoot + layout.floor.assetPath,
    );
    await world.add(
      SpriteComponent(
        sprite: Sprite(image),
        position: Vector2(layout.floor.positionX, layout.floor.positionY),
        size: Vector2(layout.floor.width, layout.floor.height),
        priority: binaryTreePriorityFloor,
      ),
    );

    final hitbox = layout.floor.hitbox;
    floorPlatform = StaticPlatform(
      position: Vector2(hitbox.x, hitbox.y),
      size: Vector2(hitbox.width, hitbox.height),
    );
    await world.add(floorPlatform);
  }

  Future<void> _addTreePlatforms() async {
    final image = await Flame.images.load(
      binaryTreeAssetRoot + layout.tree.assetPath,
    );
    await world.add(
      SpriteComponent(
        sprite: Sprite(image),
        position: Vector2(layout.tree.positionX, layout.tree.positionY),
        size: Vector2(
          image.width * layout.tree.scale,
          image.height * layout.tree.scale,
        ),
        priority: binaryTreePriorityTree,
      ),
    );

    for (final node in layout.tree.nodes) {
      final platform = StaticPlatform(
        position: Vector2(node.x - node.halfWidth, node.y),
        size: Vector2(node.halfWidth * 2, nodeColliderThickness),
      );
      nodePlatforms.add(platform);
      await world.add(platform);
    }
  }

  Future<void> _addBoss() async {
    boss = BinaryTreeBoss(position: Vector2(layout.boss.x, layout.boss.y));
    await world.add(boss);
  }

  Future<void> _addRootStrike() async {
    arenaDim = ArenaDim(
      bounds: Rect.fromLTWH(
        -layout.canvas.width,
        -layout.canvas.height,
        layout.canvas.width * 3,
        layout.canvas.height * 3,
      ),
      priority: rootStrikePriorityDim,
    );
    await world.add(arenaDim);

    cinematicOverlay = CinematicOverlay(
      camera: camera,
      priority: binaryTreePriorityCinematicOverlay,
    );
    await camera.viewport.add(cinematicOverlay);

    strikeDirector = RootStrikeDirector(
      world: world,
      boss: boss,
      player: player,
      layout: layout,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      dim: arenaDim,
      time: cinematicTime,
      audio: audio,
    );
    await add(strikeDirector);
  }

  Future<void> _addFury() async {
    final hud = FuryHud(
      playerHp: () => player.hp,
      actLabel: () => fury.actLabel,
      bossName: treeBossName,
      bossHp: () => fury.health.fraction,
      bossThresholds: () => fury.health.thresholds,
      bossExposed: () => fury.health.exposedFraction,
      hidden: () => cinematicOverlay.isActive,
    );
    fury = FuryDirector(
      world: world,
      player: player,
      boss: boss,
      layout: layout,
      strike: strikeDirector,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      dim: arenaDim,
      time: cinematicTime,
      hud: hud,
      audio: audio,
      onVictory: onPhaseCompleted,
      onDefeat: () {
        registrarMorte();
        mobSpawner.reset();
      },
      onAwaitRetry: oferecerRecomeco,
    );
    await camera.viewport.add(hud);
    // O código do Golpe da Raiz, acima da faixa de cinema do golpe.
    await camera.viewport.add(
      CodePanels(
        board: strikeDirector.board,
        hidden: () => fury.stage != FuryStage.playing,
        style: binaryTreeCodeStyle,
        priority: binaryTreePriorityCinematicOverlay + 1,
      ),
    );
    await add(fury);
    mobSpawner = PhaseMobSpawner(
      world: world,
      player: player,
      spec: kFolhaOrfaSpec,
      maxAlive: 3,
      initialDelay: 2.0,
      staggerDelay: 2.4,
      respawnDelay: 8.5,
      isFightActive: () =>
          !fury.isVictory && !cinematicOverlay.isActive && !player.controlsLocked,
      isVictory: () => fury.isVictory,
      spawnProvider: _mobSpawnPoint,
    );
    await add(mobSpawner);
  }

  /// Folga entre a patrulha e as pontas do chão.
  static const double _mobFloorMargin = 90;

  /// Distância mínima do jogador e de outro mob ao surgir.
  static const double _mobSpawnClearance = 240;
  static const double _mobSpacing = 120;

  /// Um ponto do chão longe do jogador (para não nascer em cima dele) e dos
  /// outros mobs; entre os candidatos, alterna a cada tentativa.
  MobSpawnPoint? _mobSpawnPoint(int attempt) {
    final left = floorPlatform.position.x + _mobFloorMargin;
    final right = floorPlatform.position.x + floorPlatform.size.x - _mobFloorMargin;
    final taken = [
      for (final mob in mobSpawner.aliveMobs) mob.position.x,
      ?mobSpawner.pendingSpawn?.position.x,
    ];
    const ratios = [0.12, 0.30, 0.50, 0.70, 0.88];
    final candidates = [
      for (final r in ratios) left + (right - left) * r,
    ];
    bool clear(double x) => taken.every((t) => (t - x).abs() >= _mobSpacing);
    final far = candidates
        .where((x) => (x - player.position.x).abs() >= _mobSpawnClearance && clear(x))
        .toList();
    final double spawnX;
    if (far.isNotEmpty) {
      spawnX = far[attempt % far.length];
    } else {
      // Sem ponto longe o bastante: o mais distante do jogador.
      candidates.sort(
        (a, b) => (b - player.position.x).abs().compareTo((a - player.position.x).abs()),
      );
      spawnX = candidates.first;
    }
    return MobSpawnPoint(
      position: Vector2(spawnX, floorPlatform.platformTopY),
      minX: left,
      maxX: right,
    );
  }

  @override
  void update(double dt) {
    super.update(cinematicTime.scale(dt));
  }

  @override
  void pauseEngine() {
    super.pauseEngine();
    audio.pause();
  }

  @override
  void resumeEngine() {
    super.resumeEngine();
    audio.resume();
  }

  @override
  void onRemove() {
    audio.dispose();
    super.onRemove();
  }

  Future<void> _addForeground() async {
    final image = await Flame.images.load(binaryTreeForegroundFrameAssetPath);
    await world.add(
      SpriteComponent(
        sprite: Sprite(image),
        position: Vector2.zero(),
        size: Vector2(layout.canvas.width, layout.canvas.height),
        priority: binaryTreePriorityForeground,
      ),
    );
  }

  Future<void> _addArenaWalls() async {
    const thickness = 80.0;
    final height = layout.canvas.height;
    await world.add(
      ArenaWall(left: -thickness, top: 0, height: height, thickness: thickness),
    );
    await world.add(
      ArenaWall(
        left: layout.canvas.width,
        top: 0,
        height: height,
        thickness: thickness,
      ),
    );
  }

  Future<void> _spawnLandingDust(Vector2 footPosition) async {
    await world.add(await SpriteBurst.dustPoof(footPosition));
  }

  Future<void> _addDebugMarkers() async {
    for (final node in layout.tree.nodes) {
      final marker = DebugMarker(
        position: Vector2(node.x, node.y),
        color: const Color(0xFF00E5FF),
      );
      _debugMarkers.add(marker);
      await world.add(marker);
    }

    final floorMarker = DebugMarker(
      position: Vector2(layout.spawn.x, layout.floor.hitbox.y),
      color: const Color(0xFFFFEB3B),
    );
    _debugMarkers.add(floorMarker);
    await world.add(floorMarker);
  }

  void _toggleDebugMarkers() {
    _debugMarkersVisible = !_debugMarkersVisible;
    for (final marker in _debugMarkers) {
      if (_debugMarkersVisible) {
        if (marker.parent == null) {
          world.add(marker);
        }
      } else {
        marker.removeFromParent();
      }
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    // O Esc sobe para a telae abre as configurações.
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final settings = GameSettings.instance;
    // Com a conquista na tela, o primeiro E só fecha a animação.
    if (event is KeyDownEvent &&
        settings.matches(GameAction.interact, event.logicalKey) &&
        _interact()) {
      return KeyEventResult.handled;
    }
    _pressedKeys = keysPressed;

    if (event is! KeyDownEvent || settings.isBound(event.logicalKey)) {
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyM) {
      _toggleDebugMarkers();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyB) {
      strikeDirector.triggerNow();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyN) {
      fury.skipAct();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyR) {
      player.onPlayerDeath();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}

const double nodeColliderThickness = 10;
