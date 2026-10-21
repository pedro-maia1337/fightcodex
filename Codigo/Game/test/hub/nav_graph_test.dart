import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/map/hub_navigator.dart';
import 'package:linked_list_first_phase/hub/map/nav_graph.dart';
import 'package:linked_list_first_phase/shared/graph/dijkstra.dart';

HubNavGraph grid(bool Function(int c, int r) blocked) => HubNavGraph.build(
      bounds: const Rect.fromLTWH(0, 0, 9, 9),
      step: 1,
      walkable: (p) => !blocked(p.dx.round(), p.dy.round()),
    );

void main() {
  test('campo aberto: 8 vizinhos, diagonal com peso √2', () {
    final nav = grid((c, r) => false);
    expect(nav.graph.vertexCount, 100);
    expect(nav.graph.edgeCount, 180 + 162);
    final a = nav.nearestVertex(Offset.zero)!;
    final b = nav.nearestVertex(const Offset(9, 9))!;
    expect(dijkstra(nav.graph, a).distanceTo(b), closeTo(9 * sqrt2, 1e-9));
  });

  test('a rota contorna a parede pela única passagem', () {
    final nav = grid((c, r) => c == 5 && r < 9);
    final a = nav.nearestVertex(Offset.zero)!;
    final b = nav.nearestVertex(const Offset(9, 0))!;
    final paths = dijkstra(nav.graph, a);
    expect(paths.reaches(b), isTrue);
    final path = paths.pathTo(b).map(nav.positionOf).toList();
    expect(path.any((p) => p == const Offset(5, 9)), isTrue);
    expect(path.where((p) => p.dx == 5).every((p) => p.dy == 9), isTrue);
  });

  test('diagonal não corta quina', () {
    final nav = grid((c, r) => (c == 1 && r == 0) || (c == 0 && r == 1));
    final corner = nav.nearestVertex(Offset.zero)!;
    expect(nav.positionOf(corner), Offset.zero);
    expect(nav.graph.neighbors(corner), isEmpty);
    final inside = nav.nearestVertex(const Offset(5, 5))!;
    expect(nav.component[corner], isNot(nav.component[inside]));
  });

  test('vértice mais próximo respeita a componente', () {
    final nav = grid((c, r) => (c == 1 && r == 0) || (c == 0 && r == 1));
    final inside = nav.nearestVertex(const Offset(5, 5))!;
    final near = nav.nearestVertex(const Offset(0.2, 0.2), inComponent: nav.component[inside])!;
    expect(nav.positionOf(near), isNot(Offset.zero));
    expect((nav.positionOf(near) - Offset.zero).distance, lessThanOrEqualTo(sqrt2 * 2));
  });

  test('suavizar tira os degraus sem atravessar parede', () {
    final open = grid((c, r) => false);
    final stairs = [for (var i = 0; i <= 9; i++) ...[Offset(i.toDouble(), i.toDouble()), if (i < 9) Offset(i + 1.0, i.toDouble())]];
    expect(open.smooth(stairs), [Offset.zero, const Offset(9, 9)]);

    final walled = grid((c, r) => c == 5 && r < 9);
    final a = walled.nearestVertex(Offset.zero)!;
    final b = walled.nearestVertex(const Offset(9, 0))!;
    final route = walled.smooth(dijkstra(walled.graph, a).pathTo(b).map(walled.positionOf).toList());
    expect(route.length, greaterThan(2));
    for (var i = 1; i < route.length; i++) {
      expect(walled.lineOfSight(route[i - 1], route[i]), isTrue);
    }
  });

  group('HubNavigator', () {
    test('acompanha o jogador e avisa a chegada', () {
      final nav = grid((c, r) => c == 5 && r < 9);
      final arrivals = <String>[];
      final navigator = HubNavigator(nav, unitsPerMeter: 1, onArrive: (d) => arrivals.add(d.label));

      var player = const Offset(0, 0);
      navigator.navigateTo(NavDestination.point(const Offset(9, 0)), player);
      expect(navigator.active, isTrue);
      expect(navigator.route.first, player);
      expect(navigator.route.last, const Offset(9, 0));
      expect(navigator.remainingMeters, greaterThan(20));
      final before = navigator.remainingMeters;

      player = const Offset(0, 5);
      navigator.update(0.1, player);
      expect(navigator.route.first, player);
      expect(navigator.remainingMeters, lessThan(before));

      navigator.update(0.1, const Offset(9, 0.5));
      expect(arrivals, ['PONTO MARCADO']);
      expect(navigator.active, isFalse);
      expect(navigator.route, isEmpty);
      expect(navigator.arrived, 'PONTO MARCADO');

      navigator.update(kArrivalNoticeSeconds + 0.1, const Offset(9, 0.5));
      expect(navigator.arrived, isNull);
    });

    test('destino dentro de área fechada vai até o ponto alcançável mais perto', () {
      final nav = grid((c, r) => (c >= 6 && c <= 8 && r >= 6 && r <= 8) && !(c == 7 && r == 7));
      final navigator = HubNavigator(nav, unitsPerMeter: 1);
      navigator.navigateTo(NavDestination.point(const Offset(7, 7)), Offset.zero);
      expect(navigator.active, isTrue);
      expect(navigator.goal, isNot(const Offset(7, 7)));
      expect((navigator.goal! - const Offset(7, 7)).distance, lessThanOrEqualTo(2 * sqrt2));
    });
  });
}
