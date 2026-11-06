import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';
import 'package:linked_list_first_phase/phases/logica/duel/for_fireball.dart';
import 'package:linked_list_first_phase/phases/logica/duel/while_ground_wave.dart';
import 'package:linked_list_first_phase/phases/logica/traversal/bridge_arena.dart';
import 'package:linked_list_first_phase/phases/logica/traversal/temple_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot({
    int checkpoint = 0,
    bool intro = false,
    void Function(int)? onCheckpoint,
  }) async {
    final game = LogicDuelGame(
      withBridgeArena: true,
      checkpoint: checkpoint,
      playIntro: intro,
      onCheckpoint: onCheckpoint,
    );
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    return game;
  }

  void tick(LogicDuelGame game, int frames) {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
    }
  }

  void keys(LogicDuelGame game, Set<LogicalKeyboardKey> pressed) {
    game.onKeyEvent(
      const KeyDownEvent(
        logicalKey: LogicalKeyboardKey.keyD,
        physicalKey: PhysicalKeyboardKey.keyD,
        timeStamp: Duration.zero,
      ),
      pressed,
    );
  }

  test('espada ativa o cristal e não há alternância automática', () async {
    final checkpoints = <int>[];
    final game = await boot(onCheckpoint: checkpoints.add);
    final bank = game.bridges!.banks.first;
    expect(bank.platforms.any((p) => p.isSolid), isFalse);
    tick(game, 6);
    expect(game.player.requestAttack(), isTrue);
    tick(game, 60);
    expect(bank.selected, TempleRoute.upper);
    expect(checkpoints, [0]);
    tick(game, 1200);
    expect(bank.selected, TempleRoute.upper);
    expect(game.boss.engaged, isFalse);
  });

  test('trocar de caminho avisa antes de remover o piso atual', () async {
    final game = await boot();
    final arena = game.bridges!;
    final crystal = arena.crystals.first;
    final bank = arena.banks.first;
    expect(arena.activate(crystal), isTrue);
    tick(game, 60);
    expect(arena.activate(crystal), isTrue);
    expect(bank.changing, isTrue);
    expect(
      bank.platforms
          .where((p) => p.route == TempleRoute.upper)
          .every((p) => p.isSolid && p.warning),
      isTrue,
    );
    tick(game, 60);
    expect(bank.activeRoute, TempleRoute.upper);
    tick(game, 20);
    expect(bank.activeRoute, TempleRoute.lower);
    expect(
      bank.platforms
          .where((p) => p.route == TempleRoute.lower)
          .every((p) => p.isSolid),
      isTrue,
    );
  });

  test('cristal salva refúgio permanente e queda perde uma vida', () async {
    final saved = <int>[];
    final game = await boot(checkpoint: 1, onCheckpoint: saved.add);
    tick(game, 6);
    expect(game.player.requestAttack(), isTrue);
    tick(game, 40);
    expect(game.bridges!.checkpoint, 1);
    expect(saved, [1]);
    final hp = game.player.hp;
    game.player.onPlayerDeath();
    expect(game.player.position, LogicBridgeArena.spawnFor(1));
    expect(game.player.hp, hp - 1);
    tick(game, 8);
    expect(game.bridges!.refuges, contains(game.player.supportingPlatform));
  });

  test('boss permanece no centro e acende orbes nas pontes', () async {
    final game = await boot(checkpoint: 1);
    tick(game, 8);
    game.player.hp = 100;
    game.player.position.setValues(650, 500);
    keys(game, {});
    var fired = false;
    for (var i = 0; i < 240; i++) {
      game.player.position.y = 500;
      game.update(1 / 60);
      expect(game.boss.position.x, LogicBridgeArena.centerX);
      fired |= game.forCombat!.litCount > 0;
    }
    expect(fired, isTrue);
    expect(game.boss.motionState, isNot(GuardianMotion.walking));
  });

  test(
    'fim da sequência de orbes abre o contra-ataque sem mover o boss',
    () async {
      final game = await boot(checkpoint: 1);
      tick(game, 8);
      game.player.position.setValues(1030, 658);
      expect(game.boss.receiveSwordHit(4, direction: 1), isFalse);
      for (var i = 0; i < 180 && game.forCombat!.litCount == 0; i++) {
        game.update(1 / 60);
      }
      expect(game.forCombat!.litCount, greaterThan(0));
      game.player.position.setValues(1330, 658);
      for (var i = 0; i < 600 && !game.boss.exposed; i++) {
        game.update(1 / 60);
      }
      expect(game.boss.exposed, isTrue);
      final hp = game.boss.hp;
      expect(game.boss.receiveSwordHit(4, direction: -1), isTrue);
      expect(game.boss.hp, hp - 4);
      expect(game.boss.position.x, LogicBridgeArena.centerX);
    },
  );

  test(
    'bloqueio do boss mantém uma alternativa e também avisa ao restaurar',
    () async {
      final game = await boot(checkpoint: 1);
      final bank = game.bridges!.banks[1];
      expect(game.bridges!.blockApproach(710), isTrue);
      expect(bank.activeRoute, TempleRoute.upper);
      expect(
        bank.platforms.first.isSolid,
        isTrue,
        reason: 'aviso conserva a ponte alta',
      );
      bank.update(1.21);
      expect(bank.platforms.first.isSolid, isFalse);
      expect(bank.platforms.last.isSolid, isTrue);
      bank.update(4.01);
      expect(bank.changing, isTrue);
      expect(
        bank.platforms.last.isSolid,
        isTrue,
        reason: 'retorno também avisa',
      );
      bank.update(1.21);
      expect(bank.platforms.first.isSolid, isTrue);
      expect(bank.platforms.last.isSolid, isFalse);
    },
  );

  test(
    'cristal pode cancelar bloqueio sem retirar o piso imediatamente',
    () async {
      final game = await boot(checkpoint: 1);
      final arena = game.bridges!;
      final bank = arena.banks[1];
      arena.blockApproach(710);
      bank.update(1.3);
      expect(arena.activate(arena.crystals[1]), isTrue);
      expect(bank.platforms.last.isSolid, isTrue);
      expect(bank.changing, isTrue);
      bank.update(1.21);
      expect(bank.platforms.first.isSolid, isTrue);
    },
  );

  test('segunda metade seleciona ataque reativo e avisa o bloqueio', () async {
    final game = await boot(checkpoint: 1);
    tick(game, 8);
    game.player.position.setValues(1030, 658);
    game.bridges!.activate(game.bridges!.crystals[2]);
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
    for (var i = 0; i < 240 && !game.bridges!.banks[1].blocked; i++) {
      game.update(1 / 60);
    }
    expect(game.boss.enraged, isTrue);
    final bank = game.bridges!.banks[1];
    expect(bank.blocked, isTrue);
    expect(bank.changing, isTrue);
    expect(bank.platforms.any((p) => p.isSolid && p.warning), isTrue);
    expect(game.forCombat!.selector.lastAttack, isNotNull);
    expect(game.boss.codeShieldActive, isFalse);
    expect(game.boss.position.x, LogicBridgeArena.centerX);
  });

  test(
    'apresentação espera um pouso seguro e mantém o jogador livre nos saltos',
    () async {
      final game = await boot(intro: true);
      game.player.position.setValues(540, 400);
      tick(game, 3);
      expect(game.arenaEntered, isFalse);
      expect(game.player.controlsLocked, isFalse);
      game.player.position.setValues(710, 658);
      tick(game, 10);
      expect(game.arenaEntered, isTrue);
      expect(game.player.controlsLocked, isTrue);
      tick(game, 180);
      expect(game.player.controlsLocked, isFalse);
      expect(game.boss.engaged, isTrue);
    },
  );

  test('ondas seguem a altura da ponte ativa e terminam nas lacunas', () async {
    final game = await boot();
    game.bridges!.banks[1].select(TempleRoute.lower);
    final sprite = await Sprite.load('phases/logica/temple/temple-ground.png');
    final wave = WhileGroundWave(
      position: Vector2(1120, 660),
      frames: [sprite],
      impactFrames: [sprite],
      player: game.player,
      direction: -1,
      arenaWidth: game.worldWidth,
      isBossDefeated: () => false,
      surfaceYAt: game.bridges!.surfaceYAt,
    );
    await game.world.add(wave);
    await game.ready();
    tick(game, 33);
    expect(wave.position.x, inInclusiveRange(850, 1000));
    expect(wave.position.y, 720);
    tick(game, 40);
    expect(wave.parent, isNull);
  });

  test(
    'projétil explode no piso baixo em vez de em um chão invisível',
    () async {
      final game = await boot();
      game.bridges!.banks[1].select(TempleRoute.lower);
      final sprite = await Sprite.load(
        'phases/logica/temple/temple-ground.png',
      );
      Vector2? impact;
      final shot = ForFireball(
        position: Vector2(920, 680),
        velocity: Vector2(0, 180),
        frames: [sprite],
        flameTrailFrames: [sprite],
        emberTrailFrames: [sprite],
        impactFrames: [sprite],
        player: game.player,
        isBossDefeated: () => false,
        arenaWidth: game.worldWidth,
        groundY: 660,
        direction: -1,
        surfaceYAt: game.bridges!.surfaceYAt,
        onImpact: (at) => impact = at,
      );
      await game.world.add(shot);
      await game.ready();
      tick(game, 20);
      expect(impact?.y, 710);
      expect(shot.parent, isNull);
    },
  );

  test('todos os saltos das rotas usam a movimentação original', () async {
    final game = await boot();
    final arena = game.bridges!;
    for (var index = 0; index < arena.banks.length; index++) {
      final bank = arena.banks[index];
      for (final route in [TempleRoute.upper, TempleRoute.lower]) {
        bank.stabilize();
        bank.select(route);
        bank.update(2);
        final PositionComponent left = switch (index) {
          0 => arena.refuges[0],
          1 => arena.refuges[1],
          2 => game.ground,
          _ => arena.refuges[2],
        };
        final PositionComponent right = switch (index) {
          0 => arena.refuges[1],
          1 => game.ground,
          2 => arena.refuges[2],
          _ => arena.refuges[3],
        };
        final platforms = bank.platforms
            .where((p) => p.route == route)
            .toList();
        final path = <PositionComponent>[left, ...platforms, right];
        double leftOf(PositionComponent platform) =>
            platform == game.ground ? 1000 : platform.position.x;
        double rightOf(PositionComponent platform) =>
            leftOf(platform) +
            (platform == game.ground ? 400 : platform.size.x);
        for (final forward in [true, false]) {
          final ordered = forward ? path : path.reversed.toList();
          for (var step = 0; step < ordered.length - 1; step++) {
            final from = ordered[step];
            final to = ordered[step + 1];
            final fromX = forward ? rightOf(from) - 24 : leftOf(from) + 24;
            final fromY = from.position.y;
            final targetX = forward
                ? (leftOf(to) + 35).clamp(rightOf(from) + 24, rightOf(to) - 24)
                : (rightOf(to) - 35).clamp(leftOf(to) + 24, leftOf(from) - 24);
            final direction = forward
                ? LogicalKeyboardKey.keyD
                : LogicalKeyboardKey.keyA;
            keys(game, {});
            game.player.onPlayerDeath();
            game.player.hp = 100;
            game.player.position.setValues(fromX, fromY - 2);
            tick(game, 8);
            game.boss.engaged = false;
            keys(game, {direction, LogicalKeyboardKey.space});
            game.update(1 / 60);
            var landed = false;
            for (var frame = 0; frame < 130; frame++) {
              final moving = forward
                  ? game.player.position.x < targetX
                  : game.player.position.x > targetX;
              keys(game, moving ? {direction} : {});
              game.boss.engaged = false;
              game.update(1 / 60);
              if (identical(game.player.supportingPlatform, to)) {
                landed = true;
                break;
              }
            }
            expect(
              landed,
              isTrue,
              reason:
                  'banco $index, rota $route, direção $forward, salto $step',
            );
          }
        }
      }
    }
  });

  test('vitória estabiliza pontes e impede novas trocas', () async {
    final game = await boot(checkpoint: 1);
    game.boss.takeDamage(LogicGuardian.maxHp);
    expect(game.bridges!.stable, isTrue);
    expect(game.bridges!.activate(game.bridges!.crystals[0]), isFalse);
    for (final bank in game.bridges!.banks) {
      expect(bank.platforms.any((p) => p.isSolid), isTrue);
      expect(bank.changing, isFalse);
    }
  });

  test('arena renderiza usando cenário e sprites existentes', () async {
    final game = await boot(checkpoint: 1);
    game.bridges!.banks[2].select(TempleRoute.lower);
    tick(game, 90);
    game.boss.engaged = false;
    final recorder = ui.PictureRecorder();
    game.render(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    const output = String.fromEnvironment('SNAPSHOT_OUT');
    if (output.isNotEmpty) {
      final image = await picture.toImage(1672, 941);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(output).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    }
    picture.dispose();
  });
}
