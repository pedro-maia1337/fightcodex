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

  /// Segue a rota da perseguição, um salto de cada vez, até ela acabar.
  Future<void> followRoute(GrafosGame game) async {
    final director = game.director;
    for (var i = 0; i < 20 && director.stage == CartographerStage.chase; i++) {
      final route = director.chaseRoute;
      if (route.length < 2) break;
      await landOn(game, route[1]);
    }
  }

  /// Tira a tinta do mundo (para o player poder esperar parado).
  bool clearInk(GrafosGame game) {
    for (final orb in game.world.children.whereType<InkOrb>().toList()) {
      orb.removeFromParent();
    }
    return false;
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

    // A busca vira a rota da perseguição: a de menos saltos.
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final route = director.chaseRoute;
    expect(route.first, 0);
    expect(route.last, target);
    expect(route.length - 1, game.archipelago.graph.distance(0, target));
    expect(game.presentation.path, route);
  });

  test('following the route reaches the boss and exposes him', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final length = director.chaseRoute.length - 1;
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.hops, length);
    expect(director.detours, 0);
    expect(game.boss.canBeHit, isTrue);

    final hp = director.hp;
    director.onSwordContact(game.boss);
    expect(director.hp, lessThan(hp));
  });

  test('a fast route makes the first hit critical', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await followRoute(game);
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
    // A rota sai de onde o player está.
    expect(director.chaseRoute.first, neighbor);
    expect(director.chaseRoute.last, director.target);
    expect(
      director.chaseRoute.length - 1,
      game.archipelago.graph.distance(neighbor, director.target!),
    );
  });

  test('running out of time lets him escape and shows the route', () async {
    final game = await boot();
    final director = game.director;
    game.player.hp = 99;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final target = director.target!;
    await pumpUntil(
      game,
      () => clearInk(game) || director.stage != CartographerStage.chase,
    );
    expect(director.stage, CartographerStage.escape);
    // A rota que faltava fica na tela.
    expect(game.presentation.lesson, isNotEmpty);
    expect(game.presentation.lesson.last, target);
    expect(game.hud.strip.hint, contains('faltava'));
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

  test('the degree stain fires one shard down each of its edges', () async {
    final game = await boot();
    final director = game.director;
    game.player.hp = 99;
    await pumpUntil(game, () => director.stains.isNotEmpty);
    final stain = director.stains.first;
    final hub = stain.island.index;
    await pumpUntil(game, () => stain.isRaining);
    // Grau g: g estilhaços, um por aresta.
    expect(director.stainShards, hasLength(game.archipelago.graph.degree(hub)));
    // A espada estoura um no ar.
    final shard = director.stainShards.first;
    director.onSwordContact(shard);
    expect(shard.isDone, isTrue);
  });

  test('breaking the act floor starts act II with wind and DFS', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    await followRoute(game);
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

  test('act II chases along the route the DFS found, with the wind', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final from = director.playerVertex;
    final target = director.target!;
    final graph = game.archipelago.graph;
    expect(director.hops, 0);
    expect(
      director.chaseRoute,
      runSearch(graph, SearchKind.dfs, from, goal: target).pathTo(target),
    );
    // Só arestas a favor do vento.
    final route = director.chaseRoute;
    for (var i = 0; i + 1 < route.length; i++) {
      expect(graph.hasEdge(route[i], route[i + 1]), isTrue);
    }
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
  });

  test('act III weighs storms and the route is the cheapest', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(director.kind, SearchKind.dijkstra);
    final presentation = game.presentation;
    expect(presentation.storms, isNotEmpty);
    expect(presentation.storms.values, everyElement(stormWeight));
    expect(presentation.showWeights, isTrue);

    final cost = pathCost(director.route, presentation.weightOf);
    final last = director.trace!.steps.last;
    expect(last.vertex, director.target);
    expect(last.cost, cost);

    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final route = director.chaseRoute;
    // A rota é a mais barata a partir de onde o player está.
    final from = director.playerVertex;
    final cheapest = runSearch(
      game.archipelago.graph,
      SearchKind.dijkstra,
      from,
      goal: director.target,
      weightOf: presentation.weightOf,
    ).steps.last.cost;
    expect(pathCost(route, presentation.weightOf), cheapest);
    expect(game.hud.strip.routeNote, 'custo $cheapest');
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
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
    await followRoute(game);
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

  test('the chase numbers the route and points at the next island', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final target = director.target!;
    final route = List.of(director.chaseRoute);
    expect(route.first, director.playerVertex);
    expect(route.last, target);
    expect(game.beacon.island, target);
    expect(game.chaseTag.next, route[1]);
    expect(game.presentation.hopFrom, route.first);
    expect(game.presentation.nextHop, route[1]);
    expect(game.hud.strip.route, route);

    // Um salto pela rota: ela encurta e a seta aponta para o próximo.
    await landOn(game, route[1]);
    if (director.stage == CartographerStage.chase) {
      expect(director.chaseRoute.first, route[1]);
      expect(director.chaseRoute.last, target);
      expect(game.chaseTag.next, director.chaseRoute[1]);
      expect(game.presentation.trail, [route.first, route[1]]);
    }
  });

  test('leaving the route redoes it from the new island and costs time',
      () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.chase);
    final from = director.playerVertex;
    final target = director.target!;
    final graph = game.archipelago.graph;
    final off = graph
        .neighbors(from)
        .where((n) => !director.chaseRoute.contains(n))
        .toList();
    expect(off, isNotEmpty);
    await pump(game, 1);
    final before = game.hud.strip.timeLeft!;
    await landOn(game, off.first);
    // Não falha: a busca refaz a rota de onde o player está.
    expect(director.stage, CartographerStage.chase);
    expect(director.detours, 1);
    expect(director.chaseRoute.first, off.first);
    expect(director.chaseRoute.last, target);
    expect(
      director.chaseRoute.length - 1,
      game.archipelago.graph.distance(off.first, target),
    );
    expect(
      game.hud.strip.timeLeft!,
      lessThan(before - cartographerDetourPenalty),
    );
    // Chegar mesmo assim o expõe, mas sem rota perfeita.
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.critical, isFalse);
  });

  /// Leva a luta ao ato [act] com golpes e espera o golpe começar.
  Future<CartographerStrikes> strikeIn(GrafosGame game, int act) async {
    final director = game.director;
    director.strikesEnabled = false;
    if (act > 0) await goToAct(game, act);
    game.player.hp = 99;
    director.strikesEnabled = true;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    return director.strikes;
  }

  /// Espera o próximo pouso de mergulho e apara com a espada.
  Future<void> parryNextDive(GrafosGame game) async {
    final strikes = game.director.strikes;
    await pumpUntil(game, () => strikes.canParry);
    game.director.onSwordContact(game.boss);
  }

  test('act I strike: the shards split at every island along the BFS',
      () async {
    final game = await boot(strikes: true);
    game.player.hp = 99;
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.branchVolley);
    expect(director.bossIsland, strikes.source);
    final layers = game.archipelago.graph.distancesFrom(strikes.source);
    expect(strikes.layers, layers);
    // A árvore liga cada ilha a um pai da camada anterior.
    for (final MapEntry(key: parent, value: kids) in strikes.volleyTree.entries) {
      for (final kid in kids) {
        expect(layers[kid], layers[parent]! + 1);
        expect(game.archipelago.graph.linked(parent, kid), isTrue);
      }
    }
    // A primeira rajada sai só para a camada 1.
    await pumpUntil(game, () => strikes.shards.isNotEmpty);
    expect(strikes.shards, hasLength(strikes.volleyTree[strikes.source]!.length));
    // ...e se divide quando chega.
    final first = strikes.shards.length;
    await pump(game, (strikeVolleyHop * 60).ceil() + 2);
    final grand = strikes.volleyTree.entries
        .where((e) => layers[e.key] == 1)
        .fold(0, (n, e) => n + e.value.length);
    if (grand > 0) expect(strikes.shards.length, greaterThanOrEqualTo(grand));
    expect(first, greaterThan(0));

    // No fim ele mergulha e fica exposto a um salto do player (ou na ilha).
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    final here = director.playerVertex;
    expect(
      director.bossIsland == here ||
          game.archipelago.graph.linked(here, director.bossIsland),
      isTrue,
    );
    expect(game.boss.canBeHit, isTrue);
  });

  test('a shard hits the player and the sword pops it', () async {
    final game = await boot(strikes: true);
    game.player.hp = 99;
    final director = game.director;
    await pumpUntil(game, () => director.strikes.shards.isNotEmpty);
    final shard = director.strikes.shards.first;
    director.onSwordContact(shard);
    expect(shard.isDone, isTrue);
    // Parado no caminho de outro, o player leva o dano.
    await pumpUntil(game, () => director.strikes.shards.isNotEmpty);
    final next = director.strikes.shards.first;
    game.player.position.setFrom(next.position + Vector2(0, 26));
    final hp = game.player.hp;
    await pump(game, 1);
    expect(game.player.hp, lessThan(hp));
    expect(director.strikes.tookHit, isTrue);
  });

  test('act II strike: he dives along the DFS and is parried as he lands',
      () async {
    final game = await boot(strikes: true);
    final director = game.director;
    final strikes = await strikeIn(game, 1);
    expect(strikes.kind, StrikeKind.deepDive);
    final tour = strikes.tour;
    expect(tour.first, director.bossIsland);
    final graph = game.archipelago.graph;
    final seen = <int>{tour.first};
    for (var i = 0; i + 1 < tour.length; i++) {
      expect(graph.linked(tour[i], tour[i + 1]), isTrue);
      // Descendo, só a favor do vento.
      if (seen.add(tour[i + 1])) {
        expect(graph.hasEdge(tour[i], tour[i + 1]), isTrue);
      }
    }
    // No ar a espada não apara.
    await pumpUntil(
      game,
      () => strikes.stage == StrikeStage.travel && strikes.isDiving,
    );
    expect(game.boss.pose, CartographerPose.diving);
    expect(strikes.canParry, isFalse);
    director.onSwordContact(game.boss);
    expect(director.stage, CartographerStage.strike);
    // O pouso solta estilhaços rasantes para os dois lados.
    await pumpUntil(game, () => strikes.canParry);
    expect(strikes.shards.length, greaterThanOrEqualTo(2 * strikeDiveShards));
    final island = strikes.diveTarget!;
    director.onSwordContact(game.boss);
    expect(director.stage, CartographerStage.exposed);
    expect(director.bossIsland, island);
    expect(director.critical, isTrue);
  });

  test('act III strike: bombs fall in Dijkstra order, then he dives',
      () async {
    final game = await boot(strikes: true);
    final director = game.director;
    final strikes = await strikeIn(game, 2);
    expect(strikes.kind, StrikeKind.costBarrage);
    expect(game.presentation.storms, hasLength(strikeBarrageStorms));
    final trace = runSearch(
      game.archipelago.graph,
      SearchKind.dijkstra,
      strikes.source,
      weightOf: game.presentation.weightOf,
    );
    final cost = {for (final s in trace.steps) s.vertex: s.cost!};
    // Cada bomba cai no instante do custo mínimo da ilha.
    for (final (launch, v, c) in strikes.bombs) {
      expect(c, cost[v]);
      expect(
        launch + strikeBombFlight,
        closeTo(strikeBarrageLead + c * strikeBarrageUnit, 1e-9),
      );
    }
    // A espada estoura uma bomba no ar: aquela ilha não é atingida.
    await pumpUntil(game, () => strikes.shards.any((s) => s.bomb));
    final bomb = strikes.shards.firstWhere((s) => s.bomb);
    director.onSwordContact(bomb);
    expect(bomb.isDone, isTrue);
    // As outras caem e no fim ele mergulha na ilha do player.
    await pumpUntil(game, () => strikes.isDiving);
    expect(strikes.bombed, isNotEmpty);
    expect(strikes.diveTarget, director.playerVertex);
    await parryNextDive(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.critical, isTrue);
    await pumpUntil(game, () => director.stage == CartographerStage.search);
    expect(game.presentation.strikeTags, isEmpty);
  });

  test('strikes alternate with plain rounds', () async {
    final game = await boot(strikes: true);
    final director = game.director;
    game.player.hp = 99;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    expect(director.round, 0);
    await pumpUntil(game, () => director.round == 1);
    // Rodada ímpar: o mapa fixa e vai direto para a busca.
    await pumpUntil(
      game,
      () =>
          director.stage == CartographerStage.search ||
          director.stage == CartographerStage.strike,
    );
    expect(director.stage, CartographerStage.search);
  });

  test('the final dive homes on the player until a landing is parried',
      () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    game.player.hp = 99;
    director
      ..strikesEnabled = true
      ..debugFinalDive();
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.finalDive);
    // Ele mergulha na ilha em que o player está.
    final neighbor = game.archipelago.graph.neighbors(0).first;
    await landOn(game, neighbor);
    await pumpUntil(
      game,
      () => strikes.isDiving && strikes.diveTarget == neighbor,
    );
    expect(director.playerVertex, neighbor);
    expect(game.beacon.island, strikes.diveTarget);
    await parryNextDive(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.critical, isTrue);
    expect(director.exposedFraction, closeTo(1, 0.01));
    expect(director.finalDiveDone, isTrue);
  });
}
