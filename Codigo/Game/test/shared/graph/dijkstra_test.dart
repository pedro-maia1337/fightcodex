import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/shared/graph/dijkstra.dart';
import 'package:linked_list_first_phase/shared/graph/min_heap.dart';
import 'package:linked_list_first_phase/shared/graph/weighted_graph.dart';

void main() {
  group('MinHeap', () {
    test('sai sempre o de menor prioridade', () {
      final rng = Random(7);
      final heap = MinHeap();
      final priorities = [for (var i = 0; i < 200; i++) rng.nextDouble() * 100];
      for (var i = 0; i < priorities.length; i++) {
        heap.push(i, priorities[i]);
      }
      final out = <double>[];
      while (heap.isNotEmpty) {
        out.add(heap.minPriority);
        heap.pop();
      }
      expect(out, [...priorities]..sort());
    });
  });

  group('dijkstra', () {
    late WeightedGraph<String> g;
    setUp(() {
      g = WeightedGraph<String>();
      for (final name in ['A', 'B', 'C', 'D', 'E']) {
        g.addVertex(name);
      }
      g
        ..addEdge(0, 1, 4)
        ..addEdge(0, 2, 1)
        ..addEdge(2, 1, 2)
        ..addEdge(1, 3, 1)
        ..addEdge(2, 3, 5);
    });

    test('acha o menor caminho, não o de menos arestas', () {
      final paths = dijkstra(g, 0);
      expect(paths.distanceTo(3), 4);
      expect(paths.pathTo(3).map(g.valueOf), ['A', 'C', 'B', 'D']);
      expect(paths.pathFrom(3).map(g.valueOf), ['D', 'B', 'C', 'A']);
      expect(paths.previousOf(0), isNull);
    });

    test('vértice sem caminho fica com distância infinita', () {
      final paths = dijkstra(g, 0);
      expect(paths.reaches(4), isFalse);
      expect(paths.distanceTo(4), double.infinity);
      expect(paths.pathTo(4), isEmpty);
    });

    test('com destino, para assim que ele sai da fila', () {
      final full = dijkstra(g, 0);
      final early = dijkstra(g, 0, target: 2);
      expect(early.distanceTo(2), 1);
      expect(early.visited, lessThan(full.visited));
    });

    test('componentes conexas', () {
      final c = g.connectedComponents();
      expect(c.sublist(0, 4).toSet(), hasLength(1));
      expect(c[4], isNot(c[0]));
      expect(g.edgeCount, 5);
    });

    test('bate com Bellman-Ford em grafos aleatórios', () {
      final rng = Random(42);
      for (var round = 0; round < 25; round++) {
        final n = 30 + rng.nextInt(30);
        final graph = WeightedGraph<int>();
        for (var i = 0; i < n; i++) {
          graph.addVertex(i);
        }
        final edges = <(int, int, double)>[];
        for (var e = 0; e < n * 2; e++) {
          final a = rng.nextInt(n);
          final b = rng.nextInt(n);
          if (a == b) continue;
          final w = (rng.nextInt(20) + 1).toDouble();
          graph.addEdge(a, b, w);
          edges.add((a, b, w));
        }

        final source = rng.nextInt(n);
        final expected = List<double>.filled(n, double.infinity)..[source] = 0;
        for (var i = 0; i < n - 1; i++) {
          for (final (a, b, w) in edges) {
            if (expected[a] + w < expected[b]) expected[b] = expected[a] + w;
            if (expected[b] + w < expected[a]) expected[a] = expected[b] + w;
          }
        }

        final paths = dijkstra(graph, source);
        for (var v = 0; v < n; v++) {
          expect(paths.distanceTo(v), expected[v], reason: 'rodada $round, vértice $v');
          if (!paths.reaches(v)) continue;
          final path = paths.pathTo(v);
          expect(path.first, source);
          var sum = 0.0;
          for (var i = 1; i < path.length; i++) {
            sum += graph.neighbors(path[i - 1]).where((e) => e.to == path[i]).map((e) => e.weight).reduce(min);
          }
          expect(sum, expected[v]);
        }
      }
    });
  });
}
