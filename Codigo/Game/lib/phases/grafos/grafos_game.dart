import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../../shared/fx/camera_director.dart';
import '../../shared/fx/scene_parallax_layer.dart';
import '../../shared/fx/sprite_burst.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/player/player.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/held_keys.dart';
import 'boss/cartographer_boss.dart';
import 'boss/cartographer_config.dart';
import 'boss/cartographer_director.dart';
import 'config/grafos_layout_config.dart';
import 'grafos_assets.dart';
import 'grafos_fx_config.dart';
import 'grafos_phase.dart';
import 'hud/grafos_hud.dart';
import 'world/archipelago.dart';
import 'world/graph_island.dart';
import 'world/graph_overlay.dart';

class GrafosGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  GrafosGame({this.onNextPhase, this.random});

  final void Function()? onNextPhase;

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
  late final GrafosHud hud;
  final GraphPresentation presentation = GraphPresentation();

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
    if (unlockedAchievement.value != null) {
      unlockedAchievement.value = null;
      return true;
    }
    final next = onNextPhase;
    if (next == null) return false;
    _pressedKeys = {};
    next();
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
      platformIndexOf: _islandIndexOf,
      onLanded: (footPosition, _) => _spawnLandingDust(footPosition),
      onSwordContact: (target) => director.onSwordContact(target),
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

    await _addBoss();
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
      GraphVertexLayer(islands: islands, presentation: presentation),
    );
  }

  Future<void> _addBoss() async {
    boss = CartographerBoss(position: islandStandPoint(0));
    await world.add(boss);

    hud = GrafosHud(
      playerHp: () => player.hp,
      actLabel: () => director.actLabel,
      bossHp: () => director.hpFraction,
      bossExposed: () => director.exposedFraction,
      hidden: () => false,
    );
    await camera.viewport.add(hud);

    director = CartographerDirector(
      world: world,
      layout: layout,
      archipelago: archipelago,
      presentation: presentation,
      boss: boss,
      player: player,
      hud: hud,
      cameraDirector: cameraDirector,
      onVictory: onPhaseCompleted,
      onRestart: () {
        _checkpointIsland = 0;
        archipelago.standingIsland = 0;
        player.position.setFrom(islandStandPoint(0));
      },
      random: random,
    );
    await add(director);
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

    if (event.logicalKey == LogicalKeyboardKey.keyR) {
      player.onPlayerDeath();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }
}
