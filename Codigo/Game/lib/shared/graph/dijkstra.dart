// Algoritmo de Dijkstra: menor caminho de uma origem para todos os vértices.

import 'dart:typed_data';

import 'min_heap.dart';
import 'weighted_graph.dart';

class ShortestPaths {
  ShortestPaths._(this.source, this._distance, this._previous, this.visited);

  final int source;
  final Float64List _distance;
  final Int32List _previous;

  final int visited;

  bool reaches(int vertex) => _distance[vertex].isFinite;

  double distanceTo(int vertex) => _distance[vertex];

  int? previousOf(int vertex) {
    final p = _previous[vertex];
    return p < 0 ? null : p;
  }

  List<int> pathFrom(int vertex) {
    if (!reaches(vertex)) return const [];
    final path = <int>[vertex];
    var v = vertex;
    while (_previous[v] >= 0) {
      v = _previous[v];
      path.add(v);
    }
    return path;
  }

  List<int> pathTo(int vertex) => pathFrom(vertex).reversed.toList();
}

ShortestPaths dijkstra<T>(WeightedGraph<T> graph, int source, {int? target}) {
  final n = graph.vertexCount;
  final distance = Float64List(n)..fillRange(0, n, double.infinity);
  final previous = Int32List(n)..fillRange(0, n, -1);
  final done = Uint8List(n);
  final queue = MinHeap();
  var visited = 0;

  distance[source] = 0;
  queue.push(source, 0);

  while (queue.isNotEmpty) {
    final d = queue.minPriority;
    final u = queue.pop();
    if (done[u] != 0 || d > distance[u]) continue;
    done[u] = 1;
    visited++;
    if (u == target) break;

    for (final edge in graph.neighbors(u)) {
      final alt = d + edge.weight;
      if (alt < distance[edge.to]) {
        distance[edge.to] = alt;
        previous[edge.to] = u;
        queue.push(edge.to, alt);
      }
    }
  }
  return ShortestPaths._(source, distance, previous, visited);
}
