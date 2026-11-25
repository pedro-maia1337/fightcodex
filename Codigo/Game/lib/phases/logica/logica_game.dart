// O PhaseGame da fase de Lógica: o templo, as pontes, a Sentinela, o HUD
// com os painéis Terminal e Memória, a câmera e as teclas. A luta em si
// fica no `SentinelDirector`.

import 'dart:math' as math;
import 'dart:ui';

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
import '../../shared/fx/image_vignette.dart';
import '../../shared/fx/parallax_backdrop.dart';
import '../../shared/fx/scene_parallax_layer.dart';
import '../../shared/fx/sprite_burst.dart';
import '../../shared/hud/boss_hud.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/mobs/phase_mob.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/player/player.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/held_keys.dart';
import 'audio/logica_audio.dart';
import 'boss/sentinel_acts.dart';
import 'boss/sentinel_boss.dart';
import 'boss/sentinel_config.dart';
import 'boss/sentinel_director.dart';
import 'fx/logica_clips.dart';
import 'fx/temple_atmosphere.dart';
import '../../shared/hud/code_panels.dart';
import 'logica_assets.dart';
import 'logica_debug_keys.dart';
import 'logica_fx_config.dart';
import 'logica_phase.dart';
import 'world/bridge_arena.dart';
import 'world/temple_arches_layer.dart';
import 'world/temple_platform.dart';

const BossHudPalette logicHudPalette = BossHudPalette(
  text: logicHudText,
  life: logicHudLife,
  dim: logicHudDim,
  bossFill: logicCyan,
  danger: logicDanger,
);

class LogicaGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  LogicaGame({super.onExit, this.random});

  /// Sorteio dos programas da Sentinela; fixo nos testes.
  final math.Random? random;

  @override
  PhaseDefinition get definition => logicaPhase;

  @override
  Vector2 get spawnPoint => LogicBridgeArena.spawnFor(1);

  /// A fase termina quando a Sentinela é derrotada.
  @override
  bool get isCompleted => director.isDefeated;

  late final Player player;
  late final LogicBridgeArena arena;
  late final SentinelBoss boss;
  late final SentinelDirector director;
  late final PhaseMobSpawner mobSpawner;
  late final CameraDirector cameraDirector;
  late final CinematicOverlay cinematicOverlay;
  late final ArenaDim arenaDim;
  late final BossHud hud;
  late final CodePanels panels;
  late final LogicaClips clips;
  late final FloorRunes floorRunes;
  late final _FadingLayer _skyAct3;
  final CodeBoard board = CodeBoard();
  final LogicaAudio audio = LogicaAudio();
  final CinematicTime cinematicTime = CinematicTime();

  DebugHelpOverlay? _debugLegend;
  final List<ArenaWall> _fightWalls = [];

  /// Refúgio onde o jogador renasce ao cair (o último ponto firme pisado).
  int _checkpoint = 1;
  int get checkpoint => _checkpoint;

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

  /// Onde a câmera repousa com o jogador no chão; referência do parallax.
  Vector2 get _cameraRest => Vector2(
    LogicBridgeArena.width / 2,
    logicFloorTop - logicVerticalLookahead,
  );

  Vector2 get _visibleSize => Vector2(
    logicSceneWidth / logicCameraZoomFactor,
    logicArenaHeight / logicCameraZoomFactor,
  );

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    await audio.load();
    clips = await LogicaClips.load();
    final spawn = LogicBridgeArena.spawnFor(1);
    camera.viewfinder
      ..visibleGameSize = _visibleSize
      ..position = Vector2(spawn.x, _cameraRest.y)
      ..anchor = Anchor.center;

    await _addBackdrop();

    player = Player(
      position: spawn.clone(),
      getPressedKeys: () => _pressedKeys,
      deathZoneY: logicArenaHeight + 100,
      respawnPosition: spawn.clone(),
      respawnPointProvider: () => arena.standPoint(_checkpoint),
      displayScale: logicPlayerDisplayScale,
      sword: logicSwordTuning,
      onDeath: () {
        registrarMorte();
        director.onPlayerFell();
      },
      platformIndexOf: _onLanded,
      onLanded: (foot, impactSpeed) {
        audio.land(impactSpeed);
        _spawnLandingDust(foot);
      },
      onDamaged: (_, _) => audio.playerHurt(),
      onJumped: (air) => audio.jump(air: air),
      onDashStarted: audio.dash,
      onSwing: audio.swing,
      onSwordContact: (target) {
        if (mobSpawner.handleSwordContact(target)) return;
        director.onSwordContact(target);
      },
    );
    // A lâmina também acerta alvos menores contidos no golpe (cristais,
    // runas).
    arena = LogicBridgeArena(player: player, onActivated: (_) {});
    await world.add(arena);
    await world.add(player);
    player.swordHitbox.hitbox.isSolid = true;
    floorRunes = FloorRunes(
      arenaWidth: LogicBridgeArena.centerWidth,
      floorTop: logicFloorTop,
      startX: LogicBridgeArena.centerX - LogicBridgeArena.centerWidth / 2,
    );
    await world.add(floorRunes);

    boss = SentinelBoss(position: Vector2(LogicBridgeArena.centerX, logicFloorTop));
    await world.add(boss);
    await world.add(
      CodeMotes(camera: camera, floorTop: logicFloorTop, count: 18, front: true),
    );
    await _addWalls();

    arenaDim = ArenaDim(
      bounds: Rect.fromLTWH(
        -LogicBridgeArena.width,
        -logicArenaHeight,
        LogicBridgeArena.width * 3,
        logicArenaHeight * 3,
      ),
      priority: logicPriorityDim,
    );
    await world.add(arenaDim);

    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: LogicBridgeArena.width,
      worldHeight: logicArenaHeight,
      followVertical: true,
      verticalLookahead: logicVerticalLookahead,
    );
    await add(cameraDirector);

    cinematicOverlay = CinematicOverlay(
      camera: camera,
      priority: logicPriorityCinematicOverlay,
      accent: logicCyan,
      accentHot: logicAmberHot,
    );
    hud = BossHud(
      playerHp: () => player.hp,
      actLabel: () => director.actLabel,
      showBoss: () => director.started,
      bossName: sentinelName,
      bossHp: () => director.hpFraction,
      bossThresholds: () => director.thresholds,
      bossExposed: () => director.exposedFraction,
      exposedLabel: 'CONTRA-ATAQUE',
      hidden: () => director.hudHidden,
      palette: logicHudPalette,
      priority: logicPriorityHud,
    );
    panels = CodePanels(
      board: board,
      hidden: () => director.hudHidden || !director.started,
      priority: logicPriorityPanels,
    );
    await camera.viewport.addAll([
      await ImageVignette.load(
        camera: camera,
        assetPath: logicaVignetteAssetPath,
        opacity: logicVignetteOpacity,
        priority: logicPriorityVignette,
      ),
      ScreenGrade(camera: camera, lowHealth: () => player.hp <= 2),
      cinematicOverlay,
      hud,
      panels,
    ]);

    director = SentinelDirector(
      world: world,
      boss: boss,
      player: player,
      arena: arena,
      board: board,
      hud: hud,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      dim: arenaDim,
      time: cinematicTime,
      audio: audio,
      clips: clips,
      onVictory: () {
        _removeFightWalls();
        onPhaseCompleted();
      },
      onRestart: _onRestart,
      onAwaitRetry: oferecerRecomeco,
      onActChanged: (index) => _skyAct3.target = index == sentinelActs.length - 1 ? 1 : 0,
      random: random,
    );
    await add(director);
    mobSpawner = PhaseMobSpawner(
      world: world,
      player: player,
      spec: kBugSintaxeSpec,
      maxAlive: 2,
      initialDelay: 2.5,
      staggerDelay: 2.6,
      respawnDelay: 10.0,
      isFightActive: () =>
          director.started && !director.isDefeated && !player.controlsLocked,
      isVictory: () => director.isDefeated,
      isSolidUnder: _mobHasFloor,
      spawnProvider: _mobSpawnPoint,
    );
    await add(mobSpawner);
    // A arena já começa fechada e a vinheta da Sentinela abre a fase.
    _addFightWalls();
    director.begin();
  }

  Future<void> _addBackdrop() async {
    await world.add(SkyFill(camera: camera, color: logicSkyFill));
    await _addParallaxLayer(logicaSkyAssetPath, 0.05, logicPrioritySkyFar);
    final act3 = await Flame.images.load(logicaSkyAct3AssetPath);
    _skyAct3 = _layerFor(act3, 0.05, logicPrioritySkyAct3, fading: true) as _FadingLayer;
    await world.add(_skyAct3);
    await _addParallaxLayer(logicaCityAssetPath, 0.12, logicPriorityCity);
    await world.add(
      LightShafts(
        camera: camera,
        arenaWidth: LogicBridgeArena.width,
        floorTop: logicFloorTop,
      ),
    );
    final arches = await _addParallaxLayer(
      logicaArchesAssetPath,
      0.20,
      logicPriorityArches,
      archesOnFloor: true,
    );
    await world.add(LanternGlows(layer: arches, camera: camera));
    await world.add(CodeMotes(camera: camera, floorTop: logicFloorTop));
  }

  Future<SceneParallaxLayer> _addParallaxLayer(
    String assetPath,
    double factor,
    int priority, {
    bool archesOnFloor = false,
  }) async {
    final image = await Flame.images.load(assetPath);
    final layer = _layerFor(image, factor, priority, archesOnFloor: archesOnFloor);
    await world.add(layer);
    return layer;
  }

  /// Uma camada de fundo que cobre a tela na tomada mais aberta, com
  /// escala uniforme (preserva as proporções da arte).
  SceneParallaxLayer _layerFor(
    Image image,
    double factor,
    int priority, {
    bool archesOnFloor = false,
    bool fading = false,
  }) {
    final visible = _visibleSize / logicWidestZoom;
    final maxDeltaX = (LogicBridgeArena.width - visible.x) / 2;
    final maxDeltaY = (logicArenaHeight - visible.y) / 2;
    final scale =
        math.max(
          (visible.x + 2 * factor * maxDeltaX) / image.width,
          (visible.y + 2 * factor * maxDeltaY) / image.height,
        ) *
        logicParallaxMarginSafety;
    final width = image.width * scale;
    final height = image.height * scale;
    final size = Vector2(width, height);
    if (archesOnFloor) {
      // Os pilares pertencem ao piso: saltar não pode levantar suas bases.
      return TempleArchesLayer(
        camera: camera,
        sprite: Sprite(image),
        parallaxFactor: factor,
        verticalParallaxFactor: 1,
        size: size,
        position: Vector2(
          _cameraRest.x - width / 2,
          logicFloorTop + 3 - height * 715 / 941,
        ),
        referencePosition: _cameraRest.clone(),
        priority: priority,
      );
    }
    final position = Vector2(_cameraRest.x - width / 2, _cameraRest.y - height / 2);
    if (fading) {
      return _FadingLayer(
        camera: camera,
        sprite: Sprite(image),
        parallaxFactor: factor,
        size: size,
        position: position,
        referencePosition: _cameraRest.clone(),
        priority: priority,
      );
    }
    return SceneParallaxLayer(
      camera: camera,
      sprite: Sprite(image),
      parallaxFactor: factor,
      size: size,
      position: position,
      referencePosition: _cameraRest.clone(),
      priority: priority,
    );
  }

  Future<void> _addWalls() async {
    const thickness = 80.0;
    await world.add(
      ArenaWall(left: -thickness, top: -400, height: logicArenaHeight + 800, thickness: thickness),
    );
    await world.add(
      ArenaWall(
        left: LogicBridgeArena.width,
        top: -400,
        height: logicArenaHeight + 800,
        thickness: thickness,
      ),
    );
  }

  /// A luta fecha a arena entre os refúgios 1 e 2.
  void _addFightWalls() {
    if (_fightWalls.isNotEmpty) return;
    const thickness = 80.0;
    _fightWalls.addAll([
      ArenaWall(
        left: LogicBridgeArena.fightLeft - thickness,
        top: -400,
        height: logicArenaHeight + 800,
        thickness: thickness,
      ),
      ArenaWall(
        left: LogicBridgeArena.fightRight,
        top: -400,
        height: logicArenaHeight + 800,
        thickness: thickness,
      ),
    ]);
    world.addAll(_fightWalls);
  }

  void _removeFightWalls() {
    for (final wall in _fightWalls) {
      wall.removeFromParent();
    }
    _fightWalls.clear();
  }

  /// Guarda o último ponto firme pisado (refúgio ou chão central): é onde
  /// o jogador renasce ao cair.
  int? _onLanded(PlayerPlatform platform) {
    final refuge = arena.refugeOf(platform);
    if (refuge == null) return null;
    _checkpoint = refuge;
    return refuge;
  }

  /// Onde os Bugs de Sintaxe podem surgir: refúgios e pontes laterais.
  /// O chão central é da Sentinela e fica de fora.
  List<TemplePlatform> get _mobPlatforms => arena.platforms;

  static const double _mobPlatformMargin = 26;

  /// O mob continua de pé enquanto a ponte embaixo dele existir.
  bool _mobHasFloor(Vector2 pos) => _mobPlatforms.any(
    (p) =>
        p.isSolid &&
        pos.x >= p.position.x - 2 &&
        pos.x <= p.position.x + p.size.x + 2 &&
        (p.platformTopY - pos.y).abs() < 4,
  );

  /// Escolhe uma plataforma firme, sem mob, sem aviso de explosão e longe
  /// do jogador (para o mob não nascer em cima dele).
  MobSpawnPoint? _mobSpawnPoint(int attempt) {
    bool occupied(TemplePlatform p) {
      final pending = mobSpawner.pendingSpawn?.position;
      final taken = [
        for (final mob in mobSpawner.aliveMobs) mob.position,
        ?pending,
      ];
      return taken.any(
        (pos) =>
            pos.x >= p.position.x - 2 &&
            pos.x <= p.position.x + p.size.x + 2 &&
            (p.platformTopY - pos.y).abs() < 4,
      );
    }

    final free = _mobPlatforms
        .where((p) => p.isSolid && !p.combatWarning && !occupied(p))
        .toList();
    if (free.isEmpty) return null;
    double distance(TemplePlatform p) =>
        (p.centerX - player.position.x).abs() +
        (p.platformTopY - player.position.y).abs() * 0.5;
    final far = free.where((p) => distance(p) > 240).toList();
    final TemplePlatform chosen;
    if (far.isNotEmpty) {
      chosen = far[attempt % far.length];
    } else {
      free.sort((a, b) => distance(b).compareTo(distance(a)));
      chosen = free.first;
    }
    return MobSpawnPoint(
      position: Vector2(chosen.centerX, chosen.platformTopY),
      minX: chosen.position.x + _mobPlatformMargin,
      maxX: chosen.position.x + chosen.size.x - _mobPlatformMargin,
    );
  }

  void _onRestart() {
    mobSpawner.reset();
    _checkpoint = 1;
    player.position.setFrom(arena.standPoint(_checkpoint));
  }

  Future<void> _spawnLandingDust(Vector2 foot) async {
    await world.add(await SpriteBurst.dustPoof(foot));
  }

  @override
  void update(double dt) {
    super.update(cinematicTime.scale(math.min(dt, 0.05)));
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
    // Qualquer tecla pula o cartão do ato depois de um instante.
    if (event is KeyDownEvent && director.skipCard()) {
      _pressedKeys = {};
      return KeyEventResult.handled;
    }
    _pressedKeys = keysPressed;

    if (event is! KeyDownEvent || settings.isBound(event.logicalKey)) {
      return KeyEventResult.handled;
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.keyN:
        director.skipAct();
      case LogicalKeyboardKey.keyP:
        director.debugDamage(3);
      case LogicalKeyboardKey.digit1:
        director.debugNextAttack(SentinelAttack.ifElse);
      case LogicalKeyboardKey.digit2:
        director.debugNextAttack(SentinelAttack.forLoop);
      case LogicalKeyboardKey.digit3:
        director.debugNextAttack(SentinelAttack.whileCrystal);
      case LogicalKeyboardKey.digit4:
        director.debugNextAttack(SentinelAttack.whileCounter);
      case LogicalKeyboardKey.digit5:
        director.debugNextAttack(SentinelAttack.fury);
      case LogicalKeyboardKey.keyR:
        player.onPlayerDeath();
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
      position: Vector2(16, 200),
      lines: logicaDebugLegend,
    )..priority = logicPriorityDebug;
    _debugLegend = created;
    camera.viewport.add(created);
  }
}

/// O céu do Ato III: some e aparece por cima do céu do templo.
class _FadingLayer extends SceneParallaxLayer {
  _FadingLayer({
    required super.camera,
    required super.sprite,
    required super.parallaxFactor,
    required super.size,
    required super.position,
    required super.referencePosition,
    required super.priority,
  });

  double target = 0;
  double _alpha = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _alpha += (target - _alpha) * (1 - math.exp(-1.5 * dt));
  }

  @override
  void render(Canvas canvas) {
    if (_alpha < 0.01) return;
    canvas.saveLayer(
      null,
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, _alpha)
        ..filterQuality = FilterQuality.none,
    );
    super.render(canvas);
    canvas.restore();
  }
}
