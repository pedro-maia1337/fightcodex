// BFS e DFS gravadas passo a passo, para o Cartógrafo encenar a busca.

import 'dart:collection';

import 'archipelago_graph.dart';

enum SearchKind {
  bfs('BFS', 'FILA'),
  dfs('DFS', 'PILHA');

  const SearchKind(this.label, this.frontierLabel);

  final String label;

  /// Nome da estrutura que guarda a fronteira: fila na BFS, pilha na DFS.
  final String frontierLabel;
}

/// Um vértice saindo da fronteira: [order] é a posição na ordem de visita,
/// [parent] quem o descobriu (null na origem), [depth] a profundidade na
/// árvore da busca e [frontier] o conteúdo da fila/pilha logo depois de
/// expandir o vértice (na pilha, o topo é o último elemento).
class SearchStep {
  const SearchStep({
    required this.vertex,
    required this.parent,
    required this.order,
    required this.depth,
    required this.frontier,
  });

  final int vertex;
  final int? parent;
  final int order;
  final int depth;
  final List<int> frontier;
}

class SearchTrace {
  SearchTrace({
    required this.kind,
    required this.source,
    required this.goal,
    required this.steps,
    required this.parent,
  });

  final SearchKind kind;
  final int source;
  final int? goal;
  final List<SearchStep> steps;

  /// Árvore da busca: quem descobriu cada vértice visitado.
  final Map<int, int?> parent;

  bool get foundGoal => goal != null && parent.containsKey(goal);

  /// Caminho da origem até [target] pela árvore da busca, ou vazio se a
  /// busca não chegou lá. Na BFS é sempre um caminho mínimo; na DFS é só
  /// *um* caminho.
  List<int> pathTo(int target) {
    if (!parent.containsKey(target)) return const [];
    final path = <int>[];
    int? at = target;
    while (at != null) {
      path.add(at);
      at = parent[at];
    }
    return path.reversed.toList();
  }
}

/// Roda a busca [kind] a partir de [source]. Com [goal], para assim que o
/// objetivo sai da fronteira.
SearchTrace runSearch(
  ArchipelagoGraph graph,
  SearchKind kind,
  int source, {
  int? goal,
}) {
  return switch (kind) {
    SearchKind.bfs => _bfs(graph, source, goal),
    SearchKind.dfs => _dfs(graph, source, goal),
  };
}

SearchTrace _bfs(ArchipelagoGraph graph, int source, int? goal) {
  final parent = <int, int?>{source: null};
  final depth = <int, int>{source: 0};
  final queue = Queue<int>()..add(source);
  final steps = <SearchStep>[];

  while (queue.isNotEmpty) {
    final vertex = queue.removeFirst();
    if (vertex != goal) {
      for (final next in graph.neighbors(vertex)) {
        if (parent.containsKey(next)) continue;
        parent[next] = vertex;
        depth[next] = depth[vertex]! + 1;
        queue.add(next);
      }
    }
    steps.add(
      SearchStep(
        vertex: vertex,
        parent: parent[vertex],
        order: steps.length,
        depth: depth[vertex]!,
        frontier: List.unmodifiable(queue),
      ),
    );
    if (vertex == goal) break;
  }
  return SearchTrace(
    kind: SearchKind.bfs,
    source: source,
    goal: goal,
    steps: steps,
    parent: {for (final s in steps) s.vertex: s.parent},
  );
}

/// DFS iterativa com a mesma ordem da recursiva: os vizinhos entram na
/// pilha de trás para frente, um vértice só é visitado ao sair da pilha e
/// o pai é quem o empilhou por último.
SearchTrace _dfs(ArchipelagoGraph graph, int source, int? goal) {
  final visited = <int>{};
  final pushedBy = <int, int?>{source: null};
  final depth = <int, int>{source: 0};
  final stack = <int>[source];
  final steps = <SearchStep>[];
  final parent = <int, int?>{};

  while (stack.isNotEmpty) {
    final vertex = stack.removeLast();
    if (!visited.add(vertex)) continue;
    parent[vertex] = pushedBy[vertex];
    if (vertex != goal) {
      for (final next in graph.neighbors(vertex).reversed) {
        if (visited.contains(next)) continue;
        pushedBy[next] = vertex;
        depth[next] = depth[vertex]! + 1;
        stack.add(next);
      }
    }
    steps.add(
      SearchStep(
        vertex: vertex,
        parent: parent[vertex],
        order: steps.length,
        depth: depth[vertex]!,
        frontier: List.unmodifiable(stack.where((v) => !visited.contains(v))),
      ),
    );
    if (vertex == goal) break;
  }
  return SearchTrace(
    kind: SearchKind.dfs,
    source: source,
    goal: goal,
    steps: steps,
    parent: parent,
  );
}
