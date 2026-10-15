// Busca binária que escolhe a folha da árvore onde o golpe termina.

import '../config/tree_layout_config.dart';

int searchLeafIndex(List<TreeNodeLayout> nodes, double targetX) {
  final byIndex = {for (final n in nodes) n.index: n};
  var current = byIndex[0]!;
  while (true) {
    final left = byIndex[current.index * 2 + 1];
    final right = byIndex[current.index * 2 + 2];
    if (left == null && right == null) {
      return current.index;
    }
    current = right == null || (left != null && targetX < current.x)
        ? left!
        : right;
  }
}
