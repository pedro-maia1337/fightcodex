import 'dart:math' as math;
import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../../../shared/audio/game_audio.dart';
import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/parallax_backdrop.dart';
import '../../../shared/fx/scene_parallax_layer.dart';
import '../../../shared/fx/sprite_burst.dart';
import '../../../shared/hud/boss_hud.dart';
import '../../../shared/phases/phase_game.dart';
import '../../../shared/phases/phase_definition.dart';
import '../../../shared/settings/held_keys.dart';
import '../../../shared/settings/game_settings.dart';
import '../../../shared/input/touch_input.dart';
import '../logica_phase.dart';
import '../traversal/temple_arches_layer.dart';
import '../../../shared/player/player.dart';
import '../combat/logic_duel_director.dart';
import '../combat/logic_sword_combat.dart';
import '../combat/for_orb_combat.dart';
import '../fx/temple_atmosphere.dart';
import '../logica_fx_config.dart';
import '../traversal/bridge_arena.dart';
import '../fx/logic_fx.dart';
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
class LogicDuelGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  LogicDuelGame({
    this.onFinished,
    super.onExit,
    this.playIntro = true,
    this.withBridgeArena = false,
    this.checkpoint = 0,
    this.onCheckpoint,
    this.onRetry,
  }) {
    pauseWhenBackgrounded = false;
  }
  final void Function(bool won)? onFinished;
  final void Function(int checkpoint, int deaths)? onRetry;

  @override
  PhaseDefinition get definition => logicaPhase;

  @override
  Vector2 get spawnPoint => withBridgeArena
      ? LogicBridgeArena.spawnFor(bridges?.checkpoint ?? checkpoint)
      : _spawn;

  @override
  bool get isCompleted => _finished && boss.isDefeated;
  final bool withBridgeArena;
  final int checkpoint;
  final void Function(int)? onCheckpoint;
  LogicBridgeArena? bridges;
  ForOrbCombat? forCombat;
  bool _arenaEntered = false;
  bool get arenaEntered => !withBridgeArena || _arenaEntered;
  double get worldWidth =>
      withBridgeArena ? LogicBridgeArena.width : arenaWidth;
  Vector2 get _spawn => withBridgeArena
      ? LogicBridgeArena.spawnFor(checkpoint)
      : Vector2(spawnX, floorTop);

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
  GameAudio? _audio;
  GameAudio? _sfx;
  bool _swingAlt = false;

  static const String _kRockMusic = 'logica_rock_theme.mp3';
  static const Map<String, int> _kCombatSfx = {
    'sfx/jump.mp3': 2,
    'sfx/double_jump.mp3': 2,
    'sfx/land.mp3': 2,
    'sfx/dash.mp3': 2,
    'sfx/sword_swing_1.mp3': 2,
    'sfx/sword_swing_2.mp3': 2,
    'sfx/sword_hit.mp3': 2,
    'sfx/player_hurt.mp3': 2,
    'sfx/fireball.mp3': 3,
    'sfx/strike_charge.mp3': 2,
    'sfx/strike_impact.mp3': 2,
    'sfx/eruption_burst.mp3': 2,
    'sfx/node_hit_0.mp3': 2,
  };
  static const String _kVictoryStinger = 'music/stinger_victory.mp3';
  static const String _kDefeatStinger = 'music/stinger_defeat.mp3';

  /// Onde a câmera repousa com o jogador no chão; referência do parallax.
  Vector2 get _cameraRest =>
      Vector2(worldWidth / 2, floorTop - logicVerticalLookahead);

  Vector2 get _visibleSize => Vector2(
    sceneWidth / logicCameraZoomFactor,
    arenaHeight / logicCameraZoomFactor,
  );

  @override
  Future<void> onLoad() async {
    _audio = GameAudio(prefix: 'assets/phases/logica/audio/music/');
    unawaited(
      _audio!
          .load(sfx: const {}, streams: const [_kRockMusic])
          .then((_) => _audio?.crossfadeMusic(_kRockMusic, volume: 0.52, fadeIn: 1.0)),
    );
    _sfx = GameAudio(prefix: 'assets/phases/binary_tree/audio/');
    unawaited(
      _sfx!.load(
        sfx: _kCombatSfx,
        streams: const [_kVictoryStinger, _kDefeatStinger],
      ),
    );
    images.prefix = 'assets/';
    camera.viewfinder
      ..visibleGameSize = _visibleSize
      ..position = Vector2(_spawn.x, _cameraRest.y)
      ..anchor = Anchor.center;

    await _addBackdrop();
    ground = FlatGround(
      groundWidth: withBridgeArena ? LogicBridgeArena.centerWidth : arenaWidth,
      top: floorTop,
      texture: 'phases/logica/temple/temple-ground.png',
      textureTileWidth: withBridgeArena ? 1086 : null,
    );
    ground.position.x = worldWidth / 2;
    await world.add(ground);
    floorRunes = FloorRunes(
      arenaWidth: ground.groundWidth,
      floorTop: floorTop,
      startX: ground.position.x - ground.groundWidth / 2,
    );
    await world.add(floorRunes);

    player = Player(
      position: _spawn,
      getPressedKeys: () => _keyboard,
      deathZoneY: arenaHeight + 100,
      respawnPosition: _spawn,
      respawnPointProvider: withBridgeArena
          ? () => LogicBridgeArena.spawnFor(bridges?.checkpoint ?? checkpoint)
          : null,
      displayScale: logicPlayerDisplayScale,
      sword: logicSwordTuning,
      onDeath: () {
        registrarMorte();
        player.takeCombatDamage(1, reason: 'queda');
      },
      onDamaged: (reason, _) {
        _sfx?.play('sfx/player_hurt.mp3', volume: 0.80);
        if (player.isDefeated && reason != 'queda') registrarMorte();
        if (player.isDefeated) forCombat?.stop();
        director.playerHurt();
      },
      onJumped: (airJump) => _sfx?.play(
        airJump ? 'sfx/double_jump.mp3' : 'sfx/jump.mp3',
        volume: 0.62,
      ),
      onDashStarted: () => _sfx?.play('sfx/dash.mp3', volume: 0.65),
      onSwing: (_) {
        _swingAlt = !_swingAlt;
        _sfx?.play(
          _swingAlt ? 'sfx/sword_swing_1.mp3' : 'sfx/sword_swing_2.mp3',
          volume: 0.65,
        );
      },
      onLanded: (foot, _) {
        _sfx?.play('sfx/land.mp3', volume: 0.42, minGap: const Duration(milliseconds: 120));
        _spawnLandingDust(foot);
      },
      onSwordContact: _onSwordContact,
    );
    await world.add(player);
    if (withBridgeArena) {
      // Nesta arena a lâmina também acerta alvos menores contidos no golpe.
      player.swordHitbox.hitbox.isSolid = true;
    }

    if (withBridgeArena) {
      bridges = LogicBridgeArena(
        player: player,
        checkpoint: checkpoint,
        onActivated: _onCrystalActivated,
      );
      await world.add(bridges!);
    }

    boss = LogicGuardian(
      position: Vector2(
        withBridgeArena ? LogicBridgeArena.centerX : logicBossSpawnX,
        floorTop,
      ),
      arenaWidth: worldWidth,
      stationary: withBridgeArena,
      surfaceYAt: withBridgeArena ? bridges!.surfaceYAt : null,
      player: player,
      onDefeated: () => director.onBossDefeated(),
      onEvent: _onGuardianEvent,
      onWaveTravel: (x) => floorRunes.energize(x, strength: 0.8),
    );
    await world.add(boss);

    await world.add(
      CodeMotes(camera: camera, floorTop: floorTop, count: 18, front: true),
    );

    arenaDim = ArenaDim(
      bounds: Rect.fromLTWH(
        -worldWidth,
        -arenaHeight,
        worldWidth * 3,
        arenaHeight * 3,
      ),
      priority: logicPriorityDim,
    );
    await world.add(arenaDim);

    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: worldWidth,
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
      actLabel: () => arenaEntered ? director.actLabel : 'PONTES DO FLUXO',
      showBoss: () => arenaEntered,
      bossName: logicBossName,
      bossHp: () => boss.hp / LogicGuardian.maxHp,
      bossThresholds: () => const [0.5],
      bossExposed: () => withBridgeArena && boss.exposed ? 1 : 0,
      exposedLabel: 'CONTRA-ATAQUE',
      hidden: () => director.inCinematic,
      palette: logicHudPalette,
      priority: logicPriorityHud,
    );
    await camera.viewport.addAll([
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
      canHit: () => arenaEntered && director.canHit,
    );

    if (withBridgeArena) {
      forCombat = ForOrbCombat(
        boss: boss,
        bridges: bridges!,
        center: ground,
        announce: hud.announce,
      );
      boss.orbSequenceActive = true;
      boss.codeCombatUpdate = forCombat!.update;
    }

    if (!withBridgeArena) {
      _arenaEntered = true;
      if (playIntro) director.startIntro();
    } else {
      boss.engaged = false;
      hud.announce('golpeie os cristais para trocar as pontes');
    }
  }

  Future<void> _addBackdrop() async {
    await world.add(SkyFill(camera: camera, color: logicSkyFill));
    await _addParallaxLayer(
      'phases/logica/temple/temple-sky.png',
      0.05,
      logicPrioritySkyFar,
    );
    await _addParallaxLayer(
      'phases/logica/temple/temple-city.png',
      0.12,
      logicPriorityCity,
    );
    await world.add(
      LightShafts(camera: camera, arenaWidth: worldWidth, floorTop: floorTop),
    );
    final arches = await _addParallaxLayer(
      'phases/logica/temple/temple-arches.png',
      0.20,
      logicPriorityArches,
      alignArchesToFloor: true,
    );
    await world.add(LanternGlows(layer: arches, camera: camera));
    await world.add(CodeMotes(camera: camera, floorTop: floorTop));
  }

  Future<SceneParallaxLayer> _addParallaxLayer(
    String assetPath,
    double factor,
    int priority, {
    bool alignArchesToFloor = false,
  }) async {
    final image = await Flame.images.load(assetPath);
    // A tomada mais aberta (o while) define quanto a camada precisa cobrir.
    final visible = _visibleSize / logicWhileFrameZoom;
    final maxDeltaX = (worldWidth - visible.x) / 2;
    final maxDeltaY = (arenaHeight - visible.y) / 2;
    // Uma escala uniforme preserva as proporções e mostra mais da paisagem.
    final scale =
        math.max(
          (visible.x + 2 * factor * maxDeltaX) / image.width,
          (visible.y + 2 * factor * maxDeltaY) / image.height,
        ) *
        logicParallaxMarginSafety;
    final width = image.width * scale;
    final height = image.height * scale;
    final layer = alignArchesToFloor
        ? TempleArchesLayer(
            camera: camera,
            sprite: Sprite(image),
            parallaxFactor: factor,
            verticalParallaxFactor: 1,
            size: Vector2(width, height),
            position: Vector2(
              _cameraRest.x - width / 2,
              floorTop + 3 - height * 715 / 941,
            ),
            referencePosition: _cameraRest.clone(),
            priority: priority,
          )
        : SceneParallaxLayer(
            camera: camera,
            sprite: Sprite(image),
            parallaxFactor: factor,
            // Os pilares pertencem ao piso: saltar não pode levantar suas bases.
            verticalParallaxFactor: alignArchesToFloor ? 1 : factor,
            size: Vector2(width, height),
            position: Vector2(
              _cameraRest.x - width / 2,
              alignArchesToFloor
                  ? floorTop + 3 - height * 715 / 941
                  : _cameraRest.y - height / 2,
            ),
            referencePosition: _cameraRest.clone(),
            priority: priority,
          );
    await world.add(layer);
    return layer;
  }

  Future<void> _spawnLandingDust(Vector2 foot) async {
    await world.add(await SpriteBurst.dustPoof(foot));
  }

  void _onCrystalActivated(BridgeCrystal crystal) {
    onCheckpoint?.call(crystal.index);
    hud.announce('caminho alterado · checkpoint');
    world
      ..add(
        GlowPulse(
          position: crystal.position - Vector2(0, 40),
          color: logicCyan,
          radius: 95,
          duration: 0.4,
        ),
      )
      ..add(
        SparkBurst(
          position: crystal.position - Vector2(0, 40),
          color: logicCyan,
          count: 12,
          speed: 180,
        ),
      );
  }

  double _shieldHintRemaining = 0;

  void _onSwordContact(PositionComponent target) {
    if (!director.canHit || player.controlsLocked) return;
    if (target is BridgeCrystal) {
      _sfx?.play('sfx/node_hit_0.mp3', volume: 0.72);
      bridges?.activate(target);
      return;
    }
    if (target == boss && withBridgeArena && !boss.exposed) {
      _sfx?.play('sfx/node_hit_0.mp3', volume: 0.55);
      if (_shieldHintRemaining <= 0) {
        _shieldHintRemaining = 1.5;
        hud.announce(
          forCombat?.state == ForOrbState.whileLoop
              ? 'golpeie o cristal laranja para quebrar o escudo'
              : forCombat?.state == ForOrbState.ifElse
              ? 'desvie do ataque para contra-atacar'
              : 'espere a última explosão',
        );
        world.add(
          GlowPulse(
            position: boss.corePosition,
            color: logicAmber,
            radius: 85,
            duration: 0.25,
          ),
        );
      }
      return;
    }
    if (target == boss) {
      _sfx?.play('sfx/sword_hit.mp3', volume: 0.85);
    }
    swordCombat.onContact(target);
  }

  void _onGuardianEvent(GuardianEvent event, Vector2 at) {
    switch (event) {
      case GuardianEvent.forShot:
        _sfx?.play('sfx/fireball.mp3', volume: 0.65, minGap: const Duration(milliseconds: 90));
      case GuardianEvent.ifElseWindup:
      case GuardianEvent.whileWindup:
      case GuardianEvent.forWindup:
        _sfx?.play('sfx/strike_charge.mp3', volume: 0.60, minGap: const Duration(milliseconds: 180));
      case GuardianEvent.ifElseImpact:
      case GuardianEvent.waveImpact:
      case GuardianEvent.forImpact:
        _sfx?.play('sfx/strike_impact.mp3', volume: 0.72, minGap: const Duration(milliseconds: 120));
      case GuardianEvent.enrage:
      case GuardianEvent.deathStart:
      case GuardianEvent.deathFinal:
        _sfx?.play('sfx/eruption_burst.mp3', volume: 0.82);
      case GuardianEvent.whilePulse:
      case GuardianEvent.deathCrack:
      case GuardianEvent.attackEnd:
        break;
    }
    director.onGuardianEvent(event, at);
    if (bridges == null) return;
    if (event == GuardianEvent.deathStart) {
      forCombat?.stop();
      bridges!.stabilize();
    } else if (boss.enraged &&
        (event == GuardianEvent.ifElseWindup ||
            event == GuardianEvent.whileWindup)) {
      if (bridges!.blockApproach(player.position.x)) {
        hud.announce('ponte instável · alternativa acesa');
      }
    }
  }

  @override
  void update(double dt) {
    if (_finished || paused) return;
    super.update(cinematicTime.scale(math.min(dt, 0.05)));
    _shieldHintRemaining = math.max(0, _shieldHintRemaining - dt);
    if (isLoaded) {
      player.position.x = player.position.x.clamp(45, worldWidth - 45);
      if (withBridgeArena &&
          !arenaEntered &&
          (player.position.x - boss.position.x).abs() <= 900 &&
          (identical(player.supportingPlatform, ground) ||
              bridges!.refuges.any(
                (platform) => identical(player.supportingPlatform, platform),
              )) &&
          !player.isDefeated) {
        _arenaEntered = true;
        if (playIntro) {
          director.startIntro();
        } else {
          boss.engaged = true;
        }
      }
    }
  }

  void _finish(bool won) {
    if (_finished) return;
    _finished = true;
    _keyboard.clear();
    _audio?.stopMusic(fadeOut: 0.6);
    unawaited(
      _sfx?.playChannel(
        '_stinger',
        won ? _kVictoryStinger : _kDefeatStinger,
        volume: 0.72,
        music: true,
      ),
    );
    if (onFinished != null) {
      pauseEngine();
      onFinished!(won);
    } else if (won) {
      unawaited(onPhaseCompleted());
    } else {
      onRetry?.call(bridges?.checkpoint ?? checkpoint, mortes);
    }
  }

  @override
  void pauseEngine() {
    super.pauseEngine();
    _audio?.pause();
    _sfx?.pause();
  }

  @override
  void resumeEngine() {
    super.resumeEngine();
    _audio?.resume();
    _sfx?.resume();
  }

  @override
  void onRemove() {
    _audio?.dispose();
    _sfx?.dispose();
    super.onRemove();
  }

  void clearKeys() => _keyboard.clear();

  @override
  void releaseHeldKeys() => clearKeys();

  @override
  void onTouchAction(GameAction action) {
    if (action == GameAction.interact) handleInteract();
  }

  void _exit() {
    clearKeys();
    onExit?.call();
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is KeyDownEvent &&
        GameSettings.instance.matches(GameAction.interact, event.logicalKey) &&
        handleInteract()) {
      clearKeys();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _exit();
      return KeyEventResult.handled;
    }
    if (_finished) return KeyEventResult.handled;
    if (event is KeyDownEvent && director.skipIntro()) {
      _keyboard.clear();
      return KeyEventResult.handled;
    }
    _keyboard
      ..clear()
      ..addAll(keysPressed);
    return KeyEventResult.handled;
  }
}
