import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/attacks/for_attack.dart';
import 'package:linked_list_first_phase/phases/logica/attacks/fury_attack.dart';
import 'package:linked_list_first_phase/phases/logica/attacks/if_else_attack.dart';
import 'package:linked_list_first_phase/phases/logica/attacks/while_attack.dart';
import 'package:linked_list_first_phase/phases/logica/boss/sentinel_acts.dart';
import 'package:linked_list_first_phase/phases/logica/boss/sentinel_config.dart';
import 'package:linked_list_first_phase/phases/logica/boss/sentinel_director.dart';
import 'package:linked_list_first_phase/phases/logica/code/code_programs.dart';
import 'package:linked_list_first_phase/phases/logica/logica_fx_config.dart';
import 'package:linked_list_first_phase/phases/logica/logica_game.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/phases/logica/world/bridge_arena.dart';
import 'package:linked_list_first_phase/phases/logica/world/flat_ground.dart';
import 'package:linked_list_first_phase/phases/logica/world/temple_platform.dart';
import 'package:linked_list_first_phase/shared/mobs/phase_mob.dart';

class _TestGame extends LogicaGame {
  _TestGame() : super(random: math.Random(7));

  int completions = 0;

  @override
  Future<void> onPhaseCompleted() async => completions++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Flame.images.prefix = 'assets/');

  Future<void> pump(LogicaGame game, int frames) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> pumpUntil(
    LogicaGame game,
    bool Function() done, {
    int maxFrames = 60 * 40,
  }) async {
    for (var i = 0; i < maxFrames && !done(); i++) {
      await pump(game, 1);
    }
    expect(done(), isTrue, reason: 'stage ${game.director.stage}');
  }

  Future<_TestGame> boot() async {
    final game = _TestGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);
    return game;
  }

  /// Põe o jogador em [at] (pés) e deixa ele pousar.
  Future<void> standAt(LogicaGame game, Vector2 at) async {
    game.player.position.setValues(at.x, at.y - 12);
    await pump(game, 30);
  }

  /// Pula a vinheta de abertura até o primeiro ataque.
  Future<void> enterFight(LogicaGame game) async {
    expect(game.director.started, isTrue);
    await pump(game, 50);
    game.director.skipCard();
    await pumpUntil(game, () => game.director.stage == SentinelStage.attack);
  }

  /// Um ponto firme na ponte [index] (a rota baixa nos bancos).
  Vector2 standOn(LogicaGame game, int index) {
    final bridge = game.arena.bridges[index];
    final surface = bridge.surfaces.last;
    if (surface is FlatGround) {
      return Vector2(LogicBridgeArena.centerX - 150, surface.position.y);
    }
    final platform = surface as TemplePlatform;
    return Vector2(platform.centerX, platform.position.y);
  }

  /// Avança até o ato [index] pelas teclas de debug (no fim do Ato I,
  /// conserta o bug do `=`).
  Future<void> goToAct(LogicaGame game, int index) async {
    final director = game.director;
    while (director.actIndex < index) {
      final from = director.actIndex;
      await pumpUntil(
        game,
        () =>
            director.stage == SentinelStage.attack ||
            director.stage == SentinelStage.recover,
      );
      director.skipAct();
      if (from == 0) {
        await pumpUntil(game, () => director.attack is EqualsBugAttack);
        await pump(game, 2);
        director.onSwordContact((director.attack! as EqualsBugAttack).rune);
      }
      await pumpUntil(game, () => director.actIndex > from);
      await pump(game, 40);
      director.skipCard();
      await pumpUntil(game, () => director.stage == SentinelStage.attack);
    }
  }

  test('a fase registra a conquista e já começa na arena', () async {
    final game = await boot();
    expect(game.definition, same(logicaPhase));
    expect(logicaPhase.achievementId, isNotNull);
    expect(game.player.position.x, LogicBridgeArena.spawnFor(1).x);
    // Não há travessia: nada de cristal para começar a luta.
    expect(game.arena.orangeCrystal.orange, isTrue);
    for (final bank in game.arena.banks) {
      expect(bank.platforms.every((p) => p.isSolid), isTrue);
    }
  });

  test(
    'a vinheta da Sentinela abre a fase e marca os pisos dos atos',
    () async {
      final game = await boot();
      final director = game.director;
      expect(director.stage, SentinelStage.cinematic);
      expect(director.started, isTrue);
      expect(game.player.controlsLocked, isTrue);
      expect(game.cinematicOverlay.title, sentinelName);
      expect(director.thresholds, [24 / 36, 12 / 36]);
      expect(director.hudHidden, isTrue);
      // O cartão só pula depois de um instante.
      expect(director.skipCard(), isFalse);
      // 0,6 s de cartão, mais o congelamento curto (hitStop) da abertura.
      await pump(game, 50);
      expect(director.skipCard(), isTrue);
      expect(game.player.controlsLocked, isFalse);
    },
  );

  test(
    'if/else: o Terminal mostra o código e o lado só acende depois da leitura',
    () async {
      final game = await boot();
      await enterFight(game);
      final attack = game.director.attack! as IfElseAttack;
      await pump(game, 2);
      final program = attack.program;
      expect(game.board.lines, program.lines);
      expect(game.board.memory[program.variable], '${program.value}');
      expect(game.world.children.whereType<SideDanger>(), isEmpty);
      await pump(game, (ifElseReadOnly * 60).ceil() + 2);
      final zones = game.world.children.whereType<SideDanger>().toList();
      expect(zones, hasLength(1));
      expect(zones.single.left, program.smashed == ArenaSide.left);
    },
  );

  test('if/else: quem fica no lado seguro ganha o contra-ataque', () async {
    final game = await boot();
    await enterFight(game);
    final attack = game.director.attack! as IfElseAttack;
    await pump(game, 2);
    final safe = attack.program.safe;
    await standAt(game, standOn(game, safe == ArenaSide.left ? 1 : 3));
    final hp = game.player.hp;
    await pumpUntil(game, () => game.director.stage == SentinelStage.exposed);
    expect(game.player.hp, hp);
  });

  test('if/else: o martelo acerta quem fica no lado esmagado', () async {
    final game = await boot();
    await enterFight(game);
    final attack = game.director.attack! as IfElseAttack;
    await pump(game, 2);
    final smashed = attack.program.smashed;
    await standAt(game, standOn(game, smashed == ArenaSide.left ? 0 : 4));
    final hp = game.player.hp;
    await pumpUntil(game, () => attack.done);
    expect(game.player.hp, hp - 1);
    expect(game.director.stage, isNot(SentinelStage.exposed));
  });

  test('if/else: a onda corre pelo chão e quem pula na hora escapa', () async {
    final game = await boot();
    await enterFight(game);
    final attack = game.director.attack! as IfElseAttack;
    await pump(game, 2);
    final smashed = attack.program.smashed;
    // Na beira do refúgio, fora da sombra do mirante (pula em linha reta).
    final refuge = game.arena.refuges[smashed == ArenaSide.left ? 0 : 1];
    final edgeX = refuge.position.x + refuge.size.x - 12;
    await standAt(game, Vector2(edgeX, refuge.position.y));
    final hp = game.player.hp;
    await pumpUntil(game, () => attack.impacted);
    // A onda ainda não chegou na ponta da arena: pula agora.
    expect(attack.wavesDone, isFalse);
    game.player.position.y -= ifElseJumpClearance + 40;
    await pump(game, 2);
    game.player.position.y -= ifElseJumpClearance + 40;
    await pumpUntil(game, () => attack.done);
    expect(game.player.hp, hp);
  });

  test(
    'golpear a runa do = encerra o Ato I sem esperar outro martelo',
    () async {
      final game = await boot();
      await enterFight(game);
      final director = game.director;
      director.skipAct();
      await pumpUntil(game, () => director.attack is EqualsBugAttack);
      await pump(game, 2);
      final bug = director.attack! as EqualsBugAttack;
      director.onSwordContact(bug.rune);
      var frames = 0;
      while (director.actIndex == 0) {
        await pump(game, 1);
        frames++;
      }
      expect(
        frames,
        lessThanOrEqualTo(((equalsBugFixedPause + 0.1) * 60).ceil()),
      );
      expect(bug.impacted, isFalse);
    },
  );

  test('a espada só fere na janela, com no máximo três golpes', () async {
    final game = await boot();
    await enterFight(game);
    final director = game.director;
    director.onSwordContact(game.boss);
    expect(director.hp, sentinelMaxHp);
    final attack = director.attack! as IfElseAttack;
    await pump(game, 2);
    await standAt(
      game,
      standOn(game, attack.program.safe == ArenaSide.left ? 1 : 3),
    );
    await pumpUntil(game, () => director.stage == SentinelStage.exposed);
    for (var i = 0; i < 4; i++) {
      director.onSwordContact(game.boss);
    }
    expect(director.hp, sentinelMaxHp - sentinelMaxHitsPerWindow);
  });

  test(
    'fim do Ato I: o bug do = explode os dois lados até a runa ser golpeada',
    () async {
      final game = await boot();
      await enterFight(game);
      final director = game.director;
      director.skipAct();
      expect(director.hp, sentinelActs.first.hpFloor);
      await pumpUntil(game, () => director.attack is EqualsBugAttack);
      await pump(game, 2);
      final bug = director.attack! as EqualsBugAttack;
      expect(game.board.lines.first, 'if (ponte = 2) {');
      // Sem golpear a runa: os dois lados explodem.
      await standAt(game, standOn(game, 0));
      final hp = game.player.hp;
      await pumpUntil(game, () => bug.done);
      expect(game.player.hp, hp - 1);
      expect(game.board.memory['ponte'], '2');
      expect(director.actIndex, 0);
      // O bug volta; agora com a runa.
      await pumpUntil(
        game,
        () => director.attack is EqualsBugAttack && director.attack != bug,
      );
      await pump(game, 2);
      final again = director.attack! as EqualsBugAttack;
      director.onSwordContact(again.rune);
      expect(again.fixed, isTrue);
      expect(game.board.lines.first, 'if (ponte == 2) {');
      await pumpUntil(game, () => director.actIndex == 1);
      expect(director.stage, SentinelStage.cinematic);
    },
  );

  test(
    'Ato II: as pontes ganham número e o for explode as pontes do laço',
    () async {
      final game = await boot();
      await enterFight(game);
      await goToAct(game, 1);
      final attack = game.director.attack! as ForAttack;
      await pump(game, 2);
      expect(game.arena.numbers.every((n) => n.shown), isTrue);
      // O primeiro for do Ato II é o contado: for (i = 0; i < n; i++).
      expect(attack.program.variant, ForVariant.counted);
      expect(game.board.memory['n'], '${attack.program.n}');
      final safe = attack.program.safe.last;
      await standAt(game, standOn(game, safe));
      final hp = game.player.hp;
      await pumpUntil(game, () => game.director.stage == SentinelStage.exposed);
      expect(game.player.hp, hp);
    },
  );

  test('Ato II: ficar numa ponte do laço custa uma vida', () async {
    final game = await boot();
    await enterFight(game);
    await goToAct(game, 1);
    final attack = game.director.attack! as ForAttack;
    await pump(game, 2);
    await standAt(game, standOn(game, attack.program.indices.first));
    final hp = game.player.hp;
    await pumpUntil(game, () => attack.done);
    expect(game.player.hp, lessThan(hp));
  });

  test(
    'Ato III: golpear o cristal laranja quebra o while (cristal_laranja)',
    () async {
      final game = await boot();
      await enterFight(game);
      await goToAct(game, 2);
      final director = game.director;
      expect(director.attack, isA<WhileCrystalAttack>());
      await pump(game, 2);
      expect(game.boss.shielded, isTrue);
      expect(game.arena.orangeActive, isTrue);
      director.onSwordContact(game.boss);
      expect(director.hp, sentinelActs[1].hpFloor);
      director.onSwordContact(game.arena.orangeCrystal);
      expect(game.arena.orangeActive, isFalse);
      await pumpUntil(game, () => director.stage == SentinelStage.exposed);
      expect(game.board.memory['cristal_laranja'], 'false');
    },
  );

  test(
    'Ato III: três golpes na runa x = x + 1 terminam o laço infinito',
    () async {
      final game = await boot();
      await enterFight(game);
      await goToAct(game, 2);
      final director = game.director;
      director.debugNextAttack(SentinelAttack.whileCounter);
      director.onSwordContact(game.arena.orangeCrystal);
      await pumpUntil(game, () => director.attack is WhileCounterAttack);
      await pump(game, 2);
      final attack = director.attack! as WhileCounterAttack;
      expect(game.board.glitch, isTrue);
      for (var x = 1; x <= whileCounterLimit; x++) {
        director.onSwordContact(attack.loop.rune!);
        expect(game.board.memory['x'], '$x');
        await pump(game, 30);
      }
      await pumpUntil(game, () => director.stage == SentinelStage.exposed);
      expect(game.board.glitch, isFalse);
    },
  );

  test(
    'Ato III: a runa x = x + 1 sempre aparece dentro da tela',
    () async {
      final game = await boot();
      await enterFight(game);
      await goToAct(game, 2);
      final director = game.director;
      director.debugNextAttack(SentinelAttack.whileCounter);
      director.onSwordContact(game.arena.orangeCrystal);
      await pumpUntil(game, () => director.attack is WhileCounterAttack);
      final attack = director.attack! as WhileCounterAttack;
      // O jogador nas pontas da arena: a tomada aberta não o acompanha até
      // lá, e a runa não pode nascer fora do quadro.
      for (final x in [60.0, LogicBridgeArena.width - 60, 60.0]) {
        game.player.position.x = x;
        await pump(game, 90);
        final rune = attack.loop.rune!;
        final view = game.camera.visibleWorldRect;
        expect(
          view.contains(rune.position.toOffset()),
          isTrue,
          reason: 'runa em ${rune.position} fora de $view',
        );
        if (attack.loop.solved) break;
        director.onSwordContact(rune);
        await pump(game, 60);
      }
    },
  );

  test('Ato III com pouca vida: a fúria junta os três ataques', () async {
    final game = await boot();
    await enterFight(game);
    await goToAct(game, 2);
    final director = game.director;
    director.hp = sentinelFuryHp;
    director.onSwordContact(game.arena.orangeCrystal);
    await pumpUntil(game, () => director.attack is FuryAttack);
    await pump(game, 80);
    expect(game.boss.shielded, isTrue);
    expect(game.board.memory, contains('x'));
  });

  test('a vida zerada no Ato III conclui a fase uma vez', () async {
    final game = await boot();
    await enterFight(game);
    await goToAct(game, 2);
    game.director.debugDamage(sentinelMaxHp);
    expect(game.director.stage, SentinelStage.victory);
    await pump(game, 60 * 5);
    expect(game.completions, 1);
    expect(game.isCompleted, isTrue);
    expect(game.player.controlsLocked, isFalse);
  });

  test('perder toda a vida abre a janela de derrota; recomeçar volta ao Ato I', () async {
    final game = await boot();
    await enterFight(game);
    await goToAct(game, 1);
    final director = game.director;
    game.player.hp = 1;
    director.hurtPlayer(1, 'teste', 1);
    expect(director.stage, SentinelStage.defeated);
    await pumpUntil(game, () => game.derrotaPendente.value);
    await pump(game, 120);
    expect(director.stage, SentinelStage.defeated, reason: 'espera a escolha do jogador');
    game.recomecarFase();
    await pumpUntil(game, () => director.stage == SentinelStage.cinematic);
    expect(director.actIndex, 0);
    expect(director.hp, sentinelMaxHp);
    expect(game.player.hp, game.player.maxHp);
    expect(game.player.position.x, LogicBridgeArena.spawnFor(1).x);
  });

  test(
    'cair das pontes custa uma vida e volta ao último ponto firme',
    () async {
      final game = await boot();
      await enterFight(game);
      final hp = game.player.hp;
      game.player.position.setValues(1700, logicArenaHeight + 200);
      await pump(game, 2);
      expect(game.player.hp, hp - 1);
      expect(
        game.player.position.x,
        LogicBridgeArena.spawnFor(game.checkpoint).x,
      );
    },
  );

  test(
    'morrer para um mob (dano fora do diretor) recomeça a luta em vez de travar',
    () async {
      final game = await boot();
      await enterFight(game);
      final director = game.director;
      expect(director.stage, SentinelStage.attack);
      // O mob bate direto no Player, sem passar pelo diretor.
      game.player.hp = 1;
      game.player.takeCombatDamage(1, reason: kBugSintaxeSpec.displayName);
      await pump(game, 2);
      expect(director.stage, SentinelStage.defeated);
      await pumpUntil(game, () => game.derrotaPendente.value);
      game.recomecarFase();
      await pumpUntil(game, () => director.stage == SentinelStage.cinematic);
      expect(director.actIndex, 0);
      expect(game.player.hp, game.player.maxHp);
    },
  );

  test('um ataque cancelado por dentro não deixa a Sentinela parada', () async {
    final game = await boot();
    await enterFight(game);
    final director = game.director;
    director.attack!.cancel();
    await pump(game, 2);
    expect(director.stage, SentinelStage.recover);
    await pumpUntil(game, () => director.stage == SentinelStage.attack);
    expect(director.attack, isNotNull);
    expect(director.attack!.done, isFalse);
  });

  test(
    'as plataformas laterais são firmes, ficam nas pontas e entram nas explosões',
    () async {
      final game = await boot();
      final arena = game.arena;
      expect(arena.leftSide, hasLength(2));
      expect(arena.rightSide, hasLength(2));
      for (final side in arena.sidePlatforms) {
        // Nas pontas da arena, fora dos refúgios e nunca acima deles.
        final left = side.position.x;
        final right = left + side.size.x;
        expect(
          right <= arena.refuges[0].position.x ||
              left >= arena.refuges[1].position.x + arena.refuges[1].size.x,
          isTrue,
        );
        expect(left, greaterThanOrEqualTo(LogicBridgeArena.fightLeft));
        expect(right, lessThanOrEqualTo(LogicBridgeArena.fightRight));
        // Pisável e reconhecida pelos ataques.
        expect(arena.floorsAt(side.centerX), contains(side.position.y));
        expect(arena.surfaceYAt(side.centerX), side.position.y);
        final bridge = arena.bridges[arena.bridgeAt(side.centerX)!];
        expect(bridge.surfaces, contains(side));
        // Quem fica nela é pego pela explosão do for.
        final body = Rect.fromLTWH(
          side.centerX - 16,
          side.position.y - 74,
          32,
          74,
        );
        expect(bridge.blastArea.overlaps(body), isTrue);
      }
      // Nenhuma plataforma lateral fica em cima de outra.
      for (final group in [arena.leftSide, arena.rightSide]) {
        final a = group[0];
        final b = group[1];
        final overlapX =
            a.position.x < b.position.x + b.size.x &&
            b.position.x < a.position.x + a.size.x;
        expect(overlapX, isFalse);
      }
      for (final side in arena.leftSide) {
        expect(arena.refugeOf(side), 1);
      }
      for (final side in arena.rightSide) {
        expect(arena.refugeOf(side), 2);
      }

      // Pousa na ponte suspensa da ponta esquerda.
      final high = arena.leftSide.first;
      await standAt(game, Vector2(high.centerX, high.position.y));
      expect(game.player.position.y, closeTo(high.position.y, 2));
    },
  );

  group('plataforma da Sentinela', () {
    /// Chega no repouso dela (contra-ataque) ficando no lado seguro.
    Future<void> reachExposed(LogicaGame game) async {
      await enterFight(game);
      final attack = game.director.attack! as IfElseAttack;
      await pump(game, 2);
      final safe = attack.program.safe;
      await standAt(game, standOn(game, safe == ArenaSide.left ? 1 : 3));
      await pumpUntil(game, () => game.director.stage == SentinelStage.exposed);
    }

    const floorLeft =
        LogicBridgeArena.centerX - LogicBridgeArena.centerWidth / 2;
    const floorRight =
        LogicBridgeArena.centerX + LogicBridgeArena.centerWidth / 2;

    /// Pousa o jogador no chão dela, em [x].
    Future<void> dropOnFloor(LogicaGame game, double x) async {
      game.player.position.setValues(x, logicFloorTop - 12);
      await pump(game, 4);
    }

    test('fora do repouso o jogador também pode pisar no chão dela', () async {
      final game = await boot();
      await enterFight(game);
      expect(game.director.stage, SentinelStage.attack);
      await dropOnFloor(game, floorLeft + 60);
      await pump(game, 30);
      expect(game.director.playerOnBossFloor, isTrue);
      expect(game.player.isLaunched, isFalse);
    });

    test('no repouso o jogador pode ficar no chão dela', () async {
      final game = await boot();
      await reachExposed(game);
      await dropOnFloor(game, LogicBridgeArena.centerX - 120);
      await pump(game, 20);
      expect(game.director.stage, SentinelStage.exposed);
      expect(game.director.playerOnBossFloor, isTrue);
      expect(game.player.isLaunched, isFalse);
    });

    test(
      'quando o repouso acaba a repulsão expulsa o jogador sem dano',
      () async {
        final game = await boot();
        await reachExposed(game);
        await dropOnFloor(game, floorRight - 60);
        expect(game.director.playerOnBossFloor, isTrue);
        final hp = game.player.hp;
        await pumpUntil(game, () => game.director.stage == SentinelStage.repel);
        await pumpUntil(game, () => game.player.isLaunched, maxFrames: 120);
        await pumpUntil(game, () => game.player.isOnGround, maxFrames: 120);
        expect(game.director.playerOnBossFloor, isFalse);
        expect(game.player.position.x, greaterThan(floorRight));
        expect(game.player.hp, hp);
      },
    );

    test('as pontes empilhadas têm bastante espaço entre si', () async {
      final game = await boot();
      for (final bank in game.arena.banks) {
        final upper = bank.platforms.first;
        final lower = bank.platforms.last;
        expect(lower.position.y - upper.position.y, greaterThanOrEqualTo(200));
        // A rota alta continua a um pulo do chão.
        expect(logicFloorTop - upper.position.y, lessThan(145));
      }
    });

    test('nenhuma runa aparece no chão dela', () async {
      for (final (x, _) in runeSpots) {
        expect(x < floorLeft || x > floorRight, isTrue, reason: 'runa em x=$x');
      }
      final game = await boot();
      await enterFight(game);
      await goToAct(game, 0);
      game.director.skipAct();
      await pumpUntil(game, () => game.director.attack is EqualsBugAttack);
      await pump(game, 2);
      final rune = (game.director.attack! as EqualsBugAttack).rune;
      expect(
        rune.position.x < floorLeft || rune.position.x > floorRight,
        isTrue,
      );
    });

    test('o for sempre deixa uma ponte segura fora do chão dela', () {
      final random = math.Random(3);
      for (var i = 0; i < 300; i++) {
        final program = ForProgram.random(random);
        expect(program.safe.where((b) => b != 2), isNotEmpty);
      }
    });
  });
}
