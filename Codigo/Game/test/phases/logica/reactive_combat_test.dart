import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/for_orb_combat.dart';
import 'package:linked_list_first_phase/phases/logica/combat/reactive_attack_selector.dart';
import 'package:linked_list_first_phase/phases/logica/combat/while_attack.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';
import 'package:linked_list_first_phase/phases/logica/traversal/temple_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot({bool orange = false}) async {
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
    tick(game, 8);
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    return game;
  }

  test('acima de 50% mantém a sequência e o ritmo aprovados', () async {
    final game = await boot(orange: true);
    final combat = game.forCombat!;
    combat.selector.observe(game.player.position, orangeActive: true, dt: 9);
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2 - 1);
    expect(game.boss.hp, LogicGuardian.maxHp ~/ 2 + 1);
    expect(combat.reactive, isFalse);
    expect(combat.tempo, 1);
    until(game, () => combat.litCount == 1);
    expect(combat.selector.lastAttack, ReactiveAttack.forLoop);
    expect(game.bridges!.banks.any((bank) => bank.blocked), isFalse);
  });

  test(
    'em 50% jogador parado escolhe FOR acelerado com aviso preservado',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      combat.selector.observe(
        game.player.position,
        orangeActive: false,
        dt: 3.1,
      );
      game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
      expect(combat.reactive, isTrue);
      expect(combat.tempo, 1.15);
      until(game, () => combat.litCount == 1);
      expect(combat.selector.lastAttack, ReactiveAttack.forLoop);
      tick(game, 30);
      expect(combat.litCount, 1);
      tick(game, 8);
      expect(combat.litCount, 2);
      until(game, () => combat.litCount == 3);
      expect(combat.explodedCount, 0);
      expect(
        combat.orbs.first.timeToExplosion / combat.tempo,
        greaterThan(0.7),
      );
    },
  );

  test('mudança de altura escolhe a função IF/ELSE existente', () async {
    final game = await boot();
    final combat = game.forCombat!;
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
    game.player.position.setValues(930, 553);
    until(game, () => combat.state == ForOrbState.ifElse);
    expect(combat.selector.lastAttack, ReactiveAttack.ifElse);
    expect(combat.ifElse!.tempo, 1.15);
    expect(combat.ifElse!.scanTime, lessThan(1.5));
    expect(combat.ifElse!.scanTime, greaterThanOrEqualTo(1.2));
    expect(combat.ifElse!.warningTime, greaterThanOrEqualTo(0.65));
    expect(
      combat.litCount,
      0,
      reason: 'não impõe FOR antes do scan na segunda metade',
    );
  });

  test(
    'demora com cristal escolhe WHILE sem exigir ordem FOR-IF-WHILE',
    () async {
      final game = await boot(orange: true);
      final combat = game.forCombat!;
      combat.selector.observe(game.player.position, orangeActive: true, dt: 9);
      game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
      until(game, () => combat.state == ForOrbState.whileLoop);
      expect(combat.selector.lastAttack, ReactiveAttack.whileLoop);
      expect(combat.whileAttack!.tempo, 1.15);
      expect(combat.whileAttack!.warningDuration, lessThan(0.85));
      expect(
        combat.whileAttack!.warningDuration,
        greaterThanOrEqualTo(WhileAttack.minimumWarning),
      );
      expect(game.boss.codeShieldActive, isTrue);
      expect(combat.litCount, 0);
    },
  );

  test('limite de repetição é aplicado pela máquina de estados', () async {
    final game = await boot();
    final combat = game.forCombat!;
    combat.selector.observe(game.player.position, orangeActive: false, dt: 3.1);
    combat.selector.record(ReactiveAttack.forLoop);
    combat.selector.record(ReactiveAttack.forLoop);
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
    until(game, () => combat.selector.lastAttack == ReactiveAttack.ifElse);
    expect(combat.state, ForOrbState.ifElse);
    expect(combat.selector.consecutive, 1);
  });

  test(
    'perder metade da vida não interrompe um aviso já em andamento',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      until(game, () => combat.litCount == 2);
      final first = combat.orbs.first;
      game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
      tick(game, 5);
      expect(combat.orbs.first, same(first));
      expect(combat.ifElse, isNull);
      expect(combat.whileAttack, isNull);
      expect(first.exploded, isFalse);
    },
  );

  test(
    'bloqueio pisca antes de fechar e nunca elimina as duas rotas',
    () async {
      final game = await boot();
      game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
      final bank = game.bridges!.banks[1];
      until(game, () => bank.blocked);
      expect(bank.changing, isTrue);
      expect(
        bank.platforms
            .where((p) => p.route == TempleRoute.upper)
            .every((p) => p.isSolid && p.warning),
        isTrue,
      );
      tick(game, 30);
      expect(bank.platforms.first.isSolid, isTrue);
      for (var frame = 0; frame < 420; frame++) {
        game.update(1 / 60);
        expect(bank.platforms.any((p) => p.isSolid), isTrue);
        expect(game.bridges!.refuges.every((p) => p.isSolid), isTrue);
      }
      expect(bank.blocked, isFalse);
    },
  );

  test(
    'seletor não aborta o WHILE ativo quando o jogador muda de altura',
    () async {
      final game = await boot(orange: true);
      final combat = game.forCombat!;
      combat.selector.observe(game.player.position, orangeActive: true, dt: 9);
      game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
      until(game, () => combat.state == ForOrbState.whileLoop);
      final attack = combat.whileAttack;
      game.player.position.setValues(930, 553);
      tick(game, 35);
      game.player.position.setValues(710, 658);
      tick(game, 35);
      expect(combat.state, ForOrbState.whileLoop);
      expect(combat.whileAttack, same(attack));
      expect(game.boss.codeShieldActive, isTrue);
    },
  );
}

void tick(LogicDuelGame game, int frames) {
  for (var frame = 0; frame < frames; frame++) {
    game.update(1 / 60);
  }
}

void until(LogicDuelGame game, bool Function() condition, {int max = 2400}) {
  for (var frame = 0; frame < max && !condition(); frame++) {
    game.update(1 / 60);
  }
  expect(
    condition(),
    isTrue,
    reason: 'estado não alcançado: ${game.forCombat!.state}',
  );
}
