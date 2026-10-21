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
}
