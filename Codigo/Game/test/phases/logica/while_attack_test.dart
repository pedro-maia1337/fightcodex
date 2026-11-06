import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/for_orb_combat.dart';
import 'package:linked_list_first_phase/phases/logica/combat/while_attack.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot({bool orange = true}) async {
    final game = LogicDuelGame(
      withBridgeArena: true,
      checkpoint: 1,
      playIntro: false,
    );
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.player.hp = 100;
    game.bridges!.orangeActive = orange;
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    return game;
  }

  void keys(LogicDuelGame game, Set<LogicalKeyboardKey> pressed) {
    game.onKeyEvent(
      const KeyDownEvent(
        logicalKey: LogicalKeyboardKey.keyJ,
        physicalKey: PhysicalKeyboardKey.keyJ,
        timeStamp: Duration.zero,
      ),
      pressed,
    );
  }

  test('WHILE entra depois do FOR e IF/ELSE com escudo invulnerável', () async {
    final game = await boot();
    until(game, () => game.forCombat!.state == ForOrbState.exhausted);
    expect(
      game.boss.exposed,
      isTrue,
      reason: 'a janela do FOR continua disponível',
    );
    expect(game.boss.codeShieldActive, isFalse);
    until(game, () => game.forCombat!.state == ForOrbState.ifElse);
    expect(game.boss.codeShieldActive, isFalse);
    until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
    final attack = game.forCombat!.whileAttack!;
    expect(attack.state, WhileState.warning);
    expect(game.boss.codeShieldActive, isTrue);
    final hp = game.boss.hp;
    expect(game.boss.receiveSwordHit(4, direction: 1), isFalse);
    expect(game.boss.hp, hp);
  });

  test(
    'cristal já desativado não é reativado artificialmente ao entrar no ataque',
    () async {
      final game = await boot(orange: false);
      until(game, () => game.forCombat!.state == ForOrbState.ifElse);
      until(game, () => game.forCombat!.state == ForOrbState.waiting);
      expect(game.forCombat!.whileAttack, isNull);
      expect(game.bridges!.orangeActive, isFalse);
      expect(game.boss.codeShieldActive, isFalse);
      until(game, () => game.forCombat!.litCount == 5);
    },
  );

  test(
    'todo tiro começa com mira e aviso sem causar dano antecipado',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      final hp = game.player.hp;
      tick(game, 24);
      expect(attack.state, WhileState.warning);
      expect(attack.shotsFired, 0);
      expect(attack.projectiles, isEmpty);
      expect(game.player.hp, hp);
      until(game, () => attack.shotsFired == 1);
      expect(attack.lastShotAt, greaterThanOrEqualTo(0.85));
      until(game, () => attack.state == WhileState.warning);
      final count = attack.shotsFired;
      tick(game, 12);
      expect(attack.shotsFired, count);
    },
  );

  test('a mira é fixada no aviso e não persegue uma troca de ponte', () async {
    final game = await boot();
    until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
    final attack = game.forCombat!.whileAttack!;
    final aim = attack.aimPoint;
    game.player.position.setValues(1710, 658);
    until(game, () => attack.shotsFired == 1);
    expect(attack.aimPoint, aim);
    expect(attack.projectiles.first.velocity.x, lessThan(0));
    until(game, () => attack.state == WhileState.warning);
    expect(attack.aimPoint.x, greaterThan(1200));
  });

  test(
    'cadência acelera com o tempo mas mantém limites e poucos projéteis vivos',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      final initial = attack.warningDuration + attack.intervalDuration;
      var count = attack.shotsFired;
      double? previous;
      for (var frame = 0; frame < 2100; frame++) {
        game.update(1 / 60);
        if (attack.shotsFired != count) {
          if (previous != null) {
            expect(
              attack.lastShotAt - previous,
              greaterThanOrEqualTo(
                WhileAttack.minimumWarning +
                    WhileAttack.minimumInterval -
                    0.001,
              ),
            );
          }
          previous = attack.lastShotAt;
          count = attack.shotsFired;
        }
        expect(
          attack.warningDuration,
          greaterThanOrEqualTo(WhileAttack.minimumWarning),
        );
        expect(
          attack.intervalDuration,
          greaterThanOrEqualTo(WhileAttack.minimumInterval),
        );
        expect(attack.projectiles.length, lessThanOrEqualTo(8));
      }
      expect(
        attack.warningDuration + attack.intervalDuration,
        lessThan(initial),
      );
      expect(attack.warningDuration, WhileAttack.minimumWarning);
      expect(attack.intervalDuration, WhileAttack.minimumInterval);
      expect(attack.shotsFired, greaterThan(10));
    },
  );

  test(
    'J no laranja quebra escudo, encerra tiros e preserva o checkpoint',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      until(game, () => attack.shotsFired >= 2);
      game.player.position.setValues(1735, 658);
      keys(game, {LogicalKeyboardKey.keyA});
      tick(game, 10);
      keys(game, {});
      tick(game, 6);
      keys(game, {LogicalKeyboardKey.keyJ});
      tick(game, 1);
      keys(game, {});
      until(game, () => attack.state == WhileState.breaking);
      expect(game.bridges!.checkpoint, 2);
      expect(game.bridges!.orangeActive, isFalse);
      expect(game.boss.codeShieldActive, isFalse);
      expect(attack.projectiles, isEmpty);
      final shots = attack.shotsFired;
      final hp = game.player.hp;
      until(game, () => attack.state == WhileState.counterattack);
      expect(game.player.hp, hp, reason: 'não há dano tardio depois da quebra');
      expect(attack.shotsFired, shots);
      expect(game.boss.exposed, isTrue);
      expect(game.boss.receiveSwordHit(4, direction: -1), isTrue);
      tick(game, 50);
      expect(game.boss.exposed, isTrue);
      until(game, () => game.forCombat!.state == ForOrbState.waiting);
      expect(game.boss.exposed, isFalse);
      until(game, () => game.forCombat!.litCount == 5);
    },
  );

  test(
    'quebrar a condição no aviso impede o tiro que estava sendo carregado',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      tick(game, 35);
      expect(game.bridges!.activate(game.bridges!.crystals[2]), isTrue);
      tick(game, 1);
      expect(attack.state, WhileState.breaking);
      expect(attack.shotsFired, 0);
      expect(game.boss.codeShieldActive, isFalse);
    },
  );

  test(
    'reativar o cristal durante a janela retoma o loop com novo aviso completo',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      game.bridges!.activate(game.bridges!.crystals[2]);
      until(game, () => attack.state == WhileState.counterattack);
      tick(game, 80);
      expect(game.bridges!.activate(game.bridges!.crystals[2]), isTrue);
      tick(game, 1);
      expect(attack.state, WhileState.warning);
      expect(game.boss.codeShieldActive, isTrue);
      expect(game.boss.exposed, isFalse);
      expect(attack.activeElapsed, 0);
      final count = attack.shotsFired;
      tick(game, 20);
      expect(attack.shotsFired, count);
    },
  );

  test(
    'morte cancela escudo e projéteis sem executar uma próxima etapa',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      until(game, () => attack.shotsFired >= 2);
      game.boss.takeDamage(LogicGuardian.maxHp);
      expect(attack.state, WhileState.cancelled);
      expect(game.boss.codeShieldActive, isFalse);
      expect(attack.projectiles, isEmpty);
      tick(game, 20);
      expect(game.world.children.whereType<WhileAttack>(), isEmpty);
      expect(game.forCombat!.state, ForOrbState.stopped);
    },
  );

  test('tiro fatal cancela o loop e todos os projéteis restantes', () async {
    final game = await boot();
    until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
    final attack = game.forCombat!.whileAttack!;
    game.player.position.setValues(710, 658);
    game.player.hp = 1;
    until(game, () => game.player.isDefeated);
    expect(attack.shotsFired, greaterThan(0));
    expect(attack.state, WhileState.cancelled);
    expect(attack.projectiles, isEmpty);
    expect(game.boss.codeShieldActive, isFalse);
    expect(game.forCombat!.state, ForOrbState.stopped);
  });

  test(
    'escudo, vínculo, mira e quebra renderizam sem painel de código',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.state == ForOrbState.whileLoop);
      final attack = game.forCombat!.whileAttack!;
      for (final state in [
        WhileState.warning,
        WhileState.breaking,
        WhileState.counterattack,
      ]) {
        if (state == WhileState.breaking) {
          game.bridges!.activate(game.bridges!.crystals[2]);
        }
        until(game, () => attack.state == state);
        final recorder = ui.PictureRecorder();
        game.render(ui.Canvas(recorder));
        recorder.endRecording().dispose();
      }
      expect(
        game.camera.viewport.children.any(
          (c) => c.runtimeType.toString() == 'CodePanel',
        ),
        isFalse,
      );
    },
  );
}

void tick(LogicDuelGame game, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    game.update(1 / 60);
  }
}

void until(LogicDuelGame game, bool Function() condition, {int max = 3600}) {
  for (var frame = 0; frame < max && !condition(); frame++) {
    game.update(1 / 60);
  }
  expect(
    condition(),
    isTrue,
    reason:
        'estado não alcançado: ${game.forCombat!.state}/${game.forCombat!.whileAttack?.state}',
  );
}
