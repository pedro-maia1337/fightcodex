import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/parallax_backdrop.dart';
import '../../../shared/fx/scene_parallax_layer.dart';
import '../../../shared/fx/sprite_burst.dart';
import '../../../shared/hud/boss_hud.dart';
import '../../../shared/player/player.dart';
import '../combat/logic_duel_director.dart';
import '../combat/logic_sword_combat.dart';
import '../fx/temple_atmosphere.dart';
import '../logica_fx_config.dart';
import 'flat_ground.dart';
import 'logic_guardian.dart';

const BossHudPalette logicHudPalette = BossHudPalette(
  text: logicHudText,
  life: logicHudLife,
  dim: logicHudDim,
  bossFill: logicCyan,
  danger: logicDanger,
);

/// Fase de lógica com o mesmo Player, ataque e câmera da Árvore Binária.
class LogicDuelGame extends FlameGame with KeyboardEvents, HasCollisionDetection {
  LogicDuelGame({this.onFinished, this.onExit, this.playIntro = true}) {
    pauseWhenBackgrounded = false;
  }
  final void Function(bool won)? onFinished;
  final void Function()? onExit;

  /// Abre com a apresentação da Sentinela. Os testes desligam.
  final bool playIntro;

  static const arenaWidth = logicArenaWidth;
  static const arenaHeight = logicArenaHeight;
  static const sceneWidth = logicSceneWidth;
  static const floorTop = logicFloorTop;
  static const spawnX = logicSpawnX;
  static const stageName = 'Lógica de Programação';

  late final Player player;
  late final LogicGuardian boss;
  late final FlatGround ground;
  late final CameraDirector cameraDirector;
  late final CinematicOverlay cinematicOverlay;
  late final ArenaDim arenaDim;
  late final LogicDuelDirector director;
  late final LogicSwordCombat swordCombat;
  late final FloorRunes floorRunes;
  late final BossHud hud;
  final CinematicTime cinematicTime = CinematicTime();
  final Set<LogicalKeyboardKey> _keyboard = {};
  bool _finished = false;

  /// Onde a câmera repousa com o jogador no chão; referência do parallax.
  static final Vector2 _cameraRest = Vector2(
    arenaWidth / 2,
    floorTop - logicVerticalLookahead,
  );

  Vector2 get _visibleSize => Vector2(
    sceneWidth / logicCameraZoomFactor,
    arenaHeight / logicCameraZoomFactor,
  );

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    camera.viewfinder
      ..visibleGameSize = _visibleSize
      ..position = _cameraRest.clone()
      ..anchor = Anchor.center;

    await _addBackdrop();
    ground = FlatGround(
      groundWidth: arenaWidth,
      top: floorTop,
      texture: 'phases/logica/temple/temple-ground.png',
    );
    await world.add(ground);
    floorRunes = FloorRunes(arenaWidth: arenaWidth, floorTop: floorTop);
    await world.add(floorRunes);

    player = Player(
      position: Vector2(spawnX, floorTop),
      getPressedKeys: () => _keyboard,
      deathZoneY: arenaHeight + 100,
      respawnPosition: Vector2(spawnX, floorTop),
      displayScale: logicPlayerDisplayScale,
      sword: logicSwordTuning,
      onDeath: () => player.takeCombatDamage(1, reason: 'queda'),
      onDamaged: (_, _) => director.playerHurt(),
      onLanded: (foot, _) => _spawnLandingDust(foot),
      onSwordContact: (target) => swordCombat.onContact(target),
    );
    await world.add(player);

    boss = LogicGuardian(
      position: Vector2(logicBossSpawnX, floorTop),
      arenaWidth: arenaWidth,
      player: player,
      onDefeated: () => director.onBossDefeated(),
      onEvent: (event, at) => director.onGuardianEvent(event, at),
      onWaveTravel: (x) => floorRunes.energize(x, strength: 0.8),
    );
    await world.add(boss);

    await world.add(CodeMotes(camera: camera, floorTop: floorTop, count: 18, front: true));

    arenaDim = ArenaDim(
      bounds: Rect.fromLTWH(-arenaWidth, -arenaHeight, arenaWidth * 3, arenaHeight * 3),
      priority: logicPriorityDim,
    );
    await world.add(arenaDim);

    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: arenaWidth,
      worldHeight: arenaHeight,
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
      bossName: logicBossName,
      bossHp: () => boss.hp / LogicGuardian.maxHp,
      bossThresholds: () => const [0.5],
      bossExposed: () => 0,
      hidden: () => director.inCinematic,
      palette: logicHudPalette,
      priority: logicPriorityHud,
    );
    await camera.viewport.addAll([
      await _foregroundFrame(),
      ScreenGrade(camera: camera, lowHealth: () => player.hp <= 2),
      cinematicOverlay,
      hud,
    ]);

    director = LogicDuelDirector(
      world: world,
      player: player,
      boss: boss,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      dim: arenaDim,
      time: cinematicTime,
      hud: hud,
      runes: floorRunes,
      floorTop: floorTop,
      onDefeat: () => _finish(false),
      onVictory: () => _finish(true),
    );
    await add(director);
    swordCombat = LogicSwordCombat(
      world: world,
      player: player,
      boss: boss,
      cameraDirector: cameraDirector,
      overlay: cinematicOverlay,
      time: cinematicTime,
      canHit: () => director.canHit,
    );

    if (playIntro) director.startIntro();
  }

  Future<void> _addBackdrop() async {
    await world.add(SkyFill(camera: camera, color: logicSkyFill));
    await _addParallaxLayer('phases/logica/temple/temple-sky.png', 0.05, logicPrioritySkyFar);
    await _addParallaxLayer('phases/logica/temple/temple-city.png', 0.12, logicPriorityCity);
    await world.add(LightShafts(camera: camera, arenaWidth: arenaWidth, floorTop: floorTop));
    final arches = await _addParallaxLayer(
      'phases/logica/temple/temple-arches.png', 0.20, logicPriorityArches,
      alignArchesToFloor: true,
    );
    await world.add(LanternGlows(layer: arches, camera: camera));
    await world.add(CodeMotes(camera: camera, floorTop: floorTop));
  }

  Future<SceneParallaxLayer> _addParallaxLayer(String assetPath, double factor, int priority,
      {bool alignArchesToFloor = false}) async {
    final image = await Flame.images.load(assetPath);
    // A tomada mais aberta (o while) define quanto a camada precisa cobrir.
    final visible = _visibleSize / logicWhileFrameZoom;
    final maxDeltaX = (arenaWidth - visible.x) / 2;
    final maxDeltaY = (arenaHeight - visible.y) / 2;
    final width = math.max(image.width.toDouble(),
        (visible.x + 2 * factor * maxDeltaX) * logicParallaxMarginSafety);
    final height = math.max(image.height.toDouble(),
        (visible.y + 2 * factor * maxDeltaY) * logicParallaxMarginSafety);
    final layer = SceneParallaxLayer(
      camera: camera, sprite: Sprite(image), parallaxFactor: factor,
      size: Vector2(width, height),
      position: Vector2(_cameraRest.x - width / 2,
          alignArchesToFloor ? floorTop - height * 715 / 941 : 0),
      referencePosition: _cameraRest.clone(), priority: priority,
    );
    await world.add(layer);
    return layer;
  }

  Future<ForegroundFrame> _foregroundFrame() async => ForegroundFrame(
    camera: camera,
    sprite: Sprite(await Flame.images.load('phases/logica/temple/temple-foreground.png')),
    reference: _cameraRest.clone(),
  );

  Future<void> _spawnLandingDust(Vector2 foot) async {
    await world.add(await SpriteBurst.dustPoof(foot));
  }

  @override
  void update(double dt) {
    if (_finished || paused) return;
    super.update(cinematicTime.scale(math.min(dt, 0.05)));
    if (isLoaded) player.position.x = player.position.x.clamp(45, arenaWidth - 45);
  }

  void _finish(bool won) {
    if (_finished) return;
    _finished = true;
    _keyboard.clear();
    pauseEngine();
    onFinished?.call(won);
  }

  void clearKeys() => _keyboard.clear();

  void _exit() {
    clearKeys();
    onExit?.call();
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
      _exit();
      return KeyEventResult.handled;
    }
    if (_finished) return KeyEventResult.handled;
    if (event is KeyDownEvent && director.skipIntro()) {
      _keyboard.clear();
      return KeyEventResult.handled;
    }
    _keyboard..clear()..addAll(keysPressed);
    return KeyEventResult.handled;
  }
}
