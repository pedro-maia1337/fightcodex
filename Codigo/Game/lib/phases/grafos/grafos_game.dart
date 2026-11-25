import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, Rect;

import '../../shared/debug/debug_help_overlay.dart';
import '../../shared/fx/camera_director.dart';
import '../../shared/fx/cinematic/arena_dim.dart';
import '../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../shared/fx/cinematic/cinematic_time.dart';
import '../../shared/fx/contact_shadow.dart';
import '../../shared/fx/image_vignette.dart';
import '../../shared/fx/scene_parallax_layer.dart';
import '../../shared/fx/sprite_burst.dart';
import '../../shared/mobs/phase_mob.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/player/player.dart';
import '../../shared/hud/code_panels.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/held_keys.dart';
import 'audio/grafos_audio.dart';
import 'boss/cartographer_acts.dart';
import 'boss/cartographer_boss.dart';
import 'boss/cartographer_config.dart';
import 'boss/cartographer_director.dart';
import 'config/grafos_layout_config.dart';
import 'fx/grafos_clips.dart';
import 'grafos_assets.dart';
import 'grafos_debug_keys.dart';
import 'grafos_fx_config.dart';
import 'grafos_phase.dart';
import 'hazards/wind_streaks.dart';
import 'hud/grafos_code.dart';
import 'hud/grafos_hud.dart';
import 'world/archipelago.dart';
import 'world/chase_guides.dart';
import 'world/graph_island.dart';
import 'world/graph_overlay.dart';

class GrafosGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  GrafosGame({super.onExit, this.random});

  /// Sorteio dos alvos do Cartógrafo; fixo nos testes.
  final math.Random? random;

  @override
  PhaseDefinition get definition => grafosPhase;

  @override
  Vector2 get spawnPoint => _spawnPoint.clone();
  late final Vector2 _spawnPoint;

  /// A fase termina quando o Cartógrafo é derrotado.
  @override
  bool get isCompleted => director.isDefeated;

  late final GrafosLayoutConfig layout;
  late final Player player;
  late final CameraDirector cameraDirector;
  late final Archipelago archipelago;
  late final CartographerBoss boss;
  late final CartographerDirector director;
  late final PhaseMobSpawner mobSpawner;
  late final GrafosHud hud;
  late final CinematicOverlay cinematicOverlay;
  late final ArenaDim arenaDim;
  late final ArenaDim skyMood;
  late final WindStreaks windStreaks;
  late final ContactShadow bossShadow;
  late final GrafosClips clips;
  late final TargetBeacon beacon;
  late final ChaseTag chaseTag;
  final GraphPresentation presentation = GraphPresentation();
  final GrafosAudio audio = GrafosAudio();
  final CinematicTime cinematicTime = CinematicTime();

  DebugHelpOverlay? _debugLegend;

  /// Uma ilha por vértice, na ordem de `layout.islands` (0 = principal).
  final List<GraphIsland> islands = [];

  /// Última ilha em que o player pisou; é onde ele renasce ao cair.
  int _checkpointIsland = 0;
  int get checkpointIsland => _checkpointIsland;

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

  /// Ponto logo acima do centro do chão da ilha [index], onde ela está agora.
  Vector2 islandStandPoint(int index) {
    final island = islands[index];
    return Vector2(island.position.x, island.position.y - 2);
  }

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    layout = await GrafosLayoutConfig.load();
    await audio.load();
    clips = await GrafosClips.load();

    camera.viewfinder.visibleGameSize = Vector2(
      grafosVisibleWidth,
      grafosVisibleHeight,
    );
    camera.viewfinder.position = Vector2(
      layout.canvas.width / 2,
      layout.canvas.height / 2,
    );
    camera.viewfinder.anchor = Anchor.center;

    await _addBackgroundLayers();
    await _addArchipelago();

    _spawnPoint = islandStandPoint(0);
    player = Player(
      position: _spawnPoint.clone(),
      getPressedKeys: () => _pressedKeys,
      deathZoneY: layout.deathZone.y,
      respawnPosition: _spawnPoint.clone(),
      respawnPointProvider: () => islandStandPoint(_checkpointIsland),
      onDeath: () {
        registrarMorte();
        director.onPlayerFell();
      },
      platformIndexOf: _islandIndexOf,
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
        director.onSwordContact(target);
      },
      displayScale: grafosPlayerDisplayScale,
      sword: cartographerSwordTuning,
    );
    world.add(player);
    archipelago
      ..player = player
      ..standingIsland = 0;

    await _addArenaWalls();

    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: layout.canvas.width,
      worldHeight: layout.canvas.height,
      followVertical: true,
      verticalLookahead: grafosVerticalLookahead,
    );
    await add(cameraDirector);

    await _addCinematics();
    await _addBoss();

    camera.viewport.add(
      await ImageVignette.load(
        camera: camera,
        assetPath: grafosVignetteAssetPath,
        baseDarken: grafosVignetteBaseDarken,
        opacity: grafosVignetteOpacity,
        priority: grafosPriorityVignette,
      ),
    );
  }

  /// Faixas e cartão das cinemáticas, o escurecer da arena durante elas e
  /// o escurecer do céu a cada ato.
  Future<void> _addCinematics() async {
    final bounds = Rect.fromLTWH(
      -layout.canvas.width,
      -layout.canvas.height,
      layout.canvas.width * 3,
      layout.canvas.height * 3,
    );
    arenaDim = ArenaDim(bounds: bounds, priority: grafosPriorityDim);
    skyMood = ArenaDim(
      bounds: bounds,
      priority: grafosPriorityMood,
      stiffness: 0.8,
    );
    await world.add(arenaDim);
    await world.add(skyMood);
    cinematicOverlay = CinematicOverlay(
      camera: camera,
      priority: grafosPriorityCinematic,
      accent: grafosCinematicAccent,
      accentHot: grafosCinematicAccentHot,
      captionColor: grafosCinematicCaption,
    );
    await camera.viewport.add(cinematicOverlay);
  }

  @override
  void update(double dt) {
    super.update(cinematicTime.scale(dt));
    _updateBossShadow();
  }

  /// A sombra do Cartógrafo fica no chão da ilha sobre a qual ele está.
  void _updateBossShadow() {
    if (!bossShadow.isMounted) return;
    final island = islands[director.bossIsland];
    bossShadow.position.setValues(boss.position.x, island.position.y);
    bossShadow.opacity =
        grafosBossShadowOpacity *
        boss.visibility *
        (boss.pose == CartographerPose.defeated ? 0 : 1);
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

  Future<void> _addBackgroundLayers() async {
    await _addCoveringParallaxLayer(
      grafosSkyAssetPath,
      grafosParallaxSky,
      grafosPrioritySky,
    );

    final reference = Vector2(
      layout.canvas.width / 2,
      layout.canvas.height / 2,
    );
    final farIsland = await Flame.images.load(grafosFarIslandAssetPath);
    for (final (dx, dy, scale) in grafosFarIslands) {
      final size = Vector2(farIsland.width * scale, farIsland.height * scale);
      await world.add(
        SceneParallaxLayer(
          camera: camera,
          sprite: Sprite(farIsland),
          parallaxFactor: grafosParallaxFarIslands,
          size: size,
          position: Vector2(
            reference.x + dx - size.x / 2,
            reference.y + dy - size.y / 2,
          ),
          referencePosition: reference,
          priority: grafosPriorityFarIslands,
          opacity: grafosFarIslandsOpacity,
        ),
      );
    }

    await _addCoveringParallaxLayer(
      grafosCloudsFarAssetPath,
      grafosParallaxCloudsFar,
      grafosPriorityCloudsFar,
    );
    await _addCoveringParallaxLayer(
      grafosCloudsNearAssetPath,
      grafosParallaxCloudsNear,
      grafosPriorityCloudsNear,
    );
  }

  /// Camada que cobre a tela inteira em qualquer posição da câmera (também
  /// com o zoom aberto do mapeamento), escalada sem distorcer a arte.
  Future<void> _addCoveringParallaxLayer(
    String assetPath,
    double factor,
    int priority,
  ) async {
    final image = await Flame.images.load(assetPath);
    final nativeWidth = image.width.toDouble();
    final nativeHeight = image.height.toDouble();

    final visibleWidth = grafosVisibleWidth / grafosSearchZoom;
    final visibleHeight = grafosVisibleHeight / grafosSearchZoom;
    final maxDeltaX = (layout.canvas.width - visibleWidth) / 2;
    final maxDeltaY = (layout.canvas.height - visibleHeight) / 2;
    final coverageWidth =
        (visibleWidth + 2 * factor * maxDeltaX) * grafosParallaxMarginSafety;
    final coverageHeight =
        (visibleHeight + 2 * factor * maxDeltaY) * grafosParallaxMarginSafety;
    final scale = math.max(
      coverageWidth / nativeWidth,
      coverageHeight / nativeHeight,
    );
    final sizeX = nativeWidth * scale;
    final sizeY = nativeHeight * scale;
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

  Future<void> _addArchipelago() async {
    final geometry = layout.geometryAt(0);
    for (final spec in layout.islands) {
      final image = await Flame.images.load(
        grafosAssetRoot + spec.sprite.assetPath,
      );
      final g = geometry[spec.index];
      final island = GraphIsland(
        spec: spec,
        image: Sprite(image),
        spriteScale: layout.sprites.scale,
        halfWidth: g.halfWidth,
        position: Vector2(g.x, g.groundY),
      );
      islands.add(island);
      await world.add(island);
    }

    archipelago = Archipelago(layout: layout, islands: islands);
    await world.add(archipelago);
    await world.add(
      GraphEdgeLayer(
        archipelago: archipelago,
        islands: islands,
        presentation: presentation,
      ),
    );
    await world.add(
      GraphVertexLayer(
        islands: islands,
        presentation: presentation,
        archipelago: archipelago,
      ),
    );
    final ring = layout.rings.last;
    windStreaks = WindStreaks(
      center: Vector2(layout.orbitCenter.x, layout.orbitCenter.y),
      radiusX: ring.radiusX * 1.15,
      radiusY: ring.radiusY * 1.15,
    );
    await world.add(windStreaks);
  }

  Future<void> _addBoss() async {
    boss = CartographerBoss(position: islandStandPoint(0));
    await world.add(boss);
    bossShadow = await ContactShadow.load(
      width: grafosBossShadowWidth,
      baseOpacity: 0,
      priority: grafosPriorityBossShadow,
    );
    await world.add(bossShadow);

    beacon = TargetBeacon(islands: islands);
    chaseTag = ChaseTag(follow: () => player.position, islands: islands);
    await world.add(beacon);
    await world.add(chaseTag);

    hud = GrafosHud(
      playerHp: () => player.hp,
      actLabel: () => director.actLabel,
      bossHp: () => director.hpFraction,
      bossExposed: () => director.exposedFraction,
      bossThresholds: () => director.thresholds,
      hidden: () => director.hudHidden,
      target: _targetOnScreen,
    );
    await camera.viewport.add(hud);

    director = CartographerDirector(
      world: world,
      layout: layout,
      archipelago: archipelago,
      islands: islands,
      presentation: presentation,
      boss: boss,
      player: player,
      hud: hud,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      dim: arenaDim,
      mood: skyMood,
      time: cinematicTime,
      wind: windStreaks,
      audio: audio,
      clips: clips,
      beacon: beacon,
      chaseTag: chaseTag,
      onVictory: onPhaseCompleted,
      onIslandCollapsed: (_) => _checkpointIsland = 0,
      onAwaitRetry: oferecerRecomeco,
      onRestart: () {
        registrarMorte();
        mobSpawner.reset();
        _checkpointIsland = 0;
        archipelago.standingIsland = 0;
        player.position.setFrom(islandStandPoint(0));
      },
      random: random,
    );
    await add(director);
    // O código da busca que ele roda (painéis Terminal e Memória).
    final code = GrafosCodeSync(director: director, strip: hud.strip);
    await add(code);
    await camera.viewport.add(
      CodePanels(
        board: code.board,
        hidden: () => director.hudHidden,
        style: grafosCodeStyle,
        priority: grafosPriorityCinematic + 1,
      ),
    );
    mobSpawner = PhaseMobSpawner(
      world: world,
      player: player,
      spec: kVerticeIsoladoSpec,
      maxAlive: 3,
      initialDelay: 2.0,
      staggerDelay: 2.2,
      respawnDelay: 8.0,
      isFightActive: () =>
          !director.isDefeated && !cinematicOverlay.isActive && !player.controlsLocked,
      isVictory: () => director.isDefeated,
      spawnProvider: _mobSpawnPoint,
    );
    await add(mobSpawner);
  }

  /// Altura em que o Vértice Isolado flutua acima do chão da ilha.
  static const double _mobHoverHeight = 46;

  /// Quanto ele pode passar da borda da ilha (flutua, não cai).
  static const double _mobEdgeOverhang = 24;

  /// Ilha firme, sem mob, que não está tremendo, não é a do jogador nem a
  /// do Cartógrafo e fica longe o bastante para o mob não nascer em cima
  /// do jogador — mas perto o bastante para entrar na luta.
  MobSpawnPoint? _mobSpawnPoint(int attempt) {
    final pending = mobSpawner.pendingSpawn?.platform;
    final taken = <PositionComponent>{
      for (final mob in mobSpawner.aliveMobs)
        if (mob.platform != null) mob.platform!,
      ?pending,
    };
    final free = [
      for (final island in islands)
        if (island.isSolid &&
            !island.isWarning &&
            !taken.contains(island) &&
            island.index != archipelago.standingIsland &&
            island.index != director.bossIsland)
          island,
    ];
    if (free.isEmpty) return null;

    double distance(GraphIsland i) =>
        (i.position.x - player.position.x).abs() +
        (i.position.y - player.position.y).abs() * 0.6;
    free.sort((a, b) => distance(a).compareTo(distance(b)));
    final inRange = free
        .where((i) => distance(i) > 220 && distance(i) < 760)
        .toList();
    final island = inRange.isNotEmpty
        ? inRange[attempt % math.min(3, inRange.length)]
        : free.last;

    final half = island.size.x / 2;
    return MobSpawnPoint(
      position: Vector2(island.position.x, island.position.y - _mobHoverHeight),
      minX: island.position.x - half - _mobEdgeOverhang,
      maxX: island.position.x + half + _mobEdgeOverhang,
      platform: island,
    );
  }

  /// Onde o alvo da caçada aparece na tela (para a seta do HUD).
  (Vector2, String)? _targetOnScreen() {
    final target = director.huntTarget;
    if (target == null) return null;
    final at = islands[target].position - Vector2(0, 60);
    return (
      camera.localToGlobal(at),
      GrafosLayoutConfig.vertexLabel(target),
    );
  }

  int? _islandIndexOf(PlayerPlatform platform) {
    if (platform is! GraphIsland) return null;
    final index = platform.index;
    _checkpointIsland = index;
    archipelago.standingIsland = index;
    director.onPlayerLanded(index);
    return index;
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

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    // O Esc sobe para a tela e abre as configurações.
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

    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyR:
        player.onPlayerDeath();
      case LogicalKeyboardKey.keyN:
        director.skipAct();
      case LogicalKeyboardKey.keyB:
        director.forceSearch();
      case LogicalKeyboardKey.digit1:
        director.debugNextAttack(CartographerAttack.dfsRoute);
      case LogicalKeyboardKey.digit2:
        director.debugNextAttack(CartographerAttack.dijkstraRoute);
      case LogicalKeyboardKey.digit3:
        director.debugNextAttack(CartographerAttack.dive);
      case LogicalKeyboardKey.digit4:
        director.debugNextAttack(CartographerAttack.trace);
      case LogicalKeyboardKey.keyP:
        director.debugDamage(3);
      case LogicalKeyboardKey.keyM:
        presentation.showDegrees = !presentation.showDegrees;
      case LogicalKeyboardKey.keyH:
        _toggleDebugLegend();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _toggleDebugLegend() {
    final legend = _debugLegend;
    if (legend != null) {
      legend.removeFromParent();
      _debugLegend = null;
      return;
    }
    final created = DebugHelpOverlay(
      position: Vector2(16, 120),
      lines: grafosDebugLegend,
    )..priority = grafosPriorityDebug;
    _debugLegend = created;
    camera.viewport.add(created);
  }
}
