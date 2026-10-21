// Grafo ponderado e não direcionado, guardado em lista de adjacência.
//
// Cada vértice é um índice (0, 1, 2...) e carrega um valor do tipo [T]
// (no hub, a posição no mundo). As arestas têm peso, que precisa ser
// não negativo para o Dijkstra funcionar.

class GraphEdge {
  const GraphEdge(this.to, this.weight);

  final int to;
  final double weight;
}

class WeightedGraph<T> {
  final List<T> _values = [];
  final List<List<GraphEdge>> _adjacency = [];
  int _edgeCount = 0;

  int get vertexCount => _values.length;

  int get edgeCount => _edgeCount;

  int addVertex(T value) {
    _values.add(value);
    _adjacency.add([]);
    return _values.length - 1;
  }

  T valueOf(int vertex) => _values[vertex];

  void addEdge(int a, int b, double weight) {
    assert(weight >= 0, 'Dijkstra não aceita peso negativo');
    assert(a != b, 'laço não faz sentido num mapa');
    _adjacency[a].add(GraphEdge(b, weight));
    _adjacency[b].add(GraphEdge(a, weight));
    _edgeCount++;
  }

  List<GraphEdge> neighbors(int vertex) => _adjacency[vertex];

  List<int> connectedComponents() {
    final label = List<int>.filled(vertexCount, -1);
    var next = 0;
    final queue = <int>[];
    for (var start = 0; start < vertexCount; start++) {
      if (label[start] >= 0) continue;
      label[start] = next;
      queue
        ..clear()
        ..add(start);
      for (var head = 0; head < queue.length; head++) {
        for (final edge in _adjacency[queue[head]]) {
          if (label[edge.to] >= 0) continue;
          label[edge.to] = next;
          queue.add(edge.to);
        }
      }
      next++;
    }
    return label;
  }
}
