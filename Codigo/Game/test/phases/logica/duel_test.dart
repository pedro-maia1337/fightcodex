import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/for_fireball.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';
import 'package:linked_list_first_phase/phases/logica/duel/while_ground_wave.dart';
import 'package:linked_list_first_phase/phases/logica/combat/logic_duel_director.dart';
import 'package:linked_list_first_phase/phases/logica/logica_fx_config.dart';
import 'package:linked_list_first_phase/shared/fx/scene_parallax_layer.dart';
import 'package:linked_list_first_phase/shared/player/player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot({
    void Function(bool)? onFinished,
    bool playIntro = false,
  }) async {
    final game = LogicDuelGame(onFinished: onFinished, playIntro: playIntro);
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

  Future<List<Sprite>> whileFrames(String name) async =>
      whileAttackFrames((await Sprite.load('phases/logica/boss/$name')).image);

  test('usa o Player da Árvore Binária e a arena de lógica', () async {
    final game = await boot();
    expect(game.player, isA<Player>());
    expect(game.player.position.x, LogicDuelGame.spawnX);
    expect(game.ground.platformTopY, LogicDuelGame.floorTop);
    expect(game.world.children.whereType<SceneParallaxLayer>().length, 3);
    expect(game.player.sword, same(logicSwordTuning));
  });

  test('bases dos pilares continuam no piso quando a câmera sobe', () async {
    final game = await boot();
    final layers = game.world.children.whereType<SceneParallaxLayer>();
    final arches = layers.singleWhere((l) => l.priority == logicPriorityArches);
    for (final offset in [0.0, -160.0, -300.0]) {
      game.camera.viewfinder.position.y = arches.referencePosition.y + offset;
      final baseY = arches.renderPosition.y + arches.size.y * 715 / 941;
      expect(baseY, closeTo(game.ground.platformTopY + 3, 0.001));
    }
    for (final layer in layers) {
      expect(layer.size.x / layer.size.y,
          closeTo(layer.sprite.srcSize.x / layer.sprite.srcSize.y, 0.001));
    }
  });

  test('abertura trava o duelo e libera ao terminar', () async {
    final game = await boot(playIntro: true);
    expect(game.director.stage, DuelStage.intro);
    expect(game.player.controlsLocked, isTrue);
    expect(game.boss.engaged, isFalse);
    game.boss.position.x = game.player.position.x + 180;
    for (var i = 0; i < 120; i++) game.update(1 / 60);
    expect(game.boss.windingUp, isFalse);
    for (var i = 0; i < 60; i++) game.update(1 / 60);
    expect(game.director.stage, DuelStage.playing);
    expect(game.player.controlsLocked, isFalse);
    expect(game.boss.engaged, isTrue);
  });

  test('câmera segue o jogador também na vertical, como na Árvore', () async {
    final game = await boot();
    for (var i = 0; i < 60; i++) game.update(1 / 60);
    final restY = game.camera.viewfinder.position.y;
    game.player.position.y = LogicDuelGame.floorTop - 260;
    for (var i = 0; i < 10; i++) {
      game.player.position.y = LogicDuelGame.floorTop - 260;
      game.update(1 / 60);
    }
    expect(game.camera.viewfinder.position.y, lessThan(restY));
  });

  test('golpe da espada usa o feedback da Árvore: hit-stop e efeitos', () async {
    final game = await boot();
    for (var i = 0; i < 4; i++) game.update(1 / 60);
    game.boss.position.x = game.player.position.x + 140;
    final before = game.boss.hp;
    expect(game.player.requestAttack(), isTrue);
    var hitAt = -1;
    for (var i = 0; i < 20 && hitAt < 0; i++) {
      game.update(1 / 60);
      if (game.boss.hp < before) hitAt = i;
    }
    expect(hitAt, greaterThanOrEqualTo(0));
    expect(before - game.boss.hp, logicSwingDamage);
    // O hit-stop congela o mundo por alguns quadros logo após o contato.
    final frozenX = game.player.position.x;
    game.update(1 / 60);
    expect(game.player.position.x, frozenX);
  });

  test('metade da vida enfurece a Sentinela uma única vez', () async {
    final game = await boot();
    expect(game.boss.enraged, isFalse);
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
    expect(game.boss.enraged, isTrue);
    expect(game.director.actLabel, contains('FASE 2'));
  });

  test('derrota toca a cinemática antes de encerrar', () async {
    final outcomes = <bool>[];
    final game = await boot(onFinished: outcomes.add);
    game.player.hp = 1;
    expect(game.player.takeCombatDamage(1, reason: 'teste'), isTrue);
    expect(game.director.stage, DuelStage.defeated);
    expect(outcomes, isEmpty);
    for (var i = 0; i < 240 && outcomes.isEmpty; i++) game.update(1 / 60);
    expect(outcomes, [false]);
  });

  test('teclas movem o Player original e a câmera o acompanha', () async {
    final game = await boot();
    game.update(1 / 60);
    final cameraX = game.camera.viewfinder.position.x;
    final playerX = game.player.position.x;
    game.onKeyEvent(
      const KeyDownEvent(logicalKey: LogicalKeyboardKey.keyD, physicalKey: PhysicalKeyboardKey.keyD, timeStamp: Duration.zero),
      {LogicalKeyboardKey.keyD},
    );
    for (var i = 0; i < 80; i++) game.update(1 / 60);
    expect(game.player.position.x, greaterThan(playerX));
    expect(game.camera.viewfinder.position.x, greaterThan(cameraX));
  });

  test('ataque usa a sequência animada do Player compartilhado', () async {
    final game = await boot();
    for (var i = 0; i < 4; i++) game.update(1 / 60);
    expect(game.player.isOnGround, isTrue);
    expect(game.player.requestAttack(), isTrue);
    expect(game.player.attack.swing, SwordSwing.first);
    game.update(1 / 60);
    expect(game.player.state, PlayerState.attack1);
  });

  test('Sentinela fica parada à distância e caminha ao se aproximar', () async {
    final game = await boot();
    game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.idle);
    final initialX = game.boss.position.x;

    game.player.position.x = initialX - 350;
    for (var i = 0; i < 30; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.walking);
    expect(game.boss.position.x, lessThan(initialX));
    expect(game.boss.facingDirection, -1);

    game.player.position.x = game.boss.position.x - 100;
    game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.idle);
    expect(game.player.hp, playerMaxHp);
  });

  test('espada aciona a reação de dano sem iniciar ataques do boss', () async {
    final game = await boot();
    for (var i = 0; i < 4; i++) game.update(1 / 60);
    game.boss.position.x = game.player.position.x + 140;
    expect(game.player.requestAttack(), isTrue);
    for (var i = 0; i < 15; i++) game.update(1 / 60);
    expect(game.boss.hp, lessThan(LogicGuardian.maxHp));
    expect(game.boss.motionState, GuardianMotion.hurt);
    expect(game.player.hp, playerMaxHp);
    for (var i = 0; i < 30; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.idle);
  });

  test('vitória espera a animação de morte e acontece uma vez', () async {
    final outcomes = <bool>[];
    final game = await boot(onFinished: outcomes.add);
    expect(game.boss.takeDamage(LogicGuardian.maxHp), isTrue);
    expect(game.boss.motionState, GuardianMotion.dying);
    expect(game.boss.takeDamage(1), isFalse);
    expect(outcomes, isEmpty);

    for (var i = 0; i < 60; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.dying);
    expect(outcomes, isEmpty);

    for (var i = 0; i < 240 && game.boss.motionState != GuardianMotion.dead; i++) {
      game.update(1 / 60);
    }
    expect(game.boss.motionState, GuardianMotion.dead);
    // A tomada final segura um instante antes de encerrar a fase.
    expect(outcomes, isEmpty);
    for (var i = 0; i < 240 && outcomes.isEmpty; i++) game.update(1 / 60);
    expect(outcomes, [true]);
    expect(game.paused, isTrue);
  });

  test('if/else avisa o lado escolhido e acerta uma vez com o punho', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    for (var i = 0; i < 90; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.ifElseWindup);
    expect(game.boss.attackDirection, -1);
    expect(game.player.hp, playerMaxHp);

    for (var i = 0; i < 45; i++) game.update(1 / 60);
    expect(game.player.hp, playerMaxHp - 1);
    expect(game.boss.motionState, GuardianMotion.ifElseStrike);
    for (var i = 0; i < 30; i++) game.update(1 / 60);
    expect(game.player.hp, playerMaxHp - 1);
    expect(game.boss.motionState, GuardianMotion.ifElseRecovery);
  });

  test('if/else erra quando o jogador troca de lado durante o aviso', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    for (var i = 0; i < 90; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.ifElseWindup);
    game.player.position.x = game.boss.position.x + 100;
    for (var i = 0; i < 60; i++) game.update(1 / 60);
    expect(game.player.hp, playerMaxHp);
    expect(game.boss.attackDirection, -1);
  });

  test('dano durante a preparacao nao cancela o if/else', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    for (var i = 0; i < 90; i++) game.update(1 / 60);
    expect(game.boss.windingUp, isTrue);
    expect(game.boss.takeDamage(4), isTrue);
    expect(game.boss.motionState, GuardianMotion.ifElseWindup);
    for (var i = 0; i < 45; i++) game.update(1 / 60);
    expect(game.player.hp, playerMaxHp - 1);
    expect(game.boss.motionState, GuardianMotion.ifElseStrike);
  });

  test('cooldown avanca mesmo durante dano e reacao', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    for (var i = 0; i < 72; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.idle);
    expect(game.boss.takeDamage(1), isTrue);
    for (var i = 0; i < 12; i++) game.update(1 / 60);
    expect(game.boss.takeDamage(1), isTrue);
    expect(game.boss.motionState, GuardianMotion.hurt);
    for (var i = 0; i < 20; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.ifElseWindup);
  });

  test('golpes repetidos nao prendem a Sentinela em dano', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    var iniciouAtaque = false;
    for (var i = 0; i < 120; i++) {
      if (i % 10 == 0) game.boss.takeDamage(1);
      game.update(1 / 60);
      iniciouAtaque |= game.boss.motionState == GuardianMotion.ifElseWindup;
    }
    expect(iniciouAtaque, isTrue);
    expect(game.boss.hp, LogicGuardian.maxHp - 12);
  });

  test('for dispara tres bolas de fogo pelo canhao', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 400;
    for (var i = 0; i < 120 &&
        game.boss.motionState != GuardianMotion.forWindup; i++) {
      game.update(1 / 60);
    }
    expect(game.boss.motionState, GuardianMotion.forWindup);
    expect(game.boss.attackDirection, -1);

    for (var i = 0; i < 39; i++) game.update(1 / 60);
    expect(game.boss.motionState, GuardianMotion.forFiring);
    expect(game.boss.forShotsFired, 1);
    expect(game.world.children.whereType<ForFireballRelease>(), isNotEmpty);
    final fireballs = game.world.children.whereType<ForFireball>().toList();
    expect(fireballs, isNotEmpty);
    expect(fireballs.first.velocity.x, lessThan(0));
    expect(fireballs.first.position.x, lessThan(game.boss.position.x));

    final impactFramesSeen = <int>{};
    for (var i = 0; i < 60; i++) {
      game.update(1 / 60);
      impactFramesSeen.addAll(
        game.world.children.whereType<ForFireballImpact>().map((fx) => fx.frameIndex),
      );
    }
    expect(game.boss.forShotsFired, LogicGuardian.forShotCount);
    expect(game.player.hp, lessThan(playerMaxHp));
    expect(impactFramesSeen, containsAll(<int>[0, 1, 2, 3, 4, 5]));
  });

  test('for mira antes da sequencia e permite esquiva', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 400;
    for (var i = 0; i < 120 &&
        game.boss.motionState != GuardianMotion.forWindup; i++) {
      game.update(1 / 60);
    }
    expect(game.boss.motionState, GuardianMotion.forWindup);
    game.player.position.x = game.boss.position.x + 300;
    for (var i = 0; i < 100; i++) game.update(1 / 60);
    expect(game.boss.forShotsFired, LogicGuardian.forShotCount);
    expect(game.player.hp, playerMaxHp);
  });

  test('dano nao interrompe os disparos do for', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 400;
    for (var i = 0; i < 120 &&
        game.boss.motionState != GuardianMotion.forWindup; i++) {
      game.update(1 / 60);
    }
    expect(game.boss.motionState, GuardianMotion.forWindup);
    expect(game.boss.takeDamage(4), isTrue);
    expect(game.boss.motionState, GuardianMotion.forWindup);
    for (var i = 0; i < 90; i++) game.update(1 / 60);
    expect(game.boss.forShotsFired, LogicGuardian.forShotCount);
  });

  test('depois do if/else a Sentinela alterna para o for', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 180;
    var sawIfElse = false;
    var sawFor = false;
    for (var i = 0; i < 340 && !sawFor; i++) {
      game.update(1 / 60);
      sawIfElse |= game.boss.motionState == GuardianMotion.ifElseWindup;
      sawFor |= game.boss.motionState == GuardianMotion.forWindup;
    }
    expect(sawIfElse, isTrue);
    expect(sawFor, isTrue);
  });

  test('while vem depois do for e libera quatro ondas mesmo recebendo dano', () async {
    final game = await boot();
    game.boss.position.x = game.player.position.x + 400;
    var sawFor = false;
    for (var i = 0; i < 420 &&
        game.boss.motionState != GuardianMotion.whileWindup; i++) {
      game.update(1 / 60);
      sawFor |= game.boss.motionState == GuardianMotion.forWindup;
    }
    expect(sawFor, isTrue);
    expect(game.boss.motionState, GuardianMotion.whileWindup);
    expect(game.boss.takeDamage(1), isTrue);
    expect(game.boss.motionState, GuardianMotion.whileWindup);
    final poseFrames = <int>{game.boss.whilePoseFrame};
    for (var i = 0; i < 46; i++) {
      game.update(1 / 60);
      poseFrames.add(game.boss.whilePoseFrame);
    }
    expect(poseFrames, containsAll(<int>[0, 1, 2, 3, 4]));
    for (var i = 0; i < 59; i++) game.update(1 / 60);
    expect(game.boss.whileWavesFired, LogicGuardian.whileWaveCount);
  });

  test('onda do while acerta o jogador no chao', () async {
    final game = await boot();
    final frames = await whileFrames('while-ground-wave-8frames.png');
    final impactFrames = await whileFrames('while-hit-splash-8frames.png');
    final feet = game.player.position.clone();

    await game.world.add(WhileGroundWave(
      position: Vector2(feet.x + 100, LogicDuelGame.floorTop),
      frames: frames,
      impactFrames: impactFrames,
      player: game.player,
      direction: -1,
      arenaWidth: LogicDuelGame.arenaWidth,
      isBossDefeated: () => false,
    ));
    for (var i = 0; i < 22; i++) game.update(1 / 60);
    expect(game.player.hp, playerMaxHp - 1);
  });

  test('onda do while passa sob o jogador no alto', () async {
    final game = await boot();
    final frames = await whileFrames('while-ground-wave-8frames.png');
    final impactFrames = await whileFrames('while-hit-splash-8frames.png');
    final feet = game.player.position.clone();
    await game.world.add(WhileGroundWave(
      position: Vector2(feet.x + 100, LogicDuelGame.floorTop),
      frames: frames,
      impactFrames: impactFrames,
      player: game.player,
      direction: -1,
      arenaWidth: LogicDuelGame.arenaWidth,
      isBossDefeated: () => false,
    ));
    for (var i = 0; i < 22; i++) {
      game.player.position.y = LogicDuelGame.floorTop - 110;
      game.update(1 / 60);
    }
    expect(game.player.hp, playerMaxHp);
  });

  test('onda e impacto do while percorrem os quadros da animacao', () async {
    final game = await boot();
    final frames = await whileFrames('while-ground-wave-8frames.png');
    final impactSprites = await whileFrames('while-hit-splash-8frames.png');
    await game.world.add(WhileGroundWave(
      position: Vector2(game.player.position.x + 230, LogicDuelGame.floorTop),
      frames: frames,
      impactFrames: impactSprites,
      player: game.player,
      direction: -1,
      arenaWidth: LogicDuelGame.arenaWidth,
      isBossDefeated: () => false,
    ));
    final waveFrames = <int>{};
    final impactFrames = <int>{};
    for (var i = 0; i < 85; i++) {
      game.update(1 / 60);
      waveFrames.addAll(
        game.world.children.whereType<WhileGroundWave>().map((wave) => wave.frameIndex),
      );
      impactFrames.addAll(
        game.world.children.whereType<WhileGroundImpact>().map((fx) => fx.frameIndex),
      );
    }
    expect(waveFrames, containsAll(<int>[0, 1, 2, 3, 4, 5, 6, 7]));
    expect(impactFrames, containsAll(<int>[0, 1, 2, 3, 4, 5, 6, 7]));
  });
}
