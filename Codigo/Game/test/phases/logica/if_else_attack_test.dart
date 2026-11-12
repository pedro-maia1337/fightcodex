import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/for_orb_combat.dart';
import 'package:linked_list_first_phase/phases/logica/combat/if_else_attack.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot({bool cyan = false}) async {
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
    game.bridges!.orangeActive = false; // Isola a regressão do IF/ELSE.
    game.player.hp = 100;
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    until(game, () => game.forCombat!.state == ForOrbState.ifElse);
    if (cyan) game.bridges!.activate(game.bridges!.crystals[1]);
    return game;
  }

  test(
    'decisão acontece após 1,5 s e usa a última altura, não a inicial',
    () async {
      final game = await boot();
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(930, 553);
      tick(game, 70);
      expect(attack.state, IfElseState.scanning);
      expect(attack.lowBranch, isNull);
      game.player.position.setValues(710, 658);
      until(game, () => attack.state == IfElseState.warning);
      expect(attack.elapsed, 0);
      expect(attack.lowBranch, isTrue);
    },
  );

  test(
    'subir durante o escaneamento escolhe o projétil das pontes altas',
    () async {
      final game = await boot();
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(710, 658);
      tick(game, 70);
      game.player.position.setValues(930, 553);
      until(game, () => attack.state == IfElseState.warning);
      expect(attack.lowBranch, isFalse);
      game.player.position.setValues(710, 658);
      tick(game, 20);
      expect(
        attack.lowBranch,
        isFalse,
        reason: 'a decisão não persegue o jogador depois do scan',
      );
    },
  );

  test('condição baixa avisa, produz onda e subir evita o dano', () async {
    final game = await boot(cyan: true);
    final attack = game.forCombat!.ifElse!;
    game.player.position.setValues(710, 658);
    until(game, () => attack.state == IfElseState.warning);
    final hp = game.player.hp;
    tick(game, 35);
    expect(attack.state, IfElseState.warning);
    expect(game.player.hp, hp);
    expect(game.ground.combatWarning, isTrue);
    game.player.position.setValues(930, 553);
    until(game, () => attack.state == IfElseState.recovery);
    expect(attack.lowBranch, isTrue);
    expect(attack.wasHit, isFalse);
    expect(game.player.hp, hp);
    expect(game.boss.exposed, isTrue);
  });

  test(
    'permanecer no chão do caminho perigoso recebe onda e não ganha janela',
    () async {
      final game = await boot(cyan: true);
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(1030, 658);
      until(game, () => attack.state == IfElseState.warning);
      final hp = game.player.hp;
      until(game, () => attack.state == IfElseState.recovery);
      expect(attack.lowBranch, isTrue);
      expect(attack.wasHit, isTrue);
      expect(game.player.hp, hp - 1);
      expect(game.boss.exposed, isFalse);
    },
  );

  test(
    'projétil mira a posição alta capturada e descer permite esquivar',
    () async {
      final game = await boot(cyan: true);
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(930, 553);
      until(game, () => attack.state == IfElseState.warning);
      expect(attack.lowBranch, isFalse);
      game.player.position.setValues(710, 658);
      final hp = game.player.hp;
      until(game, () => attack.state == IfElseState.recovery);
      expect(attack.wasHit, isFalse);
      expect(game.player.hp, hp);
      expect(game.boss.exposed, isTrue);
    },
  );

  test(
    'salva alta cobre o salto após travar a mira, com aviso antes do dano',
    () async {
      final game = await boot(cyan: true);
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(930, 553);
      until(game, () => attack.state == IfElseState.warning);
      final hp = game.player.hp;
      // Um salto curto não atravessa os três raios altos; é preciso sair da mira.
      game.player.position.setValues(930, 460);
      tick(game, 25);
      expect(game.player.hp, hp);
      for (
        var frame = 0;
        frame < 240 && attack.state != IfElseState.recovery;
        frame++
      ) {
        game.player.position.setValues(930, 460);
        game.update(1 / 60);
      }
      expect(attack.wasHit, isTrue);
      expect(game.player.hp, hp - 1);
    },
  );

  test('ficar na ponte alta perigosa recebe o projétil anunciado', () async {
    final game = await boot(cyan: true);
    final attack = game.forCombat!.ifElse!;
    game.player.position.setValues(930, 553);
    until(game, () => attack.state == IfElseState.warning);
    final hp = game.player.hp;
    until(game, () => attack.state == IfElseState.recovery);
    expect(attack.lowBranch, isFalse);
    expect(attack.wasHit, isTrue);
    expect(game.player.hp, hp - 1);
    expect(game.boss.exposed, isFalse);
  });

  test(
    'cristal cyan escolhe o caminho perigoso e trocar concede aviso completo',
    () async {
      final game = await boot();
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(710, 658);
      until(game, () => attack.state == IfElseState.warning);
      expect(attack.dangerousLeft, isFalse);
      tick(game, 40);
      expect(game.bridges!.activate(game.bridges!.crystals[1]), isTrue);
      tick(game, 1);
      expect(attack.dangerousLeft, isTrue);
      expect(attack.elapsed, 0);
      tick(game, 30);
      expect(attack.state, IfElseState.warning);
      until(game, () => attack.state == IfElseState.firing);
      expect(attack.dangerousLeft, isTrue);
    },
  );

  test('o caminho seguro da bifurcação não causa dano', () async {
    final game = await boot();
    final attack = game.forCombat!.ifElse!;
    game.player.position.setValues(930, 553);
    until(game, () => attack.state == IfElseState.warning);
    expect(attack.dangerousLeft, isFalse);
    final hp = game.player.hp;
    until(game, () => attack.state == IfElseState.recovery);
    expect(attack.wasHit, isFalse);
    expect(game.player.hp, hp);
  });

  test(
    'após esquiva a janela é curta e o FOR retoma com a próxima contagem',
    () async {
      final game = await boot();
      final attack = game.forCombat!.ifElse!;
      game.player.position.setValues(710, 658);
      until(game, () => attack.state == IfElseState.recovery);
      expect(game.boss.exposed, isTrue);
      tick(game, 60);
      expect(game.boss.exposed, isTrue);
      until(game, () => game.forCombat!.state == ForOrbState.waiting);
      expect(game.boss.exposed, isFalse);
      until(game, () => game.forCombat!.litCount == 5);
      expect(game.forCombat!.repetitions, 5);
      expect(game.boss.codeShieldActive, isFalse);
    },
  );

  test(
    'esfera, bifurcação e ondas renderizam nas camadas existentes',
    () async {
      final game = await boot(cyan: true);
      final attack = game.forCombat!.ifElse!;
      for (final target in [
        IfElseState.scanning,
        IfElseState.warning,
        IfElseState.firing,
      ]) {
        until(game, () => attack.state == target);
        tick(game, 1);
        final recorder = ui.PictureRecorder();
        game.render(ui.Canvas(recorder));
        recorder.endRecording().dispose();
      }
    },
  );

  test('morte cancela scan e limpa avisos sem ataques tardios', () async {
    final game = await boot(cyan: true);
    final attack = game.forCombat!.ifElse!;
    until(game, () => attack.state == IfElseState.warning);
    game.boss.takeDamage(LogicGuardian.maxHp);
    expect(attack.state, IfElseState.cancelled);
    expect(game.ground.combatWarning, isFalse);
    tick(game, 20);
    expect(game.world.children.whereType<IfElseAttack>(), isEmpty);
    expect(game.forCombat!.state, ForOrbState.stopped);
  });
}

void tick(LogicDuelGame game, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    game.update(1 / 60);
  }
}

void until(LogicDuelGame game, bool Function() condition, {int max = 1800}) {
  for (var frame = 0; frame < max && !condition(); frame++) {
    game.update(1 / 60);
  }
  expect(
    condition(),
    isTrue,
    reason: 'estado não alcançado: ${game.forCombat!.state}',
  );
}
