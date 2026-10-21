// Heap binário de mínimo: a fila de prioridade do Dijkstra.
//
// Guarda pares (item, prioridade) num vetor onde o pai de i fica em
// (i - 1) ~/ 2. Inserir e remover o menor custam O(log n).

class MinHeap {
  final List<int> _items = [];
  final List<double> _priorities = [];

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;

  double get minPriority => _priorities.first;

  void push(int item, double priority) {
    _items.add(item);
    _priorities.add(priority);
    _siftUp(_items.length - 1);
  }

  int pop() {
    final top = _items.first;
    final lastItem = _items.removeLast();
    final lastPriority = _priorities.removeLast();
    if (_items.isNotEmpty) {
      _items[0] = lastItem;
      _priorities[0] = lastPriority;
      _siftDown(0);
    }
    return top;
  }

  void _siftUp(int i) {
    while (i > 0) {
      final parent = (i - 1) ~/ 2;
      if (_priorities[parent] <= _priorities[i]) return;
      _swap(i, parent);
      i = parent;
    }
  }

  void _siftDown(int i) {
    final n = _items.length;
    while (true) {
      final left = 2 * i + 1;
      final right = left + 1;
      var smallest = i;
      if (left < n && _priorities[left] < _priorities[smallest]) smallest = left;
      if (right < n && _priorities[right] < _priorities[smallest]) smallest = right;
      if (smallest == i) return;
      _swap(i, smallest);
      i = smallest;
    }
  }

  void _swap(int a, int b) {
    final item = _items[a];
    _items[a] = _items[b];
    _items[b] = item;
    final priority = _priorities[a];
    _priorities[a] = _priorities[b];
    _priorities[b] = priority;
  }
}
