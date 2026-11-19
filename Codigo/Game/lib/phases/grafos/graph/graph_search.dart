// BFS, DFS e Dijkstra gravados passo a passo, para o Cartógrafo encenar a
// busca.

import 'dart:collection';

import '../../../shared/graph/min_heap.dart';
import 'archipelago_graph.dart';

enum SearchKind {
  bfs('BFS', 'FILA'),
  dfs('DFS', 'PILHA'),
  dijkstra('DIJKSTRA', 'HEAP');

  const SearchKind(this.label, this.frontierLabel);

  final String label;

  /// Nome da estrutura que guarda a fronteira: fila na BFS, pilha na DFS e
  /// fila de prioridade (heap) no Dijkstra.
  final String frontierLabel;

  /// Índice, na lista da fronteira, de quem sai primeiro: o início da fila,
  /// o topo (fim) da pilha, o menor custo (início) do heap.
  int nextIndex(int length) => this == SearchKind.dfs ? length - 1 : 0;
}

/// Um vértice saindo da fronteira: [order] é a posição na ordem de visita,
/// [parent] quem o descobriu (null na origem), [depth] a profundidade na
/// árvore da busca, [cost] o custo acumulado (só no Dijkstra) e [frontier]
/// o conteúdo da fila/pilha/heap logo depois de expandir o vértice (na
/// pilha, o topo é o último; no heap, ordenado do menor custo para o
/// maior, com os custos em [frontierCosts]).
class SearchStep {
  const SearchStep({
    required this.vertex,
    required this.parent,
    required this.order,
    required this.depth,
    required this.frontier,
    this.cost,
    this.frontierCosts = const [],
  });

  final int vertex;
  final int? parent;
  final int order;
  final int depth;
  final List<int> frontier;
  final int? cost;
  final List<int> frontierCosts;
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
  /// busca não chegou lá. Na BFS é um caminho com menos saltos; no
  /// Dijkstra, um caminho de menor custo; na DFS é só *um* caminho.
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
/// objetivo sai da fronteira. O Dijkstra usa [weightOf] (1 por aresta se
/// omitido).
SearchTrace runSearch(
  ArchipelagoGraph graph,
  SearchKind kind,
  int source, {
  int? goal,
  int Function(int from, int to)? weightOf,
}) {
  return switch (kind) {
    SearchKind.bfs => _bfs(graph, source, goal),
    SearchKind.dfs => _dfs(graph, source, goal),
    SearchKind.dijkstra => _dijkstra(
      graph,
      source,
      goal,
      weightOf ?? (_, _) => 1,
    ),
  };
}

/// Custo do caminho [path] somando [weightOf] de cada salto.
int pathCost(List<int> path, int Function(int from, int to) weightOf) {
  var total = 0;
  for (var i = 0; i + 1 < path.length; i++) {
    total += weightOf(path[i], path[i + 1]);
  }
  return total;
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
        frontier: List.unmodifiable(_dedupeStack(stack, visited)),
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

/// A pilha como o jogador a lê: sem os já visitados e, quando um vértice
/// foi empilhado mais de uma vez, só a cópia mais perto do topo (a que vai
/// sair primeiro).
List<int> _dedupeStack(List<int> stack, Set<int> visited) {
  final seen = <int>{};
  final top = <int>[];
  for (final v in stack.reversed) {
    if (visited.contains(v) || !seen.add(v)) continue;
    top.add(v);
  }
  return top.reversed.toList();
}

/// Dijkstra com fila de prioridade ([MinHeap], o mesmo do Dijkstra
/// compartilhado do hub). Empates saem na ordem em que entraram, para a
/// busca na tela ser previsível.
SearchTrace _dijkstra(
  ArchipelagoGraph graph,
  int source,
  int? goal,
  int Function(int from, int to) weightOf,
) {
  final best = <int, int>{source: 0};
  final parent = <int, int?>{source: null};
  final depth = <int, int>{source: 0};
  final done = <int>{};
  final heap = MinHeap();
  final steps = <SearchStep>[];
  final pushedAt = <int, int>{source: 0};
  var pushes = 0;

  double priority(int cost) => cost + (pushes++) * 1e-6;
  heap.push(source, priority(0));

  while (heap.isNotEmpty) {
    final vertex = heap.pop();
    if (!done.add(vertex)) continue;
    if (vertex != goal) {
      for (final next in graph.neighbors(vertex)) {
        if (done.contains(next)) continue;
        final alt = best[vertex]! + weightOf(vertex, next);
        final known = best[next];
        if (known != null && alt >= known) continue;
        best[next] = alt;
        parent[next] = vertex;
        depth[next] = depth[vertex]! + 1;
        pushedAt[next] = pushes;
        heap.push(next, priority(alt));
      }
    }
    final waiting = [
      for (final v in best.keys)
        if (!done.contains(v)) v,
    ]..sort((p, q) {
        final byCost = best[p]!.compareTo(best[q]!);
        return byCost != 0 ? byCost : pushedAt[p]!.compareTo(pushedAt[q]!);
      });
    steps.add(
      SearchStep(
        vertex: vertex,
        parent: parent[vertex],
        order: steps.length,
        depth: depth[vertex]!,
        cost: best[vertex],
        frontier: List.unmodifiable(waiting),
        frontierCosts: List.unmodifiable([for (final v in waiting) best[v]!]),
      ),
    );
    if (vertex == goal) break;
  }
  return SearchTrace(
    kind: SearchKind.dijkstra,
    source: source,
    goal: goal,
    steps: steps,
    parent: {for (final s in steps) s.vertex: s.parent},
  );
}
