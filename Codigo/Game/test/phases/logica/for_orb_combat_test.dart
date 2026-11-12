import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/combat/for_orb_combat.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_duel_game.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';
import 'package:linked_list_first_phase/phases/logica/duel/for_fireball.dart';
import 'package:linked_list_first_phase/phases/logica/duel/while_ground_wave.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LogicDuelGame> boot() async {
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
    game.bridges!.orangeActive = false; // Isola a regressão do ataque FOR.
    game.player.hp = 100;
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
    tick(game, 8);
    return game;
  }

  test(
    'orbes acendem um por vez, da esquerda para a direita, sem dano antecipado',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      until(game, () => combat.litCount == 1);
      final hp = game.player.hp;
      tick(game, 25);
      expect(combat.litCount, 1);
      expect(combat.explodedCount, 0);
      expect(game.player.hp, hp);
      until(game, () => combat.litCount == 3);
      final xs = combat.orbs.map((orb) => orb.position.x).toList();
      expect(xs[0], lessThan(xs[1]));
      expect(xs[1], lessThan(xs[2]));
      expect(combat.explodedCount, 0);
      expect(
        combat.orbs.last.timeToExplosion,
        greaterThanOrEqualTo(ForOrbCombat.warningLead),
      );
    },
  );

  test(
    'pulso é sincronizado e cada explosão respeita a ordem de acendimento',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      until(game, () => combat.litCount == 3);
      expect(combat.orbs[0].pulse, combat.orbs[1].pulse);
      expect(combat.orbs[1].pulse, combat.orbs[2].pulse);
      for (var count = 1; count <= 3; count++) {
        until(game, () => combat.explodedCount == count);
        for (var index = 0; index < 3; index++) {
          expect(combat.orbs[index].exploded, index < count);
        }
      }
      expect(combat.state, ForOrbState.settling);
      expect(game.boss.exposed, isFalse);
    },
  );

  test(
    'contagem muda de três para cinco e depois dois em ciclos completos',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      for (final expected in [3, 5, 2]) {
        until(
          game,
          () =>
              combat.state == ForOrbState.detonating &&
              combat.litCount == expected,
        );
        expect(combat.repetitions, expected);
        expect(combat.orbs.length, expected);
        final xs = combat.orbs.map((orb) => orb.position.x).toList();
        for (var index = 1; index < xs.length; index++) {
          expect(xs[index], greaterThan(xs[index - 1]));
        }
        until(game, () => combat.state == ForOrbState.exhausted);
        expect(combat.explodedCount, expected);
        final cycle = combat.cycle;
        until(game, () => combat.cycle > cycle);
      }
    },
  );

  test(
    'exaustão só começa após a última explosão e dura alguns segundos',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      until(game, () => combat.state == ForOrbState.settling);
      expect(game.boss.receiveSwordHit(4, direction: 1), isFalse);
      tick(game, 10);
      expect(game.boss.orbExhausted, isFalse);
      until(game, () => combat.state == ForOrbState.exhausted);
      expect(game.boss.orbExhausted, isTrue);
      final hp = game.boss.hp;
      expect(game.boss.receiveSwordHit(4, direction: 1), isTrue);
      expect(game.boss.hp, hp - 4);
      tick(game, 120);
      expect(game.boss.exposed, isTrue);
      until(game, () => combat.state == ForOrbState.waiting);
      expect(game.boss.exposed, isFalse);
      expect(game.boss.orbExhausted, isFalse);
    },
  );

  test(
    'sequência curta também ameaça o centro, sem deixar o boss como refúgio',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      combat.cycle = 2;
      until(game, () => combat.litCount == 2);
      expect(
        combat.orbs.any((orb) => identical(orb.target, game.ground)),
        isTrue,
      );
      expect(
        combat.orbs.last.timeToExplosion,
        greaterThanOrEqualTo(ForOrbCombat.warningLead),
      );
    },
  );

  test('explosão só atinge a ponte e a altura avisadas', () async {
    final game = await boot();
    final combat = game.forCombat!;
    until(game, () => combat.litCount == 3);
    final orb = combat.orbs.first;
    // Outro patamar no mesmo x fica fora da área de explosão.
    final hp = game.player.hp;
    for (var frame = 0; frame < 180 && !orb.exploded; frame++) {
      // Isola a colisão do orbe, sem atravessar a zona de morte por queda.
      game.player.position.setValues(orb.position.x, orb.position.y + 200);
      game.update(1 / 60);
    }
    expect(orb.exploded, isTrue);
    expect(game.player.hp, hp);
    final central = combat.orbs[1];
    game.player.position.setValues(central.position.x, central.position.y + 34);
    until(game, () => central.exploded);
    expect(game.player.hp, hp - 1);
    tick(game, 4);
    expect(game.player.hp, hp - 1, reason: 'um orbe não causa dano repetido');
  });

  test('bordas da ponte marcada também causam dano', () async {
    final game = await boot();
    final combat = game.forCombat!;
    until(game, () => combat.litCount == 3);
    final central = combat.orbs[1];
    final position = central.position.clone();
    final target = central.target;
    combat.stop();
    final orb = ForEnergyOrb(
      position: position,
      target: target,
      player: game.player,
      clock: () => 0,
      explodeAt: 1,
    );
    game.player.position.setValues(position.x + 175, position.y + 36);
    final hp = game.player.hp;
    orb.explode();
    expect(game.player.hp, hp - 1);
  });

  test('pular acima da região marcada evita a explosão', () async {
    final game = await boot();
    final combat = game.forCombat!;
    until(game, () => combat.litCount == 3);
    final central = combat.orbs[1];
    final position = central.position.clone();
    final target = central.target;
    combat.stop();
    final orb = ForEnergyOrb(
      position: position,
      target: target,
      player: game.player,
      clock: () => 0,
      explodeAt: 1,
    );
    game.player.position.setValues(position.x, position.y - 90);
    final hp = game.player.hp;
    orb.explode();
    expect(game.player.hp, hp);
  });

  test(
    'troca de cristais e checkpoints permanecem independentes da sequência',
    () async {
      final game = await boot();
      final arena = game.bridges!;
      final hp = game.player.hp;
      until(game, () => game.forCombat!.litCount == 1);
      expect(arena.activate(arena.crystals[2]), isTrue);
      expect(arena.checkpoint, 2);
      expect(game.player.hp, hp);
      expect(game.boss.codeShieldActive, isFalse);
      expect(game.forCombat!.repetitions, 3);
    },
  );

  test(
    'morte do boss cancela os orbes pendentes sem explosões tardias',
    () async {
      final game = await boot();
      until(game, () => game.forCombat!.litCount == 3);
      final orbs = game.forCombat!.orbs.toList();
      game.boss.takeDamage(LogicGuardian.maxHp);
      expect(game.forCombat!.state, ForOrbState.stopped);
      tick(game, 40);
      expect(orbs.every((orb) => orb.cancelled && !orb.exploded), isTrue);
      expect(game.world.children.whereType<ForEnergyOrb>(), isEmpty);
    },
  );

  test(
    'morte na última explosão encerra a sequência sem abrir uma nova fase',
    () async {
      final game = await boot();
      final combat = game.forCombat!;
      until(game, () => combat.litCount == 3);
      game.player.position.setValues(1030, 658);
      until(game, () => combat.explodedCount == 2);
      final last = combat.orbs.last;
      game.player.position.setValues(last.position.x, last.position.y + 34);
      game.player.hp = 1;
      until(game, () => game.player.isDefeated);
      expect(combat.state, ForOrbState.stopped);
      expect(combat.orbs, isEmpty);
      expect(game.boss.orbExhausted, isFalse);
    },
  );

  test('combate mantém ausência de painel e não ativa WHILE', () async {
    final game = await boot();
    game.boss.takeDamage(LogicGuardian.maxHp ~/ 2);
    for (var frame = 0; frame < 720; frame++) {
      game.update(1 / 60);
      expect(game.world.children.whereType<ForFireball>(), isEmpty);
      expect(game.world.children.whereType<WhileGroundWave>(), isEmpty);
      expect(game.boss.codeShieldActive, isFalse);
      expect(game.boss.position.x, 1200);
    }
    expect(
      game.camera.viewport.children.any(
        (component) => component.runtimeType.toString() == 'CodePanel',
      ),
      isFalse,
    );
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
    reason: 'estado esperado não alcançado: ${game.forCombat!.state}',
  );
}
