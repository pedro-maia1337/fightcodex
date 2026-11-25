import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_game.dart';
import 'package:linked_list_first_phase/phases/binary_tree/fury/fury_director.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_director.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_game.dart';
import 'package:linked_list_first_phase/phases/grafos/world/graph_island.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/logica/logica_game.dart';
import 'package:linked_list_first_phase/phases/logica/world/bridge_arena.dart';
import 'package:linked_list_first_phase/shared/mobs/phase_mob.dart';
import 'package:linked_list_first_phase/shared/player/player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Flame.images.prefix = 'assets/');

  test('all 4 mob specs load their spritesheets and shared FX cleanly', () async {
    for (final spec in [
      kNoCorrompidoSpec,
      kFolhaOrfaSpec,
      kVerticeIsoladoSpec,
      kBugSintaxeSpec,
    ]) {
      if (spec.hasIdleSheet) {
        final idle = await Flame.images.load('${spec.assetDir}idle_east.png');
        expect(idle.width, 1024);
        expect(idle.height, 256);
      }
      final run = await Flame.images.load('${spec.assetDir}run_east.png');
      final attack = await Flame.images.load('${spec.assetDir}attack_east.png');
      final hurt = await Flame.images.load('${spec.assetDir}hurt_east.png');
      final death = await Flame.images.load('${spec.assetDir}death_east.png');
      expect(run.width, 1536);
      expect(attack.width, 1536);
      expect(hurt.width, 768);
      expect(death.width, 1536);
    }

    final spawnFx = await Flame.images.load(kMobSpawnEffectPath);
    final deathFx = await Flame.images.load(kMobDeathBurstEffectPath);
    expect(spawnFx.width, 1536);
    expect(deathFx.width, 1536);
  });

  test('each phase registers its secondary mob spawner (linked_list has none)', () async {
    final logica = LogicaGame();
    logica.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await logica.load();
    // ignore: invalid_use_of_internal_member
    logica.mount();
    await logica.ready();
    expect(logica.mobSpawner.spec.id, 'bug_sintaxe');

    final linked = VagoneiroArenaGame();
    linked.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await linked.load();
    // ignore: invalid_use_of_internal_member
    linked.mount();
    await linked.ready();
    // A fase da lista encadeada não tem mais mobs secundários.
    expect(linked.children.whereType<PhaseMobSpawner>(), isEmpty);

    final tree = BinaryTreeGame();
    tree.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await tree.load();
    // ignore: invalid_use_of_internal_member
    tree.mount();
    await tree.ready();
    expect(tree.mobSpawner.spec.id, 'folha_orfa');

    final grafos = GrafosGame();
    grafos.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await grafos.load();
    // ignore: invalid_use_of_internal_member
    grafos.mount();
    await grafos.ready();
    expect(grafos.mobSpawner.spec.id, 'vertice_isolado');
  });

  test('PhaseMob spawns, patrols, takes sword damage, and dies', () async {
    final game = LogicaGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();

    final mob = PhaseMob(
      spec: kBugSintaxeSpec,
      player: game.player,
      position: Vector2(game.player.position.x + 200, game.player.position.y),
      minX: game.player.position.x - 100,
      maxX: game.player.position.x + 300,
    );
    await game.world.add(mob);
    game.update(1 / 60);

    // Surge parado (intro de spawn) e só depois começa a se mover.
    final startX = mob.position.x;
    expect(mob.isSpawning, isTrue);
    for (var i = 0; i < 15; i++) {
      game.update(1 / 60);
    }
    expect(mob.position.x, closeTo(startX, 1e-3));
    for (var i = 0; i < 40; i++) {
      game.update(1 / 60);
    }
    expect(mob.isSpawning, isFalse);
    expect(mob.position.x, isNot(closeTo(startX, 1e-3)));

    final initialHp = mob.hp;
    expect(game.mobSpawner.handleSwordContact(mob), isTrue);
    expect(mob.hp, lessThan(initialHp));

    while (!mob.isDead) {
      mob.takeDamage(1, fromX: game.player.position.x);
    }
    expect(mob.state, MobState.death);
  });

  test('mob strike area ends at the tip of the attack art (no hits from afar)', () async {
    final game = LogicaGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();

    final player = game.player;
    final reach = kBugSintaxeSpec.worldReach;
    final mob = PhaseMob(
      spec: kBugSintaxeSpec,
      player: player,
      position: Vector2(player.position.x - 200, player.position.y),
      minX: player.position.x - 200,
      maxX: player.position.x - 200,
    );
    await game.world.add(mob);
    game.update(1 / 60);

    // Virado para a direita: o golpe vai do quadril até a ponta da arte.
    final strike = mob.strikeRect;
    expect(strike.left, greaterThanOrEqualTo(mob.position.x));
    expect(strike.right, closeTo(mob.position.x + reach, 1e-6));
    // Altura limitada ao corpo do mob: pular por cima escapa do golpe.
    expect(strike.bottom, mob.position.y);
    expect(mob.position.y - strike.top, lessThan(80));
    // A 200 px o golpe nunca chega no jogador.
    expect(strike.right, lessThan(player.position.x - 17));
  });

  test('logica mobs never spawn on the Sentinel floor', () async {
    final game = LogicaGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();

    const centerLeft = LogicBridgeArena.centerX - LogicBridgeArena.centerWidth / 2;
    const centerRight = LogicBridgeArena.centerX + LogicBridgeArena.centerWidth / 2;
    for (var attempt = 0; attempt < 12; attempt++) {
      final point = game.mobSpawner.spawnProvider(attempt);
      expect(point, isNotNull);
      final x = point!.position.x;
      expect(x < centerLeft || x > centerRight, isTrue, reason: 'x=$x');
      expect(point.minX < centerLeft || point.minX > centerRight, isTrue);
      expect(point.maxX < centerLeft || point.maxX > centerRight, isTrue);
    }
  });

  Future<GrafosGame> bootGrafos() async {
    final game = GrafosGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    return game;
  }

  test('vertice isolado reach follows the attack art frame by frame', () {
    const spec = kVerticeIsoladoSpec;
    // attack_east.png: o quadro 2 chega a +76 px e o 3 a +110 px da arte.
    expect(spec.earlyStrikeReach, lessThanOrEqualTo(76));
    expect(spec.strikeReach, lessThanOrEqualTo(110));
    expect(spec.earlyWorldReach, lessThan(spec.worldReach));
    expect(spec.worldReach, closeTo(spec.strikeReach * spec.displayScale, 1e-9));
  });

  test('grafos mobs ride their orbiting island and dissolve when it collapses',
      () async {
    final game = await bootGrafos();
    final island = game.islands[3];
    final half = island.size.x / 2;
    final mob = PhaseMob(
      spec: kVerticeIsoladoSpec,
      player: game.player,
      position: Vector2(island.position.x, island.position.y - 46),
      minX: island.position.x - half,
      maxX: island.position.x + half,
      platform: island,
    );
    await game.world.add(mob);
    game.update(1 / 60);

    final offset = mob.position.x - island.position.x;
    island.position.add(Vector2(120, -40));
    game.update(1 / 60);
    expect(mob.position.x - island.position.x, closeTo(offset, 4));
    expect(mob.minX, closeTo(island.position.x - half, 1e-6));
    expect(mob.maxX, closeTo(island.position.x + half, 1e-6));
    expect(mob.groundY, island.position.y);

    island.collapse(2);
    game.update(1 / 60);
    expect(mob.isDead, isTrue);
  });

  test('grafos mobs spawn on another solid island, away from the player',
      () async {
    final game = await bootGrafos();
    for (var attempt = 0; attempt < 10; attempt++) {
      final point = game.mobSpawner.spawnProvider(attempt);
      expect(point, isNotNull);
      final island = point!.platform! as GraphIsland;
      expect(island.isSolid, isTrue);
      expect(island.index, isNot(game.archipelago.standingIsland));
      // Patrulha presa à ilha (com pouca folga nas bordas).
      expect(point.maxX - point.minX, lessThan(island.size.x + 60));
      expect(point.position.y, lessThan(island.position.y));
    }
  });

  test('a mob draining the player life restarts the grafos fight', () async {
    final game = await bootGrafos();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    game.player.hp = 1;
    game.player.takeCombatDamage(1, reason: 'mob');
    expect(game.player.isDefeated, isTrue);
    game.update(1 / 60);
    expect(game.director.stage, CartographerStage.defeated);
  });

  Future<BinaryTreeGame> bootTree() async {
    final game = BinaryTreeGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    return game;
  }

  test('folha orfa reach follows the attack art frame by frame', () {
    const spec = kFolhaOrfaSpec;
    // attack_east.png: o quadro 2 chega a +28 px e o 3 a +46 px da arte.
    expect(spec.earlyStrikeReach, lessThanOrEqualTo(28));
    expect(spec.strikeReach, lessThanOrEqualTo(46));
    expect(spec.earlyWorldReach, lessThan(spec.worldReach));
  });

  test('a chasing folha orfa stops before touching the player', () async {
    final game = await bootTree();
    final player = game.player;
    final floor = game.floorPlatform;
    player.position.setValues(floor.position.x + floor.size.x / 2, floor.platformTopY);
    final mob = PhaseMob(
      spec: kFolhaOrfaSpec,
      player: player,
      position: Vector2(player.position.x - 200, floor.platformTopY),
      minX: floor.position.x,
      maxX: floor.position.x + floor.size.x,
    );
    await game.world.add(mob);
    for (var i = 0; i < 240; i++) {
      player.position.y = floor.platformTopY;
      game.update(1 / 60);
    }
    // Chegou perto (perseguiu de verdade), mas sem entrar no jogador.
    expect(mob.position.x, greaterThan(player.position.x - 80));
    final bodyEdge = mob.position.x + mob.bodyRect.width / 2;
    // Corpo do jogador: 17 px de meia largura na escala 0.8, proporcional.
    final playerHalf = 17 / 0.8 * player.displayScale;
    expect(bodyEdge, lessThan(player.position.x - playerHalf));
  });

  test('binary tree mobs spawn away from the player and from each other',
      () async {
    final game = await bootTree();
    final floor = game.floorPlatform;
    for (final ratio in [0.1, 0.5, 0.9]) {
      game.player.position.x = floor.position.x + floor.size.x * ratio;
      for (var attempt = 0; attempt < 6; attempt++) {
        final point = game.mobSpawner.spawnProvider(attempt)!;
        expect((point.position.x - game.player.position.x).abs(), greaterThanOrEqualTo(240));
        expect(point.position.x, inInclusiveRange(point.minX, point.maxX));
        expect(point.position.y, floor.platformTopY);
      }
    }
  });

  test('a mob draining the player life restarts the binary tree fight', () async {
    final game = await bootTree();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    game.player.hp = 1;
    game.player.takeCombatDamage(1, reason: 'mob');
    expect(game.player.isDefeated, isTrue);
    game.update(1 / 60);
    expect(game.fury.stage, FuryStage.defeated);
  });

  /// Árvore em plena luta, sem raízes nem spawner (só o mob do teste).
  Future<BinaryTreeGame> bootTreeFight() async {
    final game = await bootTree();
    game.update(0);
    for (var i = 0; i < 900 && game.fury.stage != FuryStage.playing; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
    game.strikeDirector
      ..postpone(600)
      ..debugDisableGuard = true;
    game.mobSpawner.removeFromParent();
    return game;
  }

  Future<void> pumpGame(BinaryTreeGame game, int frames) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('a mob touching the player mid-swing does not cancel the swing',
      () async {
    final game = await bootTreeFight();
    final player = game.player;
    final floor = game.floorPlatform;
    final cx = floor.position.x + floor.size.x / 2;
    player.position.setValues(cx, floor.platformTopY);
    await pumpGame(game, 20);
    final mob = PhaseMob(
      spec: kFolhaOrfaSpec,
      player: player,
      position: Vector2(cx + 200, floor.platformTopY),
      minX: cx - 400,
      maxX: cx + 400,
    );
    await game.world.add(mob);
    await pumpGame(game, 35);

    // O jogador golpeia e o mob encosta nele durante a preparação.
    expect(player.requestAttack(), isTrue);
    mob.position.x = cx + 12;
    final hp0 = mob.hp;
    final playerHp0 = player.hp;
    await pumpGame(game, 20);
    expect(mob.hp, lessThan(hp0), reason: 'o golpe não pode atravessar o mob');
    expect(player.hp, playerHp0);
  });

  test('a mob inside the player slides out instead of being walked through',
      () async {
    final game = await bootTreeFight();
    final player = game.player;
    final floor = game.floorPlatform;
    final cx = floor.position.x + floor.size.x / 2;
    player.position.setValues(cx, floor.platformTopY);
    await pumpGame(game, 20);
    final mob = PhaseMob(
      spec: kFolhaOrfaSpec,
      player: player,
      position: Vector2(cx + 300, floor.platformTopY),
      minX: cx - 400,
      maxX: cx + 400,
    );
    await game.world.add(mob);
    await pumpGame(game, 35);

    // O jogador "atravessou" o mob: agora ele está dentro, um pouco à frente.
    // O jogador fica parado no lugar (o empurrão do contato não conta).
    mob.position.x = cx + 6;
    for (var i = 0; i < 20; i++) {
      player.position.setValues(cx, floor.platformTopY);
      await pumpGame(game, 1);
    }
    player.position.setValues(cx, floor.platformTopY);
    final gap = (mob.position.x - player.position.x).abs();
    expect(gap, greaterThanOrEqualTo(mob.bodyRect.width / 2 + 10 - 0.5));
    expect(mob.position.x, greaterThan(player.position.x), reason: 'sai pelo lado em que estava');
  });

  /// Vira o jogador para [dir] (um toque na seta) sem tirá-lo do lugar.
  Future<void> faceTowards(
    void Function(Set<LogicalKeyboardKey>) setKeys,
    Future<void> Function(int) pump,
    Player player,
    double dir,
  ) async {
    final x = player.position.x;
    setKeys({dir > 0 ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft});
    await pump(1);
    setKeys({});
    await pump(1);
    player.position.x = x;
  }

  test('the sword hits tree mobs facing either way, across the whole floor',
      () async {
    final game = await bootTreeFight();
    final player = game.player;
    final floor = game.floorPlatform;
    Future<void> pump(int n) => pumpGame(game, n);
    for (final dir in [1.0, -1.0]) {
      for (final ratio in [0.15, 0.5, 0.85]) {
        final x = floor.position.x + floor.size.x * ratio;
        player
          ..hp = player.maxHp
          ..position.setValues(x, floor.platformTopY);
        await pump(20);
        final mobX = x + dir * 70;
        final mob = PhaseMob(
          spec: kFolhaOrfaSpec,
          player: player,
          position: Vector2(mobX, floor.platformTopY),
          minX: mobX,
          maxX: mobX,
        );
        await game.world.add(mob);
        await pump(32);
        await faceTowards(game.debugSetPressedKeysForTest, pump, player, dir);
        mob.position.x = mobX;
        final hp0 = mob.hp;
        expect(player.requestAttack(), isTrue);
        await pump(20);
        expect(mob.hp, hp0 - 1, reason: 'dir=$dir x=${x.toStringAsFixed(0)}');
        mob.removeFromParent();
        await pump(30);
      }
    }
  });

  test('the sword hits grafos mobs facing either way', () async {
    final game = await bootGrafos();
    Future<void> pump(int n) async {
      for (var i = 0; i < n; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
    }

    game.mobSpawner.removeFromParent();
    final player = game.player;
    final island = game.islands[0];
    for (final dir in [1.0, -1.0]) {
      player
        ..hp = player.maxHp
        ..position.setValues(island.position.x, island.position.y - 2);
      await pump(20);
      final mobX = island.position.x + dir * 70;
      final mob = PhaseMob(
        spec: kVerticeIsoladoSpec,
        player: player,
        position: Vector2(mobX, island.position.y - 30),
        minX: mobX,
        maxX: mobX,
      );
      await game.world.add(mob);
      await pump(32);
      await faceTowards(game.debugSetPressedKeysForTest, pump, player, dir);
      mob.position.x = mobX;
      final hp0 = mob.hp;
      expect(player.requestAttack(), isTrue);
      await pump(20);
      expect(mob.hp, hp0 - 1, reason: 'dir=$dir');
      mob.removeFromParent();
      await pump(30);
    }
  });

  test('one swing damages a mob only once', () async {
    final game = await bootTreeFight();
    final player = game.player;
    final floor = game.floorPlatform;
    final x = floor.position.x + floor.size.x / 2;
    player.position.setValues(x, floor.platformTopY);
    await pumpGame(game, 20);
    final mob = PhaseMob(
      spec: kFolhaOrfaSpec,
      player: player,
      position: Vector2(x + 70, floor.platformTopY),
      minX: x + 70,
      maxX: x + 70,
    );
    await game.world.add(mob);
    await pumpGame(game, 32);
    await faceTowards(game.debugSetPressedKeysForTest, (n) => pumpGame(game, n), player, 1);
    final hp0 = mob.hp;
    expect(player.requestAttack(), isTrue);
    // A colisão do Flame também avisa: mesmo assim é um dano só.
    await pumpGame(game, 4);
    expect(game.mobSpawner.handleSwordContact(mob), isTrue);
    await pumpGame(game, 16);
    expect(mob.hp, hp0 - 1);
  });
}
