import 'dart:io';

import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/collision_map.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/map/hub_map.dart';
import 'package:linked_list_first_phase/hub/map/hub_places.dart';
import 'package:linked_list_first_phase/hub/map_data.dart';
import 'package:linked_list_first_phase/shared/graph/dijkstra.dart';

List<(String, double, double)> npcSpawns() {
  final insert = RegExp(r"INSERT INTO npc[^;]*VALUES\s*\('[^']*',\s*'([^']+)',\s*(-?[\d.]+),\s*(-?[\d.]+)\)");
  return [
    for (final file in Directory('assets/database/migrations').listSync().whereType<File>())
      for (final m in insert.allMatches(file.readAsStringSync()))
        (m[1]!, double.parse(m[2]!), double.parse(m[3]!)),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('todo lugar e professor do mapa é alcançável a partir do início', () async {
    final data = await MapData.load('assets/hub/map_data.json', Images(prefix: 'assets/hub/'));
    final game = HubGame()
      ..mapData = data
      ..collision = await CollisionMap.build(data);
    final nav = buildHubNavGraph(data, game.groundFree);
    final tile = data.tileWidth * kMapScale;

    expect(nav.graph.vertexCount, greaterThan(1000));

    final spawn = Offset(kStartTileX * tile, kStartTileY * tile - kFootH / 2);
    final start = nav.nearestVertex(spawn)!;
    final reach = dijkstra(nav.graph, start);
    final component = nav.component[start];

    final problems = <String>[];
    void expectReachable(String name, Offset target) {
      final v = nav.nearestVertex(target, inComponent: component, maxRing: 400);
      if (v == null || !reach.reaches(v)) {
        problems.add('$name: sem caminho');
        return;
      }
      final gap = (nav.positionOf(v) - target).distance / tile;
      if (gap >= 3) {
        final p = nav.positionOf(v) / tile;
        problems.add('$name: chão alcançável mais perto a ${gap.toStringAsFixed(1)} tiles, em (${p.dx}, ${p.dy})');
      }
    }

    for (final place in kHubPlaces) {
      expectReachable(place.name, Offset(place.tileX * tile, place.tileY * tile));
    }

    final npcs = npcSpawns();
    expect(npcs.map((n) => n.$1), containsAll(kNpcFaces.keys));
    for (final (name, x, y) in npcs) {
      expectReachable(name, Offset(x * tile, y * tile));
    }
    expect(problems, isEmpty);
  });
}
