import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_acts.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_boss.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_config.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_director.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_hunt.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_route.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/cartographer_strikes.dart';
import 'package:linked_list_first_phase/phases/grafos/boss/ink_orb.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/archipelago_graph.dart';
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

  /// Sobe a fase. Sem [strikes], a caçada sem emboscada termina sem o
  /// feitiço do ato (os feitiços têm testes próprios).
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

  /// Espera ele reaparecer numa ilha da caçada e o acerta na janela da
  /// emboscada.
  Future<void> ambush(GrafosGame game) async {
    final director = game.director;
    await pumpUntil(game, () => director.hunt.ambushOpen);
    director.onSwordContact(game.boss);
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

  test('the map freezes and he hunts in BFS order from an island 2-3 hops away',
      () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    expect(game.archipelago.isFrozen, isTrue);
    expect(director.kind, SearchKind.bfs);
    final graph = game.archipelago.graph;
    final start = hunt.order.first;
    final distance = graph.distance(director.playerVertex, start)!;
    expect(distance, inInclusiveRange(huntStartMinHops, huntStartMaxHops));
    // A ordem dos saltos é a ordem da BFS a partir de onde ele começa.
    final bfs = runSearch(graph, SearchKind.bfs, start).steps;
    expect(hunt.order, [for (final s in bfs.take(hunt.order.length)) s.vertex]);
    expect(hunt.order.length, greaterThan(huntBaseHops));
    // Antes do primeiro salto a ilha dele já está marcada.
    expect(game.presentation.strikeTags.keys, [start]);
    expect(game.chaseTag.next, start);
  });

  test('he blinks to whoever leaves the queue next', () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    await pumpUntil(game, () => hunt.currentIsland != null);
    expect(hunt.currentIsland, hunt.order[0]);
    expect(game.boss.isWarping, isTrue);
    // A fila no HUD diz quem vem: o primeiro dela é o próximo salto.
    final frontier = game.hud.strip.frontier;
    expect(frontier[SearchKind.bfs.nextIndex(frontier.length)], hunt.order[1]);

    // Ele some, a próxima ilha fica marcada e ele reaparece lá.
    await pumpUntil(game, () => hunt.phase == HuntPhase.travel);
    expect(hunt.currentIsland, isNull);
    expect(game.presentation.strikeTags.keys, [hunt.order[1]]);
    expect(director.huntTarget, hunt.order[1]);
    await pumpUntil(game, () => hunt.currentIsland == hunt.order[1]);
    expect(director.bossIsland, hunt.order[1]);
    expect(game.presentation.visitOrder.keys, containsAll(hunt.order.take(2)));
  });

  test('striking him as he reappears is an ambush: exposed and critical',
      () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    await ambush(game);
    expect(director.stage, CartographerStage.exposed);
    expect(game.boss.canBeHit, isTrue);
    expect(director.critical, isTrue);
    // Sem dano na caçada: emboscada perfeita, janela mais longa.
    expect(
      director.exposedFraction * (huntAmbushExposed + huntCleanBonus),
      closeTo(huntAmbushExposed + huntCleanBonus, 0.05),
    );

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

  test('after the ambush window the sword only hits his shield', () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    await pumpUntil(game, () => hunt.currentIsland != null);
    await pumpUntil(game, () => !hunt.ambushOpen);
    final hp = director.hp;
    director.onSwordContact(game.boss);
    expect(director.hp, hp);
    expect(director.stage, CartographerStage.hunt);
  });

  test('standing on his island without striking earns the compass slash',
      () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    game.player.hp = 99;
    await pumpUntil(game, () => hunt.phase == HuntPhase.travel);
    // O player já está onde ele vai reaparecer.
    final next = hunt.nextIsland!;
    final island = game.islands[next];
    game.player.position.setValues(island.position.x + 30, island.position.y - 2);
    await pumpUntil(game, () => hunt.currentIsland == next);
    final hp = game.player.hp;
    await pumpUntil(game, () => game.boss.slashActive);
    await pump(game, 2);
    expect(game.player.hp, lessThan(hp));
    expect(hunt.tookHit, isTrue);
  });

  test('an unanswered hunt ends with him escaping', () async {
    final game = await boot();
    final director = game.director;
    game.player.hp = 99;
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    await pumpUntil(
      game,
      () => clearInk(game) || director.stage != CartographerStage.hunt,
    );
    expect(director.stage, CartographerStage.escape);
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    expect(director.round, 1);
    expect(director.actIndex, 0);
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

  test('every attack before the hunt throws its ink', () async {
    final game = await boot();
    final boss = game.boss;
    final seen = <InkOrb>{};
    var attacks = 0;
    var wasAttacking = false;
    await pumpUntil(game, () {
      if (boss.isAttacking && !wasAttacking) attacks++;
      wasAttacking = boss.isAttacking;
      seen.addAll(game.world.children.whereType<InkOrb>());
      return game.director.stage == CartographerStage.hunt;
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

  test('a stun takes at most three hits, then he recovers', () async {
    final game = await boot();
    final director = game.director;
    await ambush(game);
    expect(director.stage, CartographerStage.exposed);
    final hp = director.hp;
    for (var i = 0; i < cartographerMaxHitsPerStun; i++) {
      director.onSwordContact(game.boss);
    }
    expect(director.hitsThisStun, cartographerMaxHitsPerStun);
    final after = director.hp;
    expect(after, lessThan(hp));
    // O próximo bate no escudo: a janela já fechou.
    director.onSwordContact(game.boss);
    expect(director.hp, after);
    // ...e ele se recompõe logo, por mais tempo que restasse (a folga é o
    // hit-stop dos golpes).
    await pump(game, ((cartographerRecoverAfterLastHit + 0.5) * 60).ceil());
    expect(director.stage, isNot(CartographerStage.exposed));
  });

  test('breaking the act floor starts act II with wind and DFS', () async {
    final game = await boot();
    final director = game.director;
    // Perto do piso: os dois golpes do atordoamento quebram o ato.
    director.hp = cartographerActs[0].hpFloor + 2;
    await ambush(game);
    director
      ..onSwordContact(game.boss)
      ..onSwordContact(game.boss);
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
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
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

  test('act II hunts along the DFS with the wind, the top always shown',
      () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    await goToAct(game, 1);
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    expect(director.kind, SearchKind.dfs);
    final graph = game.archipelago.graph;
    final dfs = runSearch(graph, SearchKind.dfs, hunt.order.first);
    expect(hunt.order, [for (final s in dfs.steps.take(hunt.order.length)) s.vertex]);
    // A árvore da DFS só desce a favor do vento.
    for (final v in hunt.order.skip(1)) {
      expect(graph.hasEdge(dfs.parent[v]!, v), isTrue);
    }
    // O topo da pilha é quem ele visita depois.
    await pumpUntil(game, () => hunt.currentIsland != null);
    final stack = game.hud.strip.frontier;
    if (stack.isNotEmpty && hunt.order.length > 1) {
      expect(stack.last, hunt.order[1]);
    }
    // Uma ideia por ato: o topo da pilha nunca vira `?` na caçada.
    expect(cartographerActs.any((a) => a.hideTop), isFalse);
    if (hunt.order.length >= huntHideTopEvery) {
      await pumpUntil(
        game,
        () =>
            hunt.hopIndex == huntHideTopEvery - 1 &&
            hunt.currentIsland != null,
      );
      expect(game.hud.strip.hideNext, isFalse);
    }
  });

  test('act III weighs storms: he takes longer to reach costlier islands',
      () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    await goToAct(game, 2);
    // Só o tempo da caçada importa aqui: o player não pode cair no meio.
    game.player.hp = 1 << 20;
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    expect(director.kind, SearchKind.dijkstra);
    final presentation = game.presentation;
    expect(presentation.storms, isNotEmpty);
    expect(presentation.storms.values, everyElement(stormWeight));
    expect(presentation.showWeights, isTrue);
    final steps = hunt.trace!.steps;
    // A ordem é a do custo acumulado, que nunca diminui.
    for (var i = 0; i + 1 < hunt.order.length; i++) {
      expect(steps[i + 1].cost!, greaterThanOrEqualTo(steps[i].cost!));
    }
    // O tempo sumido cresce com o custo a mais.
    var gaps = 0;
    for (var i = 0; i + 1 < hunt.order.length && gaps < 3; i++) {
      await pumpUntil(game, () => hunt.phase == HuntPhase.travel);
      var frames = 0;
      while (hunt.phase == HuntPhase.travel) {
        await pump(game, 1);
        frames++;
      }
      final extra = math.max(0, steps[hunt.hopIndex].cost! - steps[hunt.hopIndex - 1].cost! - 1);
      final base = math.max(huntTravelMin, huntTravel - director.round * huntTravelStep);
      expect(frames / 60, closeTo(base + extra * huntCostUnit, 0.05));
      gaps++;
    }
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

  test('losing all life opens the defeat window; retrying restarts from act I', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    // Parado, a tinta da deriva acerta o player.
    game.player.hp = 1;
    await pumpUntil(game, () => director.stage == CartographerStage.defeated);
    // Depois do cartão, a luta espera a escolha do jogador.
    await pumpUntil(game, () => game.derrotaPendente.value);
    await pump(game, 120);
    expect(director.stage, CartographerStage.defeated);
    game.recomecarFase();
    expect(game.derrotaPendente.value, isFalse);
    await pumpUntil(game, () => director.stage == CartographerStage.cinematic);
    expect(director.actIndex, 0);
    expect(director.hp, cartographerMaxHp);
    expect(game.player.hp, greaterThan(1));
  });

  test('draining his life in act III completes the phase', () async {
    final game = await boot();
    final director = game.director;
    await goToAct(game, 2);
    // Com pouca vida, os dois golpes do atordoamento o derrubam.
    director.hp = 2;
    await ambush(game);
    expect(director.stage, CartographerStage.exposed);
    final rest = director.bossIsland;
    director
      ..onSwordContact(game.boss)
      ..onSwordContact(game.boss);
    expect(director.stage, CartographerStage.victory);
    expect(game.isCompleted, isTrue);
    expect(game.boss.pose, CartographerPose.defeated);
    expect(game.boss.collapsed, isFalse);

    // Ele cai até virar a pilha e fica no chão da ilha, que volta a girar.
    final island = game.islands[rest];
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

  /// Ato I: na fixação do mapa ele lança o Traçado (o único golpe do ato).
  Future<CartographerStrikes> traceInActOne(GrafosGame game) async {
    final director = game.director;
    game.player.hp = 99;
    director.strikesEnabled = true;
    await pumpUntil(game, () => director.stage == CartographerStage.strike);
    return director.strikes;
  }

  /// Leva a luta ao ato [act] e, na próxima fixação, lança [attack].
  Future<void> attackIn(
    GrafosGame game,
    int act,
    CartographerAttack attack,
  ) async {
    final director = game.director;
    director.strikesEnabled = false;
    await goToAct(game, act);
    game.player.hp = 99;
    director
      ..strikesEnabled = true
      ..debugNextAttack(attack);
    await pumpUntil(
      game,
      () =>
          director.stage == CartographerStage.route ||
          director.stage == CartographerStage.strike,
    );
    expect(director.attack, attack);
  }

  /// Espera a corrida da rota começar.
  Future<CartographerRoute> raceIn(GrafosGame game, int act, CartographerAttack attack) async {
    await attackIn(game, act, attack);
    final route = game.director.route;
    await pumpUntil(game, () => route.phase == RoutePhase.chase);
    return route;
  }

  /// Segue a rota, um salto de cada vez, até ela acabar.
  Future<void> followRoute(GrafosGame game) async {
    final route = game.director.route;
    for (var i = 0; i < 20 && route.phase == RoutePhase.chase; i++) {
      final path = route.chaseRoute;
      if (path.length < 2) break;
      await landOn(game, path[1]);
    }
  }

  /// Espera o próximo pouso de mergulho e apara com a espada.
  Future<void> parryNextDive(GrafosGame game) async {
    final strikes = game.director.strikes;
    await pumpUntil(game, () => strikes.canParry);
    game.director.onSwordContact(game.boss);
  }

  test('trace (act I): the ink river runs the BFS layers from his island',
      () async {
    final game = await boot();
    final director = game.director;
    final strikes = await traceInActOne(game);
    expect(strikes.kind, StrikeKind.trace);
    expect(strikes.search, SearchKind.bfs);
    expect(strikes.title, 'TRACADO EM LARGURA');
    expect(director.bossIsland, strikes.source);
    // Na telegrafia ele toma a forma gigante.
    expect(game.boss.grandeur, traceGrandeur);
    final graph = game.archipelago.graph;
    final bfs = runSearch(graph, SearchKind.bfs, strikes.source);
    final layers = graph.distancesFrom(strikes.source);
    expect(strikes.rivers, isNotEmpty);
    for (final river in strikes.rivers) {
      // O rio desce a árvore da BFS: cada ilha explode na hora da camada.
      expect(river.from, bfs.parent[river.to]);
      expect(
        river.end,
        closeTo(traceLead + (layers[river.to]! - 1) * traceBfsUnit, 1e-9),
      );
      expect(
        river.end - river.start,
        greaterThanOrEqualTo(traceMinFlow - 1e-9),
      );
    }

    // De pé numa ilha da camada 1 quando o rio chega, o player leva dano.
    final first = strikes.rivers.first.to;
    await landOn(game, first);
    await pumpUntil(game, () => strikes.stage == StrikeStage.travel);
    // Enquanto o rio corre ele segura o mapa erguido (a pose do Traçado).
    expect(game.boss.action, CartographerAction.trace);
    final hp = game.player.hp;
    await pumpUntil(game, () => strikes.burst.contains(first));
    expect(game.player.hp, lessThan(hp));
    expect(strikes.tookHit, isTrue);
    expect(game.boss.action, CartographerAction.trace);
    // No fim ele perde a forma gigante e cai exausto na ilha dele.
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    expect(game.boss.grandeur, 0);
    expect(game.boss.action, isNot(CartographerAction.trace));
    // A espada o faz recuar (a animação de dano).
    director.onSwordContact(game.boss);
    expect(game.boss.action, CartographerAction.hurt);
    expect(director.bossIsland, strikes.source);
    // A seta da borda da tela aponta para onde ele caiu.
    expect(director.huntTarget, strikes.source);
    expect(game.boss.canBeHit, isTrue);
    // Depois da janela, a caçada da rodada.
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
  });

  test('trace: whoever stays on his island takes the blow at the release',
      () async {
    final game = await boot();
    final director = game.director;
    final strikes = await traceInActOne(game);
    // O player nasce na ilha principal, que é a dele.
    expect(strikes.source, 0);
    expect(director.playerVertex, 0);
    expect(game.presentation.strikeTags[0]?.$1, '!');
    final hp = game.player.hp;
    await pumpUntil(game, () => strikes.stage == StrikeStage.travel);
    await pump(game, 2);
    expect(game.player.hp, lessThan(hp));
    expect(strikes.tookHit, isTrue);
    expect(game.presentation.strikeTags.containsKey(0), isFalse);
  });

  test('act I opens with the trace before the hunt', () async {
    expect(cartographerActs[0].attacks, [CartographerAttack.trace]);
    final game = await boot(strikes: true);
    final director = game.director;
    game.player.hp = 99;
    await pumpUntil(
      game,
      () =>
          director.stage == CartographerStage.hunt ||
          director.stage == CartographerStage.route ||
          director.stage == CartographerStage.strike,
    );
    expect(director.stage, CartographerStage.strike);
    expect(director.attack, CartographerAttack.trace);
  });

  test('each act only has attacks of its own search', () async {
    expect(cartographerActs[1].attacks.toSet(), {
      CartographerAttack.trace,
      CartographerAttack.dfsRoute,
      CartographerAttack.dive,
    });
    expect(cartographerActs[2].attacks.toSet(), {
      CartographerAttack.trace,
      CartographerAttack.dijkstraRoute,
      CartographerAttack.dive,
    });
    expect(cartographerActs.any((a) => a.crumble), isFalse);

    final game = await boot();
    final director = game.director;
    await goToAct(game, 1);
    game.player.hp = 99;
    director.strikesEnabled = true;
    await pumpUntil(
      game,
      () =>
          director.stage == CartographerStage.hunt ||
          director.stage == CartographerStage.route ||
          director.stage == CartographerStage.strike,
    );
    expect(director.stage, isNot(CartographerStage.hunt));
    expect(cartographerActs[1].attacks, contains(director.attack));
  });

  test('trace (act II): one island at a time, in the order of the stack',
      () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 1, CartographerAttack.trace);
    final strikes = director.strikes;
    expect(strikes.search, SearchKind.dfs);
    final graph = game.archipelago.graph;
    final dfs = runSearch(graph, SearchKind.dfs, strikes.source);
    final order = {for (final s in dfs.steps) s.vertex: s.order};
    final ends = [for (final r in strikes.rivers) r.end]..sort();
    for (var i = 0; i + 1 < ends.length; i++) {
      expect(ends[i + 1] - ends[i], closeTo(traceDfsUnit, 1e-9));
    }
    for (final river in strikes.rivers) {
      expect(river.from, dfs.parent[river.to]);
      // A DFS só desce a favor do vento.
      expect(graph.hasEdge(river.from, river.to), isTrue);
      expect(
        river.end,
        closeTo(traceLead + (order[river.to]! - 1) * traceDfsUnit, 1e-9),
      );
    }
  });

  test('trace (act III): the river follows the cost and storms delay it',
      () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 2, CartographerAttack.trace);
    final strikes = director.strikes;
    final presentation = game.presentation;
    expect(strikes.search, SearchKind.dijkstra);
    expect(presentation.storms.length, traceStorms);
    expect(presentation.showWeights, isTrue);
    final dijkstra = runSearch(
      game.archipelago.graph,
      SearchKind.dijkstra,
      strikes.source,
      weightOf: presentation.weightOf,
    );
    final cost = {for (final s in dijkstra.steps) s.vertex: s.cost!};
    for (final river in strikes.rivers) {
      expect(
        river.end,
        closeTo(traceLead + (cost[river.to]! - 1) * traceCostUnit, 1e-9),
      );
      expect(
        river.stormy,
        presentation.weightOf(river.from, river.to) == stormWeight,
      );
    }
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    expect(director.hunt.kind, SearchKind.dijkstra);
  });

  test('falling off the archipelago costs one life', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    final hp = game.player.hp;
    game.player.position.y = game.layout.deathZone.y + 10;
    await pump(game, 2);
    expect(game.player.hp, hp - cartographerFallDamage);
    // Renasce numa ilha, acima da linha da queda.
    expect(game.player.position.y, lessThan(game.layout.deathZone.y));
  });

  test('act III draws the Dijkstra attacks twice as often as the dive',
      () {
    final attacks = cartographerActs[2].attacks;
    int count(CartographerAttack a) => attacks.where((x) => x == a).length;
    expect(count(CartographerAttack.trace), 2);
    expect(count(CartographerAttack.dijkstraRoute), 2);
    expect(count(CartographerAttack.dive), 1);
  });

  test('the adjacency list only shows with the map frozen', () async {
    final game = await boot();
    final director = game.director;
    await pumpUntil(game, () => director.stage == CartographerStage.drift);
    await pump(game, 5);
    expect(game.archipelago.isFrozen, isFalse);
    expect(game.hud.strip.adjacency, isEmpty);
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    await pump(game, 2);
    expect(game.hud.strip.adjacency, startsWith('ADJ '));
  });

  test('the hunt explains the structure with a banner only the first time',
      () async {
    final game = await boot();
    final director = game.director;
    final hunt = director.hunt;
    game.player.hp = 99;
    await pumpUntil(game, () => hunt.phase == HuntPhase.intro);
    expect(game.cinematicOverlay.isActive, isTrue);
    await pumpUntil(
      game,
      () => clearInk(game) || director.stage == CartographerStage.drift,
    );
    await pumpUntil(game, () => hunt.phase == HuntPhase.intro);
    await pump(game, 2);
    expect(game.cinematicOverlay.isActive, isFalse);
  });

  test('DFS route: the stack search runs from the player and the route leads to him',
      () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 1, CartographerAttack.dfsRoute);
    final route = director.route;
    expect(route.kind, SearchKind.dfs);
    expect(game.archipelago.isFrozen, isTrue);
    final graph = game.archipelago.graph;
    final source = route.trace!.source;
    final target = route.target!;
    expect(source, director.playerVertex);
    expect(route.trace!.foundGoal, isTrue);
    // A rota é a que a pilha achou, só a favor do vento.
    expect(route.route, runSearch(graph, SearchKind.dfs, source, goal: target).pathTo(target));
    for (var i = 0; i + 1 < route.route.length; i++) {
      expect(graph.hasEdge(route.route[i], route.route[i + 1]), isTrue);
    }

    await pumpUntil(game, () => route.phase == RoutePhase.chase);
    final from = director.playerVertex;
    expect(route.chaseRoute.first, from);
    expect(route.chaseRoute.last, target);
    expect(game.presentation.path, route.chaseRoute);
    expect(director.huntTarget, target);
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.bossIsland, target);
    expect(game.boss.canBeHit, isTrue);

    // Depois da janela, a caçada da rodada.
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
    expect(director.hunt.kind, SearchKind.dfs);
  });

  test('DFS route: it asks which vertex leaves the stack first', () async {
    final game = await boot();
    final director = game.director;
    final route = director.route;
    for (var tries = 0; tries < 6 && !route.isPrompting; tries++) {
      if (tries == 0) {
        await attackIn(game, 1, CartographerAttack.dfsRoute);
      } else {
        director.debugNextAttack(CartographerAttack.dfsRoute);
        await pumpUntil(game, () => director.stage == CartographerStage.drift);
        director.debugNextAttack(CartographerAttack.dfsRoute);
        await pumpUntil(game, () => director.stage == CartographerStage.route);
      }
      await pumpUntil(
        game,
        () => route.isPrompting || route.phase != RoutePhase.search,
      );
    }
    if (!route.isPrompting) return; // nenhum mapa sorteado deu a pergunta
    expect(game.hud.strip.hideNext, isTrue);
    final answer = route.promptAnswer!;
    expect(game.presentation.prompt, contains(answer));
    expect(game.hud.strip.frontier.last, answer);
    await landOn(game, answer);
    expect(route.bonus, anticipateBonusSeconds);
  });

  test('DFS route: leaving the route redoes it and costs time', () async {
    final game = await boot();
    final director = game.director;
    final route = await raceIn(game, 1, CartographerAttack.dfsRoute);
    final from = director.playerVertex;
    final graph = game.archipelago.graph;
    final off = graph
        .neighbors(from)
        .where((n) => !route.chaseRoute.contains(n))
        .where((n) => runSearch(graph, SearchKind.dfs, n, goal: route.target).foundGoal)
        .toList();
    if (off.isEmpty) return;
    await pump(game, 1);
    final before = route.timeLeft;
    await landOn(game, off.first);
    expect(route.phase, RoutePhase.chase);
    expect(route.detours, 1);
    expect(route.chaseRoute.first, off.first);
    expect(route.chaseRoute.last, route.target);
    expect(route.timeLeft, lessThan(before - routeDetourPenalty));
  });

  test('DFS route: running out of time shows what was missing, then the hunt',
      () async {
    final game = await boot();
    final director = game.director;
    final route = await raceIn(game, 1, CartographerAttack.dfsRoute);
    final target = route.target!;
    await pumpUntil(
      game,
      () => clearInk(game) || route.phase != RoutePhase.chase,
    );
    expect(route.phase, RoutePhase.lesson);
    expect(game.presentation.lesson.last, target);
    expect(game.hud.strip.hint, contains('faltava'));
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
  });

  test('Dijkstra route: storms, the cheapest route and a cost budget', () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 2, CartographerAttack.dijkstraRoute);
    final route = director.route;
    final presentation = game.presentation;
    expect(route.kind, SearchKind.dijkstra);
    expect(presentation.storms, isNotEmpty);
    expect(presentation.storms.values, everyElement(stormWeight));
    expect(presentation.showWeights, isTrue);
    final last = route.trace!.steps.last;
    expect(last.vertex, route.target);
    expect(last.cost, pathCost(route.route, presentation.weightOf));

    await pumpUntil(game, () => route.phase == RoutePhase.chase);
    final cheapest = pathCost(route.chaseRoute, presentation.weightOf);
    expect(route.budget, cheapest + routeCostSlack);
    expect(game.hud.strip.routeNote, contains('custo 0/${route.budget}'));
    await followRoute(game);
    expect(director.stage, CartographerStage.exposed);
    expect(route.spent, lessThanOrEqualTo(route.budget));
    // A rota acabou: as tempestades saem com ela.
    expect(presentation.storms, isEmpty);
  });

  test('Dijkstra route: cutting through a storm blows the budget', () async {
    final game = await boot();
    final director = game.director;
    final route = await raceIn(game, 2, CartographerAttack.dijkstraRoute);
    final presentation = game.presentation;
    final graph = game.archipelago.graph;
    final from = director.playerVertex;
    // O caminho de menos saltos tem tempestade em todas as arestas: o
    // primeiro salto dele custa [stormWeight].
    final stormy = graph.shortestPath(from, route.target!)[1];
    expect(presentation.weightOf(from, stormy), stormWeight);
    final rest = runSearch(
      graph,
      SearchKind.dijkstra,
      stormy,
      goal: route.target,
      weightOf: presentation.weightOf,
    ).steps.last.cost!;
    await landOn(game, stormy);
    expect(route.spent, stormWeight);
    // Gasto + o mais barato dali tem que caber no orçamento.
    expect(
      route.phase,
      stormWeight + rest > route.budget ? RoutePhase.lesson : RoutePhase.chase,
    );
  });

  test('Dijkstra route: a hop off the budget ends the race', () async {
    final game = await boot();
    final director = game.director;
    final route = await raceIn(game, 2, CartographerAttack.dijkstraRoute);
    // Andando de um lado para o outro numa aresta qualquer, o gasto passa
    // do orçamento e ele escapa.
    final from = director.playerVertex;
    final back = route.chaseRoute[1];
    for (var i = 0; i < 20 && route.phase == RoutePhase.chase; i++) {
      await landOn(game, i.isEven ? back : from);
    }
    expect(route.phase, RoutePhase.lesson);
    expect(route.spent, greaterThan(0));
  });

  test('dive: random targets and aims, parried for a critical, then the hunt',
      () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 1, CartographerAttack.dive);
    final strikes = director.strikes;
    expect(strikes.kind, StrikeKind.dive);
    expect(strikes.diveCount, strikeDiveBaseCount + 1);
    // Ele mira a ilha do player ou uma vizinha dela.
    await pumpUntil(game, () => strikes.isDiving);
    final here = director.playerVertex;
    final target = strikes.diveTarget!;
    expect(
      target == here || game.archipelago.graph.linked(here, target),
      isTrue,
    );
    expect(strikes.aims.single, inInclusiveRange(strikeDiveAimMin, strikeDiveAimMax));
    expect(game.beacon.island, target);
    await parryNextDive(game);
    expect(director.stage, CartographerStage.exposed);
    expect(director.critical, isTrue);
    await pumpUntil(game, () => director.stage == CartographerStage.hunt);
  });

  test('dive: without a parry he falls exhausted after all of them', () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 2, CartographerAttack.dive);
    final strikes = director.strikes;
    expect(strikes.diveCount, strikeDiveBaseCount + 2);
    await pumpUntil(game, () => director.stage == CartographerStage.exposed);
    expect(strikes.dives, strikes.diveCount);
    // Ato III: a mira é mais curta.
    for (final aim in strikes.aims) {
      expect(aim, inInclusiveRange(strikeDiveAimMinLate, strikeDiveAimMaxLate));
    }
  });

  test('a shard hits the player and the sword pops it', () async {
    final game = await boot();
    final director = game.director;
    await attackIn(game, 1, CartographerAttack.dive);
    await pumpUntil(game, () => director.strikes.shards.isNotEmpty);
    final shard = director.strikes.shards.first;
    director.onSwordContact(shard);
    expect(shard.isDone, isTrue);
    // Parado no caminho de outro, o player leva o dano.
    await pumpUntil(
      game,
      () =>
          director.strikes.shards.any((s) => !s.isDone) &&
          !game.player.isInvulnerable,
    );
    final next = director.strikes.shards.firstWhere((s) => !s.isDone);
    game.player.position.setFrom(next.position + Vector2(0, 26));
    final hp = game.player.hp;
    await pump(game, 1);
    expect(game.player.hp, lessThan(hp));
    expect(director.strikes.tookHit, isTrue);
  });
}
