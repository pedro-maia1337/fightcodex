// O grafo do arquipélago: cada ilha é um vértice e existe aresta entre duas
// ilhas quando o player consegue pular de uma para a outra.

import 'dart:collection';
import 'dart:math' as math;

/// Uma ilha vista pelo grafo: o centro do chão ([x], [groundY]) e a metade
/// da largura do chão.
class VertexGeometry {
  const VertexGeometry({
    required this.x,
    required this.groundY,
    required this.halfWidth,
  });

  final double x;
  final double groundY;
  final double halfWidth;
}

/// Quando um pulo liga duas ilhas: o vão horizontal entre as bordas do chão
/// e o desnível entre elas. A regra é simétrica para o grafo ser não
/// direcionado (quem sobe também desce).
class ReachRule {
  const ReachRule({required this.maxGap, required this.maxRise});

  final double maxGap;
  final double maxRise;

  bool connects(VertexGeometry a, VertexGeometry b) {
    final gap = (a.x - b.x).abs() - a.halfWidth - b.halfWidth;
    return gap <= maxGap && (a.groundY - b.groundY).abs() <= maxRise;
  }
}

/// Grafo não direcionado e sem pesos. Os vizinhos de cada vértice ficam em
/// ordem da esquerda para a direita, que é a ordem em que a BFS e a DFS os
/// visitam (assim a busca na tela lê como texto).
class ArchipelagoGraph {
  ArchipelagoGraph._(this.vertexCount, this._adjacency);

  factory ArchipelagoGraph.fromGeometry(
    List<VertexGeometry> vertices,
    ReachRule rule,
  ) {
    final adjacency = [for (var i = 0; i < vertices.length; i++) <int>[]];
    for (var a = 0; a < vertices.length; a++) {
      for (var b = a + 1; b < vertices.length; b++) {
        if (rule.connects(vertices[a], vertices[b])) {
          adjacency[a].add(b);
          adjacency[b].add(a);
        }
      }
    }
    for (final list in adjacency) {
      list.sort((p, q) => vertices[p].x.compareTo(vertices[q].x));
    }
    return ArchipelagoGraph._(vertices.length, adjacency);
  }

  /// Grafo com arestas explícitas (para testes).
  factory ArchipelagoGraph.fromEdges(int vertexCount, List<(int, int)> edges) {
    final adjacency = [for (var i = 0; i < vertexCount; i++) <int>[]];
    for (final (a, b) in edges) {
      adjacency[a].add(b);
      adjacency[b].add(a);
    }
    for (final list in adjacency) {
      list.sort();
    }
    return ArchipelagoGraph._(vertexCount, adjacency);
  }

  final int vertexCount;
  final List<List<int>> _adjacency;

  List<int> neighbors(int vertex) => _adjacency[vertex];

  bool hasEdge(int a, int b) => _adjacency[a].contains(b);

  /// Cada aresta uma vez, como (menor, maior).
  Iterable<(int, int)> get edges sync* {
    for (var a = 0; a < vertexCount; a++) {
      for (final b in _adjacency[a]) {
        if (a < b) yield (a, b);
      }
    }
  }

  /// Distância em saltos de [source] até cada vértice alcançável (BFS).
  Map<int, int> distancesFrom(int source) {
    final distance = <int, int>{source: 0};
    final queue = Queue<int>()..add(source);
    while (queue.isNotEmpty) {
      final vertex = queue.removeFirst();
      for (final next in _adjacency[vertex]) {
        if (!distance.containsKey(next)) {
          distance[next] = distance[vertex]! + 1;
          queue.add(next);
        }
      }
    }
    return distance;
  }

  int? distance(int from, int to) => distancesFrom(from)[to];

  /// Maior distância a partir de [source] dentro do seu componente.
  int eccentricity(int source) =>
      distancesFrom(source).values.fold(0, math.max);
}
