import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/archipelago_graph.dart';
import 'package:linked_list_first_phase/phases/grafos/graph/graph_search.dart';

void main() {
  // 0 - 1 - 2 - 3
  //  \         /
  //   4 ----- 5
  final graph = ArchipelagoGraph.fromEdges(6, [
    (0, 1),
    (1, 2),
    (2, 3),
    (0, 4),
    (4, 5),
    (5, 3),
  ]);

  test('BFS visits by layers and finds a shortest path', () {
    final trace = runSearch(graph, SearchKind.bfs, 0, goal: 3);
    expect(trace.steps.map((s) => s.vertex), [0, 1, 4, 2, 5, 3]);
    expect(trace.steps.map((s) => s.depth), [0, 1, 1, 2, 2, 3]);
    expect(trace.steps.first.frontier, [1, 4]);
    expect(trace.pathTo(3).length - 1, graph.distance(0, 3));
  });

  test('DFS dives first and its path need not be the shortest', () {
    final g = ArchipelagoGraph.fromEdges(5, [
      (0, 1),
      (1, 2),
      (2, 3),
      (3, 4),
      (0, 4),
    ]);
    final trace = runSearch(g, SearchKind.dfs, 0, goal: 4);
    expect(trace.steps.map((s) => s.vertex), [0, 1, 2, 3, 4]);
    expect(trace.pathTo(4), [0, 1, 2, 3, 4]);
    expect(g.distance(0, 4), 1);
    // A pilha guarda o 4 desde o começo; o topo é o fim da lista.
    expect(trace.steps.first.frontier, [4, 1]);
  });

  test('DFS order matches the recursive one', () {
    final trace = runSearch(graph, SearchKind.dfs, 0);
    expect(trace.steps.map((s) => s.vertex), [0, 1, 2, 3, 5, 4]);
    expect(trace.parent[4], 5);
  });

  test('reach rule links islands within a jump', () {
    const rule = ReachRule(maxGap: 100, maxRise: 150);
    const a = VertexGeometry(x: 0, groundY: 0, halfWidth: 50);
    expect(
      rule.connects(
        a,
        const VertexGeometry(x: 190, groundY: 100, halfWidth: 50),
      ),
      isTrue,
    );
    expect(
      rule.connects(a, const VertexGeometry(x: 210, groundY: 0, halfWidth: 50)),
      isFalse,
    );
    expect(
      rule.connects(a, const VertexGeometry(x: 0, groundY: 200, halfWidth: 50)),
      isFalse,
    );
  });

  test('wind makes tangential edges one-way and keeps radial ones', () {
    const wind = WindRule(centerX: 0, centerY: 0, clockwise: true);
    // Em cima do centro, o vento horário (y para baixo) sopra para a direita.
    const left = VertexGeometry(x: -50, groundY: -300, halfWidth: 40);
    const right = VertexGeometry(x: 50, groundY: -300, halfWidth: 40);
    expect(wind.flowOf(left, right), EdgeFlow.forward);
    expect(wind.flowOf(right, left), EdgeFlow.backward);
    const inner = VertexGeometry(x: 0, groundY: -150, halfWidth: 40);
    expect(wind.flowOf(inner, left), EdgeFlow.both);

    final graph = ArchipelagoGraph.fromGeometry(
      [left, right, inner],
      const ReachRule(maxGap: 300, maxRise: 300),
      wind: wind,
    );
    expect(graph.isDirected, isTrue);
    expect(graph.hasEdge(0, 1), isTrue);
    expect(graph.hasEdge(1, 0), isFalse);
    expect(graph.linked(1, 0), isTrue);
    expect(graph.degree(0), 2);
    expect(graph.distance(1, 0), 2);
  });

  test('BFS follows one-way edges only forwards', () {
    final g = ArchipelagoGraph.fromEdges(3, [(1, 2)], oneWay: [(0, 1)]);
    expect(g.distance(0, 2), 2);
    expect(g.distance(2, 0), isNull);
    expect(g.flowOf((0, 1)), EdgeFlow.forward);
  });

  test('Dijkstra avoids the stormy short path and keeps the heap sorted', () {
    // 0 - 3 é direto mas pesa 5; 0 - 1 - 2 - 3 custa 3.
    final g = ArchipelagoGraph.fromEdges(4, [(0, 1), (1, 2), (2, 3), (0, 3)]);
    int weight(int a, int b) => edgeOf(a, b) == (0, 3) ? 5 : 1;
    final trace = runSearch(
      g,
      SearchKind.dijkstra,
      0,
      goal: 3,
      weightOf: weight,
    );
    expect(trace.pathTo(3), [0, 1, 2, 3]);
    expect(trace.steps.last.cost, 3);
    expect(pathCost(trace.pathTo(3), weight), 3);
    expect(trace.steps.first.frontier, [1, 3]);
    expect(trace.steps.first.frontierCosts, [1, 5]);
    for (final step in trace.steps) {
      final costs = step.frontierCosts;
      for (var i = 1; i < costs.length; i++) {
        expect(costs[i], greaterThanOrEqualTo(costs[i - 1]));
      }
    }

    final weighted = g.weighted((e) => weight(e.$1, e.$2));
    expect(weighted.edgeCount, 4);
  });

  test('the DFS stack shows each vertex once, nearest the top', () {
    final trace = runSearch(graph, SearchKind.dfs, 0);
    for (final step in trace.steps) {
      expect(step.frontier.toSet().length, step.frontier.length);
    }
  });
}
