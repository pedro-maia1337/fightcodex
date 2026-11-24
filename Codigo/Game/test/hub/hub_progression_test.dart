// Liberação progressiva do hub: cada área selada só fica alcançável depois de vencer a fase anterior.

import 'dart:ui';

import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/collision_map.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/map/hub_map.dart';
import 'package:linked_list_first_phase/hub/map_data.dart';
import 'package:linked_list_first_phase/hub/progression/hub_seals.dart';
import 'package:linked_list_first_phase/hub/progression/hub_zones.dart';
import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_phase.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_phase.dart';
import 'package:linked_list_first_phase/phases/linked_list/linked_list_phase.dart';
import 'package:linked_list_first_phase/phases/phase_registry.dart';
import 'package:linked_list_first_phase/shared/graph/dijkstra.dart';

import 'hub_map_reachability_test.dart' show npcSpawns;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MapData data;
  late double tile;
  late Map<String, Offset> npcs;

  setUpAll(() async {
    data = await MapData.load('assets/hub/map_data.json', Images(prefix: 'assets/hub/'));
    tile = data.tileWidth * kMapScale;
    npcs = {for (final (name, x, y) in npcSpawns()) name: Offset(x * tile, y * tile)};
  });

  test('a campanha segue fundamentos, lista encadeada, árvore binária e grafos', () {
    expect(phaseRegistry.map((p) => p.id), ['logica', 'linked_list', 'binary_tree', 'grafos']);
    expect(kHubZones.map((z) => z.faseId), [linkedListPhase.faseId, binaryTreePhase.faseId, grafosPhase.faseId]);
    expect(kHubZones.map((z) => z.npc), ['Ilo', 'Max', 'Silvio']);
  });

  test('cada professor fica dentro da própria área e o Felipe Belém fica no centro liberado', () {
    final seals = HubSeals(tileWorld: tile);
    expect(seals.zoneAtWorld(npcs['Felipe Belém']!), isNull);
    expect(seals.zoneAtWorld(Offset(kStartTileX * tile, kStartTileY * tile)), isNull);
    for (final zone in kHubZones) {
      expect(seals.zoneAtWorld(npcs[zone.npc]!), zone, reason: zone.npc);
      expect(seals.zoneAtWorld(seals.toWorld(zone.focus) + const Offset(0, 1)), zone, reason: '${zone.npc} foco');
    }
  });

  Future<Set<String>> reachableNpcs(Set<String> sealed) async {
    final seals = HubSeals(tileWorld: tile);
    for (final id in sealed) {
      seals.seal(id);
    }
    final game = HubGame()
      ..mapData = data
      ..collision = await CollisionMap.build(data)
      ..seals = seals;
    final nav = buildHubNavGraph(data, game.walkableForPlayer);
    final spawn = Offset(kStartTileX * tile, kStartTileY * tile - kFootH / 2);
    final start = nav.nearestVertex(spawn)!;
    final reach = dijkstra(nav.graph, start);
    final component = nav.component[start];
    return {
      for (final MapEntry(key: name, value: at) in npcs.entries)
        if (const {'Felipe Belém', 'Ilo', 'Max', 'Silvio'}.contains(name))
          if (nav.nearestVertex(at, inComponent: component, maxRing: 400) case final v?)
            if (reach.reaches(v) && (nav.positionOf(v) - at).distance / tile < 3) name,
    };
  }

  test('névoa libera um professor por vez, na ordem da campanha', () async {
    final all = {for (final z in kHubZones) z.faseId};
    expect(await reachableNpcs(all), {'Felipe Belém'});
    expect(await reachableNpcs(all..remove(linkedListPhase.faseId)), {'Felipe Belém', 'Ilo'});
    expect(await reachableNpcs(all..remove(binaryTreePhase.faseId)), {'Felipe Belém', 'Ilo', 'Max'});
    expect(await reachableNpcs(all..remove(grafosPhase.faseId)), {'Felipe Belém', 'Ilo', 'Max', 'Silvio'});
  });

  test('cada área nova encosta numa área já aberta, sem depender da seguinte', () async {
    expect(await reachableNpcs({binaryTreePhase.faseId, grafosPhase.faseId}), contains('Ilo'));
    expect(await reachableNpcs({grafosPhase.faseId}), contains('Max'));
    expect(await reachableNpcs({linkedListPhase.faseId, binaryTreePhase.faseId}), contains('Silvio'));
  });

  test('o selo de cada área fica na fronteira, perto do chão aberto', () async {
    final seals = HubSeals(tileWorld: tile);
    for (final zone in kHubZones) {
      seals.seal(zone.faseId);
    }
    final game = HubGame()
      ..mapData = data
      ..collision = await CollisionMap.build(data)
      ..seals = seals;
    final nav = buildHubNavGraph(data, game.walkableForPlayer);
    final start = nav.nearestVertex(Offset(kStartTileX * tile, kStartTileY * tile))!;
    final reach = dijkstra(nav.graph, start);
    for (final zone in kHubZones) {
      final gate = seals.toWorld(zone.gate);
      final v = nav.nearestVertex(gate, inComponent: nav.component[start], maxRing: 400)!;
      expect(reach.reaches(v), isTrue, reason: zone.npc);
      expect((nav.positionOf(v) - gate).distance / tile, lessThan(4), reason: zone.npc);
    }
  });

  test('a névoa bloqueia só o jogador, não o chão dos professores', () async {
    final seals = HubSeals(tileWorld: tile)..seal(linkedListPhase.faseId);
    final game = HubGame()
      ..mapData = data
      ..collision = await CollisionMap.build(data)
      ..seals = seals;
    final ilo = npcs['Ilo']!;
    final feet = Rect.fromCenter(center: ilo, width: kFootW, height: kFootH);
    expect(game.walkableForPlayer(feet), isFalse);
    seals.unseal(linkedListPhase.faseId);
    expect(game.walkableForPlayer(feet), game.groundFree(feet));
  });
}
