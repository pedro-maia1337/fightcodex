import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_boss.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_config.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_director.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/ink_orb.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/graph_search.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Flame.images.prefix = 'assets/');

  Future<void> pump(GrafosGame game, int frames) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<void> pumpUntil(
    GrafosGame game,
    bool Function() done, {
    int maxFrames = 60 * 60,
  }) async {
    for (var i = 0; i < maxFrames && !done(); i++) {
      await pump(game, 1);
    }
    expect(done(), isTrue, reason: 'stage ${game.director.stage}');
  }

  Future<GrafosGame> boot() async {
    final game = GrafosGame(random: math.Random(7));
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);
    return game;
  }

  /// Põe o player em cima da ilha [index] e deixa ele pousar.
  Future<void> landOn(GrafosGame game, int index) async {
    final island = game.islands[index];
    game.player.position.setValues(island.position.x, island.position.y - 20);
    await pump(game, 40);
  }

  test('the player lands on the main island', () async {
    final game = await boot();
    await pump(game, 60);
    expect(game.player.isOnGround, isTrue);
    expect(game.checkpointIsland, 0);
    expect(game.player.position.y, closeTo(game.islands.first.position.y, 0.5));
  });

  test('an orbiting island carries the player standing on it', () async {
    final game = await boot();
    await landOn(game, 1);
    expect(game.checkpointIsland, 1);
    final island = game.islands[1];
    final before = island.position.clone();
    final offset = game.player.position - island.position;
    await pump(game, 120);
    expect(island.position.distanceTo(before), greaterThan(5));
    expect(game.player.isOnGround, isTrue);
    final now = game.player.position - island.position;
    expect(now.x, closeTo(offset.x, 0.5));
    expect(now.y, closeTo(offset.y, 0.5));
  });

  test('the map freezes and the boss searches from his island', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(game.archipelago.isFrozen, isTrue);
    expect(director.kind, SearchKind.bfs);
    final target = director.target!;
    expect(
      game.archipelago.graph.distance(0, target),
      greaterThanOrEqualTo(cartographerMinTargetDistance),
    );
    expect(director.trace!.source, target);
    expect(director.trace!.foundGoal, isTrue);

    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    expect(director.hopBudget, game.archipelago.graph.distance(0, target));
    expect(game.presentation.path.length - 1, director.hopBudget);
  });

  test('reaching the boss along a shortest path exposes him', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final path = game.presentation.path.reversed.toList();
    for (final v in path.skip(1)) {
      await landOn(game, v);
    }
    expect(director.stage, CartographerStage.exposed);
    expect(director.hops, director.hopBudget);
    expect(game.boss.canBeHit, isTrue);

    final hp = director.hp;
    director.onSwordContact(game.boss);
    expect(director.hp, hp - cartographerSwingDamage);
  });

  test('hops made while the boss is still searching count', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(director.hops, 0);
    final budget = director.hopBudget;

    // Sai da ilha A antes da perseguição começar.
    final neighbor = game.archipelago.graph
        .neighbors(0)
        .firstWhere((v) => v != director.target);
    await landOn(game, neighbor);
    expect(director.hops, 1);
    expect(game.presentation.trail, [0, neighbor]);

    await pumpUntil(
      game,
      () =>
          director.stage != CartographerStage.search &&
          director.stage != CartographerStage.pathHold,
    );
    expect(director.hops, 1);
    expect(director.hopBudget, budget);
  });

  test('a path longer than the shortest lets the boss escape', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final target = director.target!;
    final others = [
      for (var i = 1; i < game.islands.length; i++)
        if (i != target) i,
    ];
    for (var hop = 0; hop < director.hopBudget; hop++) {
      await landOn(game, others[hop % 2]);
    }
    expect(director.stage, CartographerStage.escape);
    expect(game.boss.pose, CartographerPose.blinking);

    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(director.kind, SearchKind.dfs);
  });

  test('ink leaves his hand on the attack release frame', () async {
    final game = await boot();
    final boss = game.boss;
    Iterable<InkOrb> orbs() => game.world.children.whereType<InkOrb>();
    await pumpUntil(game, () => game.director.stage == CartographerStage.drift);
    await pumpUntil(game, () => boss.isAttacking);
    expect(orbs(), isEmpty);

    await pumpUntil(game, () => orbs().isNotEmpty, maxFrames: 60);
    expect(boss.isAttacking, isTrue);
    expect(orbs().first.position.distanceTo(boss.handPosition), lessThan(10));
  });

  test('every attack before the search throws its ink', () async {
    final game = await boot();
    final boss = game.boss;
    final seen = <InkOrb>{};
    var attacks = 0;
    var wasAttacking = false;
    await pumpUntil(game, () {
      if (boss.isAttacking && !wasAttacking) attacks++;
      wasAttacking = boss.isAttacking;
      seen.addAll(game.world.children.whereType<InkOrb>());
      return game.director.stage == CartographerStage.search;
    });
    expect(attacks, greaterThan(0));
    expect(seen.length, attacks);
  });

  test('the shield deflects the sword outside the exposed window', () async {
    final game = await boot();
    await pump(game, 10);
    final hp = game.director.hp;
    game.director.onSwordContact(game.boss);
    expect(game.director.hp, hp);
  });

  test('draining his life completes the phase', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    for (final v in game.presentation.path.reversed.skip(1)) {
      await landOn(game, v);
    }
    while (!director.isDefeated) {
      director.onSwordContact(game.boss);
    }
    expect(director.stage, CartographerStage.victory);
    expect(game.isCompleted, isTrue);
    expect(game.boss.pose, CartographerPose.defeated);
    expect(game.boss.collapsed, isFalse);

    // Ele cai até virar a pilha e fica no chão da ilha, que volta a girar.
    final island = game.islands[director.target!];
    await pumpUntil(game, () => game.boss.collapsed, maxFrames: 120);
    await pump(game, 120);
    expect(game.boss.position.x, closeTo(island.position.x, 0.5));
    expect(game.boss.position.y, closeTo(island.position.y, 0.5));

    // Caído, ele não vira quando o player passa para o outro lado.
    final facing = game.boss.facing;
    game.player.position.x = game.boss.position.x - facing * 120;
    await pump(game, 10);
    expect(game.boss.facing, facing);
  });
}
