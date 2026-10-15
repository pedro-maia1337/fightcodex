// Executa ações do golpe depois de um atraso.

class StrikeScheduler {
  final List<(double, void Function())> _items = [];

  void after(double delay, void Function() action) {
    _items.add((delay, action));
  }

  void clear() => _items.clear();

  void update(double dt) {
    if (_items.isEmpty) {
      return;
    }
    final due = <void Function()>[];
    for (var i = _items.length - 1; i >= 0; i--) {
      final (remaining, action) = _items[i];
      if (remaining - dt <= 0) {
        due.add(action);
        _items.removeAt(i);
      } else {
        _items[i] = (remaining - dt, action);
      }
    }
    for (final action in due.reversed) {
      action();
    }
  }
}
