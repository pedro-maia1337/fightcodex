import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import '../shared/player/player.dart';
import '../fx/camera_director.dart';
import '../fx/parallax_backdrop.dart';
import '../fx/scene_parallax_layer.dart';
import 'flat_ground.dart';
import 'logic_guardian.dart';

/// Fase de lógica com o Player e as animações de combate da Árvore Binária.
class LogicDuelGame extends FlameGame with KeyboardEvents, HasCollisionDetection {
  LogicDuelGame({this.onFinished, this.onExit}) {
    pauseWhenBackgrounded = false;
  }
  final void Function(bool won)? onFinished;
  final void Function()? onExit;
  static const arenaWidth = 2400.0;
  static const arenaHeight = 941.0;
  static const sceneWidth = 1672.0;
  static const floorTop = 660.0;
  static const spawnX = 700.0;
  static const stageName = 'Lógica de Programação';
  static const _cameraZoom = 1.2;
  static const _binaryTreeSword = SwordTuning(
    speed: 1.3,
    comboWindow: 0.4,
    airAttack: true,
    inputBuffer: 0.22,
    recoveryCancel: true,
    turnDuringWindup: true,
    groundMoveFactor: 0.25,
    airMoveFactor: 0.85,
    airAttackFallDamping: 0.25,
    airAttackGravityFactor: 0.45,
    lunge: 10,
    reachFactor: 1.15,
    heightFactor: 1.4,
  );
  late final Player player;
  late final LogicGuardian boss;
  late final FlatGround ground;
  late final CameraDirector cameraDirector;
  final Set<LogicalKeyboardKey> _keyboard = {};
  bool _finished = false;

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    camera.viewfinder.visibleGameSize = Vector2(sceneWidth / _cameraZoom, arenaHeight / _cameraZoom);
    camera.viewfinder.position = Vector2(arenaWidth / 2, arenaHeight - arenaHeight / _cameraZoom / 2);
    camera.viewfinder.anchor = Anchor.center;
    await world.add(SkyFill(camera: camera, color: const Color(0xFF8D75A2)));
    await _addParallaxLayer('phases/logica/temple/temple-sky.png', 0.05, -90);
    await _addParallaxLayer('phases/logica/temple/temple-city.png', 0.12, -80);
    await _addParallaxLayer('phases/logica/temple/temple-arches.png', 0.20, -60, alignArchesToFloor: true);
    await _addParallaxLayer('phases/logica/temple/temple-foreground.png', 1.08, 20);
    ground = FlatGround(groundWidth: arenaWidth, top: floorTop, texture: 'phases/logica/temple/temple-ground.png');
    await world.add(ground);
    player = Player(
      position: Vector2(spawnX, floorTop),
      getPressedKeys: () => _keyboard,
      deathZoneY: arenaHeight + 100,
      respawnPosition: Vector2(spawnX, floorTop),
      displayScale: 0.8,
      sword: _binaryTreeSword,
      onDeath: () => player.takeCombatDamage(1, reason: 'queda'),
      onDamaged: (_, hp) { if (hp <= 0) _finish(false); },
      onSwordContact: (target) {
        if (target != boss || boss.isDefeated || _finished) return;
        final secondSwing = player.attack.swing == SwordSwing.second;
        if (boss.receiveSwordHit(
          secondSwing ? 6 : 4,
          direction: player.facing == PlayerFacing.east ? 1 : -1,
          heavy: secondSwing,
        )) {
          cameraDirector.shake(
            amplitude: secondSwing ? 4 : 1.5,
            duration: 0.12,
          );
        }
      },
    );
    await world.add(player);
    boss = LogicGuardian(
      position: Vector2(1700, floorTop), arenaWidth: arenaWidth,
      player: player, onDefeated: () => _finish(true),
    );
    await world.add(boss);
    cameraDirector = CameraDirector(
      camera: camera, target: player,
      worldWidth: arenaWidth, worldHeight: arenaHeight,
    );
    await add(cameraDirector);
  }

  Future<void> _addParallaxLayer(String assetPath, double factor, int priority,
      {bool alignArchesToFloor = false}) async {
    final image = await Flame.images.load(assetPath);
    final visibleWidth = sceneWidth / _cameraZoom;
    final visibleHeight = arenaHeight / _cameraZoom;
    final maxDeltaX = (arenaWidth - visibleWidth) / 2;
    final maxDeltaY = (arenaHeight - visibleHeight) / 2;
    const marginSafety = 1.1;
    final width = math.max(image.width.toDouble(), (visibleWidth + 2 * factor * maxDeltaX) * marginSafety);
    final height = math.max(image.height.toDouble(), (visibleHeight + 2 * factor * maxDeltaY) * marginSafety);
    final reference = camera.viewfinder.position.clone();
    await world.add(SceneParallaxLayer(
      camera: camera, sprite: Sprite(image), parallaxFactor: factor,
      size: Vector2(width, height),
      position: Vector2(reference.x - width / 2,
          alignArchesToFloor ? floorTop - height * 715 / 941 : 0),
      referencePosition: reference, priority: priority,
    ));
  }

  @override
  void update(double dt) {
    if (_finished || paused) return;
    super.update(math.min(dt, 0.05));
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
    _keyboard..clear()..addAll(keysPressed);
    return KeyEventResult.handled;
  }
}
