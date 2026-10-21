// Grafo de navegação do hub.
//
// O chão é amostrado numa grade de pontos a cada [HubNavGraph.step] unidades
// do mundo. Cada ponto onde os pés do jogador cabem vira um vértice, ligado
// aos 8 vizinhos livres: peso [step] na reta e step·√2 na diagonal. Uma
// diagonal só existe se as duas vizinhas retas também forem livres, para a
// rota não cortar quina de prédio.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../shared/graph/weighted_graph.dart';

class HubNavGraph {
  HubNavGraph._(
    this._cellVertex, {
    required this.graph,
    required this.origin,
    required this.step,
    required this.cols,
    required this.rows,
    required this.component,
  });

  final WeightedGraph<Offset> graph;

  final Offset origin;
  final double step;
  final int cols;
  final int rows;

  final Int32List _cellVertex;

  final List<int> component;

  static HubNavGraph build({
    required Rect bounds,
    required double step,
    required bool Function(Offset point) walkable,
  }) {
    final cols = (bounds.width / step).floor() + 1;
    final rows = (bounds.height / step).floor() + 1;
    final origin = bounds.topLeft;
    final cellVertex = Int32List(cols * rows)..fillRange(0, cols * rows, -1);
    final graph = WeightedGraph<Offset>();

    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final p = Offset(origin.dx + c * step, origin.dy + r * step);
        if (walkable(p)) cellVertex[r * cols + c] = graph.addVertex(p);
      }
    }

    int at(int c, int r) => c < 0 || r < 0 || c >= cols || r >= rows ? -1 : cellVertex[r * cols + c];

    final diagonal = step * math.sqrt2;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final v = at(c, r);
        if (v < 0) continue;
        final right = at(c + 1, r);
        final left = at(c - 1, r);
        final down = at(c, r + 1);
        if (right >= 0) graph.addEdge(v, right, step);
        if (down >= 0) graph.addEdge(v, down, step);
        final downRight = at(c + 1, r + 1);
        if (downRight >= 0 && right >= 0 && down >= 0) graph.addEdge(v, downRight, diagonal);
        final downLeft = at(c - 1, r + 1);
        if (downLeft >= 0 && left >= 0 && down >= 0) graph.addEdge(v, downLeft, diagonal);
      }
    }

    return HubNavGraph._(
      cellVertex,
      graph: graph,
      origin: origin,
      step: step,
      cols: cols,
      rows: rows,
      component: graph.connectedComponents(),
    );
  }

  Offset positionOf(int vertex) => graph.valueOf(vertex);

  int _at(int c, int r) => c < 0 || r < 0 || c >= cols || r >= rows ? -1 : _cellVertex[r * cols + c];

  int? nearestVertex(Offset point, {int? inComponent, int maxRing = 60}) {
    final cx = ((point.dx - origin.dx) / step).round();
    final cy = ((point.dy - origin.dy) / step).round();
    int? best;
    var bestDistance = double.infinity;
    int? foundRing;

    bool consider(int c, int r) {
      final v = _at(c, r);
      if (v < 0) return false;
      if (inComponent != null && component[v] != inComponent) return false;
      final d = (positionOf(v) - point).distanceSquared;
      if (d < bestDistance) {
        bestDistance = d;
        best = v;
      }
      return true;
    }

    for (var ring = 0; ring <= maxRing; ring++) {
      if (foundRing != null && ring > foundRing * math.sqrt2 + 1) break;
      var found = false;
      if (ring == 0) {
        found = consider(cx, cy);
      } else {
        for (var i = -ring; i <= ring; i++) {
          found = consider(cx + i, cy - ring) | found;
          found = consider(cx + i, cy + ring) | found;
        }
        for (var i = -ring + 1; i < ring; i++) {
          found = consider(cx - ring, cy + i) | found;
          found = consider(cx + ring, cy + i) | found;
        }
      }
      if (found) foundRing ??= ring;
    }
    return best;
  }

  bool lineOfSight(Offset a, Offset b) {
    final samples = math.max(1, ((b - a).distance / (step * 0.5)).ceil());
    for (var i = 0; i <= samples; i++) {
      final p = Offset.lerp(a, b, i / samples)!;
      final gx = (p.dx - origin.dx) / step;
      final gy = (p.dy - origin.dy) / step;
      final c0 = gx.floor(), c1 = gx.ceil();
      final r0 = gy.floor(), r1 = gy.ceil();
      if (_at(c0, r0) < 0 || _at(c1, r0) < 0 || _at(c0, r1) < 0 || _at(c1, r1) < 0) return false;
    }
    return true;
  }

  List<Offset> smooth(List<Offset> points) {
    if (points.length <= 2) return points;
    final result = [points.first];
    var i = 0;
    while (i < points.length - 1) {
      var j = i + 1;
      while (j + 1 < points.length && lineOfSight(points[i], points[j + 1])) {
        j++;
      }
      result.add(points[j]);
      i = j;
    }
    return result;
  }
}

double polylineLength(List<Offset> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += (points[i] - points[i - 1]).distance;
  }
  return total;
}
