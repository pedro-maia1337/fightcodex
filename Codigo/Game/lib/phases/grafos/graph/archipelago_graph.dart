// O grafo do arquipélago: cada ilha é um vértice e existe aresta entre duas
// ilhas quando o player consegue pular de uma para a outra.
//
// No Ato II o vento sopra em círculo em volta do arquipélago e algumas
// arestas viram mão única (grafo direcionado); no Ato III as arestas ganham
// peso (tempestades), e o grafo vira um grafo ponderado para o Dijkstra.

import 'dart:collection';
import 'dart:math' as math;

import '../../../shared/graph/weighted_graph.dart';

/// Uma aresta sem direção, sempre como (menor, maior).
typedef Edge = (int, int);

Edge edgeOf(int a, int b) => a < b ? (a, b) : (b, a);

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
/// e o desnível entre elas. A regra é simétrica (quem sobe também desce); a
/// direção, quando existe, vem do vento ([WindRule]).
class ReachRule {
  const ReachRule({required this.maxGap, required this.maxRise});

  final double maxGap;
  final double maxRise;

  bool connects(VertexGeometry a, VertexGeometry b) {
    final gap = (a.x - b.x).abs() - a.halfWidth - b.halfWidth;
    return gap <= maxGap && (a.groundY - b.groundY).abs() <= maxRise;
  }
}

/// Para que lado uma aresta (menor, maior) pode ser percorrida.
enum EdgeFlow {
  /// Mão dupla.
  both,

  /// Só do vértice menor para o maior.
  forward,

  /// Só do vértice maior para o menor.
  backward,
}

/// Vento circular em volta de ([centerX], [centerY]). Uma aresta que corre
/// junto com o vento (tangente ao círculo) vira mão única a favor dele; as
/// que cruzam o vento (radiais, entre os anéis) continuam de mão dupla.
class WindRule {
  const WindRule({
    required this.centerX,
    required this.centerY,
    required this.clockwise,
    this.oneWayThreshold = 0.35,
  });

  final double centerX;
  final double centerY;

  /// Sentido horário na tela (y para baixo), o mesmo das órbitas com
  /// velocidade angular positiva.
  final bool clockwise;

  /// Cosseno mínimo entre a aresta e o vento para ela virar mão única.
  final double oneWayThreshold;

  /// Direção do vento no ponto ([x], [y]), normalizada.
  (double, double) windAt(double x, double y) {
    final rx = x - centerX;
    final ry = y - centerY;
    final length = math.sqrt(rx * rx + ry * ry);
    if (length < 1e-6) return (0, 0);
    final s = clockwise ? 1.0 : -1.0;
    return (-ry / length * s, rx / length * s);
  }

  /// Fluxo da aresta entre [a] (vértice menor) e [b] (vértice maior).
  EdgeFlow flowOf(VertexGeometry a, VertexGeometry b) {
    final dx = b.x - a.x;
    final dy = b.groundY - a.groundY;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length < 1e-6) return EdgeFlow.both;
    final (wx, wy) = windAt((a.x + b.x) / 2, (a.groundY + b.groundY) / 2);
    final along = (dx * wx + dy * wy) / length;
    if (along > oneWayThreshold) return EdgeFlow.forward;
    if (along < -oneWayThreshold) return EdgeFlow.backward;
    return EdgeFlow.both;
  }
}

/// Grafo sem pesos, direcionado ou não. Os vizinhos de saída de cada
/// vértice ficam em ordem da esquerda para a direita, que é a ordem em que
/// a BFS e a DFS os visitam (assim a busca na tela lê como texto).
class ArchipelagoGraph {
  ArchipelagoGraph._(this.vertexCount, this._out, this._flow);

  factory ArchipelagoGraph.fromGeometry(
    List<VertexGeometry> vertices,
    ReachRule rule, {
    WindRule? wind,
    Set<Edge> blocked = const {},
  }) {
    final out = [for (var i = 0; i < vertices.length; i++) <int>[]];
    final flow = <Edge, EdgeFlow>{};
    for (var a = 0; a < vertices.length; a++) {
      for (var b = a + 1; b < vertices.length; b++) {
        if (!rule.connects(vertices[a], vertices[b])) continue;
        if (blocked.contains((a, b))) continue;
        final f = wind?.flowOf(vertices[a], vertices[b]) ?? EdgeFlow.both;
        flow[(a, b)] = f;
        if (f != EdgeFlow.backward) out[a].add(b);
        if (f != EdgeFlow.forward) out[b].add(a);
      }
    }
    for (final list in out) {
      list.sort((p, q) => vertices[p].x.compareTo(vertices[q].x));
    }
    return ArchipelagoGraph._(vertices.length, out, flow);
  }

  /// Grafo com arestas explícitas (para testes). [edges] são de mão
  /// dupla; [oneWay] são de mão única, de `$1` para `$2`.
  factory ArchipelagoGraph.fromEdges(
    int vertexCount,
    List<(int, int)> edges, {
    List<(int, int)> oneWay = const [],
  }) {
    final out = [for (var i = 0; i < vertexCount; i++) <int>[]];
    final flow = <Edge, EdgeFlow>{};
    for (final (a, b) in edges) {
      out[a].add(b);
      out[b].add(a);
      flow[edgeOf(a, b)] = EdgeFlow.both;
    }
    for (final (from, to) in oneWay) {
      out[from].add(to);
      flow[edgeOf(from, to)] = from < to ? EdgeFlow.forward : EdgeFlow.backward;
    }
    for (final list in out) {
      list.sort();
    }
    return ArchipelagoGraph._(vertexCount, out, flow);
  }

  final int vertexCount;
  final List<List<int>> _out;
  final Map<Edge, EdgeFlow> _flow;

  /// Vizinhos de saída: para onde dá para pular a partir de [vertex].
  List<int> neighbors(int vertex) => _out[vertex];

  /// Existe caminho direto de [from] para [to] (respeitando o vento).
  bool hasEdge(int from, int to) => _out[from].contains(to);

  /// Existe ligação entre [a] e [b] em qualquer sentido.
  bool linked(int a, int b) => _flow.containsKey(edgeOf(a, b));

  /// Alguma aresta é de mão única.
  bool get isDirected => _flow.values.any((f) => f != EdgeFlow.both);

  /// Cada ligação uma vez, como (menor, maior).
  Iterable<Edge> get edges => _flow.keys;

  EdgeFlow flowOf(Edge edge) => _flow[edge] ?? EdgeFlow.both;

  /// Grau de [vertex]: quantas ilhas estão ligadas a ela, em qualquer
  /// sentido.
  int degree(int vertex) {
    var count = 0;
    for (final (a, b) in _flow.keys) {
      if (a == vertex || b == vertex) count++;
    }
    return count;
  }

  /// Caminho com menos saltos de [from] até [to] (vazio se não há).
  List<int> shortestPath(int from, int to) {
    final parent = <int, int?>{from: null};
    final queue = Queue<int>()..add(from);
    while (queue.isNotEmpty) {
      final v = queue.removeFirst();
      if (v == to) break;
      for (final n in _out[v]) {
        if (parent.containsKey(n)) continue;
        parent[n] = v;
        queue.add(n);
      }
    }
    if (!parent.containsKey(to)) return const [];
    final path = <int>[];
    int? at = to;
    while (at != null) {
      path.add(at);
      at = parent[at];
    }
    return path.reversed.toList();
  }

  /// Distância em saltos de [source] até cada vértice alcançável (BFS
  /// pelas arestas de saída).
  Map<int, int> distancesFrom(int source) {
    final distance = <int, int>{source: 0};
    final queue = Queue<int>()..add(source);
    while (queue.isNotEmpty) {
      final vertex = queue.removeFirst();
      for (final next in _out[vertex]) {
        if (!distance.containsKey(next)) {
          distance[next] = distance[vertex]! + 1;
          queue.add(next);
        }
      }
    }
    return distance;
  }

  int? distance(int from, int to) => distancesFrom(from)[to];

  /// Maior distância a partir de [source] dentro do que ela alcança.
  int eccentricity(int source) =>
      distancesFrom(source).values.fold(0, math.max);

  /// O mesmo grafo como [WeightedGraph] (o do Dijkstra compartilhado), com
  /// o peso de cada aresta dado por [weightOf]. Só para grafos de mão
  /// dupla: o [WeightedGraph] não é direcionado.
  WeightedGraph<int> weighted(int Function(Edge edge) weightOf) {
    assert(!isDirected, 'o WeightedGraph compartilhado não é direcionado');
    final graph = WeightedGraph<int>();
    for (var v = 0; v < vertexCount; v++) {
      graph.addVertex(v);
    }
    for (final edge in edges) {
      graph.addEdge(edge.$1, edge.$2, weightOf(edge).toDouble());
    }
    return graph;
  }
}
