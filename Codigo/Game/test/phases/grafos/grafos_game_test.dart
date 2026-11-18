import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_acts.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_boss.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_config.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_director.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_strikes.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/ink_orb.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/archipelago_graph.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/graph_search.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_game.dart';
import 'package:linked_list_first_phase/phases/grafos/hazards/storm_bolt.dart';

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

  /// Sobe a fase. Sem [strikes], o mapa fixado vai direto para a busca
  /// (os golpes têm testes próprios).
  Future<GrafosGame> boot({bool strikes = false}) async {
    final game = GrafosGame(random: math.Random(7));
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.director.strikesEnabled = strikes;
    game.update(0);
    return game;
  }

  /// Põe o player em cima da ilha [index] e deixa ele pousar.
  Future<void> landOn(GrafosGame game, int index) async {
    final island = game.islands[index];
    game.player.position.setValues(island.position.x, island.position.y - 20);
    await pump(game, 40);
  }

  /// Leva a luta até o ato [index] (pela tecla de debug) e espera a deriva.
  Future<void> goToAct(GrafosGame game, int index) async {
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    while (director.actIndex < index) {
      final from = director.actIndex;
      director.skipAct();
      await pumpUntil(game, () => director.actIndex > from);
      await pumpUntil(game, () => director.stage == CartographerStage.drift);
    }
  }

  /// Anda pelo caminho [path] (o primeiro vértice é onde o player está).
  Future<void> walk(GrafosGame game, List<int> path) async {
    for (final v in path.skip(1)) {
      await landOn(game, v);
    }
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

  test('the fight opens with the act I card and marks the act floors', () async {
    final game = await boot();
    final director = game.director;
    expect(director.stage, CartographerStage.cinematic);
    expect(director.actIndex, 0);
    expect(game.cinematicOverlay.isActive, isTrue);
    expect(game.cinematicOverlay.title, cartographerName);
    expect(game.hud.hidden(), isTrue);
    expect(director.thresholds, [
      for (final a in cartographerActs)
        if (a.hpFloor > 0) a.hpFloor / cartographerMaxHp,
    ]);

    await pumpUntil(
      game,
      () => game.cinematicOverlay.title == cartographerActs[0].label,
    );
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    expect(game.cinematicOverlay.isActive, isFalse);
    expect(game.hud.hidden(), isFalse);
    expect(game.archipelago.wind, isNull);
  });

  test('the map freezes and the BFS runs from the player to him', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(game.archipelago.isFrozen, isTrue);
    expect(director.kind, SearchKind.bfs);
    final target = director.target!;
    expect(director.trace!.source, 0);
    expect(director.trace!.foundGoal, isTrue);
    expect(
      game.archipelago.graph.distance(0, target),
      greaterThanOrEqualTo(cartographerMinTargetDistance),
    );
    expect(director.route.first, 0);
    expect(director.route.last, target);

    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    expect(director.hopBudget, game.archipelago.graph.distance(0, target));
    expect(director.route.length - 1, director.hopBudget);
    expect(game.presentation.path, director.route);
  });

  test('reaching the boss along a shortest path exposes him', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await walk(game, director.route);
    expect(director.stage, CartographerStage.exposed);
    expect(director.hops, director.hopBudget);
    expect(game.boss.canBeHit, isTrue);

    final hp = director.hp;
    director.onSwordContact(game.boss);
    expect(director.hp, lessThan(hp));
  });

  test('a fast route makes the first hit critical', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await walk(game, director.route);
    expect(director.critical, isTrue);
    expect(game.boss.critical, isTrue);
    final hp = director.hp;
    director.onSwordContact(game.boss);
    expect(director.hp, hp - cartographerSwingDamage * criticalMultiplier);
    expect(director.critical, isFalse);
    director.onSwordContact(game.boss);
    expect(
      director.hp,
      hp - cartographerSwingDamage * (criticalMultiplier + 1),
    );
  });

  test('moving during the search is free: hops count from the chase', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    final neighbor = game.archipelago.graph
        .neighbors(0)
        .firstWhere((v) => v != director.target);
    await landOn(game, neighbor);
    expect(director.hops, 0);
    expect(director.stage, CartographerStage.search);

    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    expect(director.hops, 0);
    expect(game.presentation.trail, [neighbor]);
    expect(
      director.hopBudget,
      game.archipelago.graph.distance(neighbor, director.target!),
    );
    // O caminho dourado é refeito de onde o player está.
    expect(game.presentation.path.first, neighbor);
    expect(game.presentation.path.last, director.target);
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
    // O erro é explicado: o caminho certo fica na tela.
    expect(game.presentation.lesson, isNotEmpty);
    expect(game.presentation.lesson.last, target);
    await pumpUntil(game, () => game.boss.pose == CartographerPose.blinking);

    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(director.round, 1);
    expect(director.actIndex, 0);
    expect(director.kind, SearchKind.bfs);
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

  test('the degree stain falls on the island with the most edges', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stains.isNotEmpty);
    final stain = director.stains.first;
    final graph = game.archipelago.graph;
    final maxDegree = [
      for (var v = 0; v < graph.vertexCount; v++) graph.degree(v),
    ].reduce(math.max);
    expect(stain.degree, maxDegree);
    expect(game.presentation.stained, stain.island.index);

    // De pé nela quando a chuva cai, o player leva dano.
    await landOn(game, stain.island.index);
    final hp = game.player.hp;
    await pumpUntil(game, () => stain.isRaining || stain.isRemoved);
    await pump(game, 6);
    expect(game.player.hp, lessThan(hp));
  });

  test('breaking the act floor starts act II with wind and DFS', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await walk(game, director.route);
    for (var i = 0; i < 40; i++) {
      director.onSwordContact(game.boss);
    }
    expect(director.hp, cartographerActs[0].hpFloor);
    expect(director.actBroken, isTrue);
    expect(director.stage, CartographerStage.escape);

    await pumpUntil(game, () => director.actIndex == 1);
    expect(director.stage, CartographerStage.cinematic);
    expect(director.kind, SearchKind.dfs);
    expect(game.archipelago.wind, isNotNull);

    // O vento deixa arestas de mão única.
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    var oneWay = false;
    for (var i = 0; i < 300 && !oneWay; i++) {
      await pump(game, 1);
      oneWay = game.archipelago.graph.isDirected;
    }
    expect(oneWay, isTrue);
  });

  test('jumping against a one-way edge, the wind pushes back', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    final graph = game.archipelago.graph;
    final against = [
      for (final (a, b) in graph.edges)
        if (graph.flowOf((a, b)) == EdgeFlow.forward)
          (b, a)
        else if (graph.flowOf((a, b)) == EdgeFlow.backward)
          (a, b),
    ];
    expect(against, isNotEmpty);
    final (from, to) = against.first;
    expect(graph.hasEdge(from, to), isFalse);
    expect(graph.hasEdge(to, from), isTrue);

    await landOn(game, from);
    // Chegando pela borda de [to] do lado de [from], como num pulo.
    final island = game.islands[to];
    final side = game.islands[from].position.x < island.position.x ? -1 : 1;
    game.player.position.setValues(
      island.position.x + side * (island.size.x / 2 - 4),
      island.position.y - 110,
    );
    await pump(game, 3);
    expect(director.gusts, 1);
    await pump(game, 90);
    expect(game.archipelago.standingIsland, isNot(to));
  });

  test('act II asks which vertex leaves the stack first', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    await pumpUntil(game, () => director.isPrompting);
    expect(game.hud.strip.hideNext, isTrue);
    final answer = director.promptAnswer!;
    expect(game.presentation.prompt, contains(answer));
    // O topo da pilha é o último elemento da fronteira mostrada.
    expect(game.hud.strip.frontier.last, answer);

    await landOn(game, answer);
    expect(director.bonus, anticipateBonusSeconds);
    // A DFS segue o player: pode já haver outra pergunta, mas não a mesma.
    if (director.isPrompting) {
      expect(director.promptAnswer, isNot(answer));
    } else {
      expect(game.hud.strip.hideNext, isFalse);
    }
  });

  test('act II counts hops only in the chase, from where the player is', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final from = director.playerVertex;
    final target = director.target!;
    final graph = game.archipelago.graph;
    expect(director.hops, 0);
    expect(director.hopBudget, graph.distance(from, target));
    final path = runSearch(
      graph,
      SearchKind.bfs,
      from,
      goal: target,
    ).pathTo(target);
    await walk(game, path);
    expect(director.stage, CartographerStage.exposed);
  });

  test('act III weighs storms and the budget is the cheapest cost', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(director.kind, SearchKind.dijkstra);
    final presentation = game.presentation;
    expect(presentation.storms, isNotEmpty);
    expect(presentation.storms.values, everyElement(stormWeight));
    expect(presentation.showWeights, isTrue);

    final route = director.route;
    final cost = pathCost(route, presentation.weightOf);
    expect(cost, director.hopBudget);
    final last = director.trace!.steps.last;
    expect(last.vertex, director.target);
    expect(last.cost, director.hopBudget);
    expect(game.hud.strip.counterLabel, 'CUSTO');

    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await walk(game, route);
    expect(director.stage, CartographerStage.exposed);
    expect(director.hops, cost);
  });

  test('lightning on a storm edge hurts the player standing on it', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    final edge = game.presentation.storms.keys.first;
    await landOn(game, edge.$1);
    final hp = game.player.hp;
    final bolt = director.spawnBolt(edge);
    await pumpUntil(game, () => bolt.phase != BoltPhase.warning);
    await pump(game, 3);
    expect(game.player.hp, lessThan(hp));
    expect(bolt.spent, isTrue);
  });

  test('a collapsed island has no ground until it comes back', () async {
    final game = await boot();
    final island = game.islands[3];
    expect(island.isSolid, isTrue);
    island.collapse(crumbleDuration);
    expect(island.isSolid, isFalse);
    await pump(game, (crumbleDuration * 60).ceil() + 30);
    expect(island.isSolid, isTrue);
  });

  test('losing all life restarts the map from act I', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    game.player.hp = 1;
    director.spawnBolt(edgeOf(0, game.archipelago.graph.neighbors(0).first));
    await landOn(game, 0);
    await pumpUntil(game, () => director.stage == CartographerStage.defeated);
    await pumpUntil(game, () => director.stage == CartographerStage.cinematic);
    expect(director.actIndex, 0);
    expect(director.hp, cartographerMaxHp);
    expect(game.player.hp, greaterThan(1));
  });

  test('draining his life in act III completes the phase', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await walk(game, director.route);
    expect(director.stage, CartographerStage.exposed);
    for (var i = 0; i < 60 && !director.isDefeated; i++) {
      director.onSwordContact(game.boss);
    }
    expect(director.stage, CartographerStage.victory);
    expect(game.isCompleted, isTrue);
    expect(game.boss.pose, CartographerPose.defeated);
    expect(game.boss.collapsed, isFalse);

    // Ele cai até virar a pilha e fica no chão da ilha, que volta a girar.
    final island = game.islands[director.target!];
    await pumpUntil(game, () => game.boss.collapsed, maxFrames: 240);
    await pump(game, 240);
    expect(game.boss.position.x, closeTo(island.position.x, 0.5));
    expect(game.boss.position.y, closeTo(island.position.y, 0.5));
    expect(game.cinematicOverlay.isActive, isFalse);

    // Caído, ele não vira quando o player passa para o outro lado.
    final facing = game.boss.facing;
    game.player.position.x = game.boss.position.x - facing * 120;
    await pump(game, 10);
    expect(game.boss.facing, facing);
  });

  test('a hop that does not get closer fails at once with the right path',
      () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final from = director.playerVertex;
    final graph = game.archipelago.graph;
    final bad = graph.neighbors(from).where(
      (n) => (director.remaining[n] ?? 99) >= director.remaining[from]!,
    );
    expect(bad, isNotEmpty);
    await landOn(game, bad.first);
    expect(director.stage, CartographerStage.escape);
    expect(game.presentation.lesson.first, from);
    expect(game.presentation.lesson.last, director.target);
    expect(game.hud.strip.hint, contains('o melhor era'));
  });

  test('the chase marks the target and labels every neighbour', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final target = director.target!;
    expect(game.beacon.island, target);
    expect(game.chaseTag.budget, director.hopBudget);
    expect(game.chaseTag.spent, 0);
    final from = director.playerVertex;
    final hints = game.presentation.hints;
    final neighbors = game.archipelago.graph.neighbors(from);
    expect(hints.keys.toSet(), neighbors.toSet());
    // O próximo pulo do arco é um vizinho que mantém o caminho mínimo.
    final next = game.presentation.nextHop!;
    expect(hints[next]!.$2, isTrue);
    expect(game.presentation.path[1], next);
  });

  test('the edge cut reroutes the chase and keeps it winnable', () async {
    final game = await boot();
    final director = game.director;
    game.player.hp = 99;
    // Parado esperando o corte, a tinta não pode empurrá-lo da ilha.
    bool clearInk() {
      for (final orb in game.world.children.whereType<InkOrb>().toList()) {
        orb.removeFromParent();
      }
      return false;
    }

    // Só há corte quando sobra outro caminho: tenta algumas rodadas.
    for (var round = 0; round < 6 && director.cuts == 0; round++) {
      await pumpUntil(
        game,
        () => clearInk() || director.stage == CartographerStage.chase,
      );
      await pumpUntil(
        game,
        () =>
            clearInk() ||
            director.cuts > 0 ||
            director.stage != CartographerStage.chase,
      );
    }
    expect(director.cuts, 1);
    final cut = game.presentation.cutEdges.first;
    final graph = game.archipelago.graph;
    expect(graph.linked(cut.$1, cut.$2), isFalse);
    expect(game.archipelago.blocked, contains(cut));
    final from = director.playerVertex;
    expect(director.hopBudget, director.hops + director.remaining[from]!);
    await walk(game, graph.shortestPath(from, director.target!));
    expect(director.stage, CartographerStage.exposed);

    // A rodada seguinte devolve a aresta.
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    expect(game.archipelago.blocked, isEmpty);
  });

  test('act I strike: the wave erupts layer by layer from the player',
      () async {
    final game = await boot(strikes: true);
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.layerWave);
    final layers = game.archipelago.graph.distancesFrom(0);
    for (final MapEntry(key: v, value: d) in layers.entries) {
      expect(strikes.schedule[v], closeTo(d * strikeLayerInterval, 1e-9));
      expect(game.presentation.strikeTags[v]!.$1, 'd$d');
    }

    // Parado na ilha d0, o player leva a primeira erupção.
    final hp = game.player.hp;
    await pumpUntil(game, () => strikes.eruptions > 0);
    await pump(game, 3);
    expect(game.player.hp, lessThan(hp));

    // Depois do golpe ele fica exposto um pouco e a busca começa.
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    expect(game.boss.canBeHit, isTrue);
    expect(director.bossIsland, 0);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
  });

  test('act II strike: the dive walks the DFS down and back', () async {
    final game = await boot(strikes: true);
    final director = game.director;
    director.strikesEnabled = false;
    await goToAct(game, 1);
    director.strikesEnabled = true;
    await landOn(game, 0);
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.deepDive);
    final tour = strikes.tour;
    expect(tour.first, 0);
    final graph = game.archipelago.graph;
    for (var i = 0; i + 1 < tour.length; i++) {
      expect(
        graph.linked(tour[i], tour[i + 1]),
        isTrue,
        reason: 'cada passo do mergulho segue uma aresta',
      );
    }
    // Sair da rota: o player espera numa ilha fora do mergulho.
    final safe = [
      for (var v = 1; v < game.islands.length; v++)
        if (!tour.contains(v)) v,
    ];
    if (safe.isNotEmpty) await landOn(game, safe.first);
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    expect(director.bossIsland, tour.last);
  });

  test('act III strike: the cost wave strikes cheapest islands first',
      () async {
    final game = await boot(strikes: true);
    final director = game.director;
    director.strikesEnabled = false;
    await goToAct(game, 2);
    director.strikesEnabled = true;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.costWave);
    expect(game.presentation.storms, hasLength(strikeCostStorms));
    final from = director.playerVertex;
    final trace = runSearch(
      game.archipelago.graph,
      SearchKind.dijkstra,
      from,
      weightOf: game.presentation.weightOf,
    );
    for (final step in trace.steps) {
      expect(
        strikes.schedule[step.vertex],
        closeTo(step.cost! * strikeCostUnit, 1e-9),
      );
    }
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    // As tempestades do golpe saem; as da busca são outras.
    expect(game.presentation.strikeTags, isEmpty);
  });

  test('the final storm leaves only the golden path safe', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    director
      ..strikesEnabled = true
      ..debugFinalStorm();
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.finalStorm);
    final path = strikes.safePath;
    expect(path.first, director.playerVertex);
    expect(path.last, strikes.finalTarget);
    expect(game.presentation.path, path);
    for (var v = 0; v < game.islands.length; v++) {
      expect(game.presentation.strikeTags.containsKey(v), !path.contains(v));
    }
    await pumpUntil(game, () => strikes.stage == StrikeStage.travel);
    expect(game.beacon.island, strikes.finalTarget);
    await walk(game, path);
    expect(director.stage, CartographerStage.exposed);
    expect(director.critical, isTrue);
    expect(director.finalStormDone, isTrue);
  });
}
