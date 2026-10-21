// Desenha o grafo por cima do arquipélago: arestas atrás das ilhas e os
// vértices (letra, distância/ordem, fila/pilha) na frente.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';
import 'archipelago.dart';
import 'graph_island.dart';

typedef Edge = (int, int);

Edge edgeOf(int a, int b) => a < b ? (a, b) : (b, a);

/// O que a luta quer destacar no grafo. O diretor do Cartógrafo escreve
/// aqui; as camadas só leem.
class GraphPresentation {
  SearchKind? kind;

  /// Ordem de visita de cada vértice já tirado da fronteira.
  final Map<int, int> visitOrder = {};

  /// Distância à origem na árvore da busca (mostrada na BFS).
  final Map<int, int> depth = {};

  /// Vértices esperando na fila/pilha.
  Set<int> frontier = {};

  /// Vértice que acabou de sair da fronteira.
  int? current;

  final Set<Edge> treeEdges = {};
  List<int> path = const [];

  /// Saltos do player na perseguição atual.
  final List<int> trail = [];

  int? target;
  int? playerVertex;

  bool get hasPath => path.length > 1;

  Set<Edge> get pathEdges => {
    for (var i = 0; i + 1 < path.length; i++) edgeOf(path[i], path[i + 1]),
  };

  Set<Edge> get trailEdges => {
    for (var i = 0; i + 1 < trail.length; i++) edgeOf(trail[i], trail[i + 1]),
  };

  void clearSearch() {
    kind = null;
    visitOrder.clear();
    depth.clear();
    frontier = {};
    current = null;
    treeEdges.clear();
    path = const [];
    trail.clear();
  }
}

/// Arestas do grafo atual. Cada aresta aparece e some com um fade, então
/// o grafo "respira" enquanto as ilhas orbitam.
class GraphEdgeLayer extends Component {
  GraphEdgeLayer({
    required this.archipelago,
    required this.islands,
    required this.presentation,
  }) : super(priority: grafosPriorityEdges);

  final Archipelago archipelago;
  final List<GraphIsland> islands;
  final GraphPresentation presentation;

  final Map<Edge, double> _alpha = {};
  double _clock = 0;
  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    final live = archipelago.graph.edges.toSet();
    for (final edge in live) {
      _alpha.putIfAbsent(edge, () => 0);
    }
    final fade = 1 - math.exp(-6 * dt);
    _alpha.updateAll(
      (edge, a) => a + ((live.contains(edge) ? 1 : 0) - a) * fade,
    );
    _alpha.removeWhere((edge, a) => !live.contains(edge) && a < 0.02);
  }

  @override
  void render(Canvas canvas) {
    final tree = presentation.treeEdges;
    final path = presentation.pathEdges;
    final trail = presentation.trailEdges;
    final searchColor = presentation.kind == SearchKind.dfs
        ? grafosEdgeDfs
        : grafosEdgeBfs;
    final pulse = 0.75 + 0.25 * math.sin(_clock * 6);

    for (final MapEntry(key: edge, value: alpha) in _alpha.entries) {
      final a = islands[edge.$1].bodyCenter.toOffset();
      final b = islands[edge.$2].bodyCenter.toOffset();
      if (path.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgePath, 0.35 * alpha, 12);
        _stroke(canvas, a, b, grafosEdgePath, alpha * pulse, 5);
      } else if (trail.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgeTrail, 0.9 * alpha, 4);
      } else if (tree.contains(edge)) {
        _stroke(canvas, a, b, searchColor, 0.25 * alpha, 9);
        _stroke(canvas, a, b, searchColor, 0.85 * alpha, 3);
      } else {
        _stroke(canvas, a, b, grafosEdgeIdle, 0.12 * alpha, 7);
        _stroke(canvas, a, b, grafosEdgeIdle, 0.6 * alpha, 2);
      }
    }
  }

  void _stroke(
    Canvas canvas,
    Offset a,
    Offset b,
    Color color,
    double alpha,
    double width,
  ) {
    _paint
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..strokeWidth = width;
    canvas.drawLine(a, b, _paint);
  }
}

/// Os vértices: um círculo com a letra no corpo de cada ilha, a distância
/// (BFS) ou a ordem de visita (DFS) ao lado, e anéis para a fronteira, o
/// vértice atual, o alvo (Cartógrafo) e o player.
class GraphVertexLayer extends Component {
  GraphVertexLayer({required this.islands, required this.presentation})
    : super(priority: grafosPriorityVertices);

  final List<GraphIsland> islands;
  final GraphPresentation presentation;

  double _clock = 0;
  final Paint _fill = Paint();
  final Paint _ring = Paint()..style = PaintingStyle.stroke;
  final Map<(Color, double), TextPaint> _text = {};

  TextPaint _style(Color color, double size) => _text.putIfAbsent(
    (color, size),
    () => TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        color: color,
      ),
    ),
  );

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  @override
  void render(Canvas canvas) {
    final p = presentation;
    final searchColor = p.kind == SearchKind.dfs
        ? grafosEdgeDfs
        : grafosEdgeBfs;
    for (final island in islands) {
      final i = island.index;
      final at = island.bodyCenter.toOffset();
      const r = grafosVertexRadius;
      final visited = p.visitOrder.containsKey(i);

      _fill.color = visited
          ? Color.lerp(grafosVertexFill, searchColor, 0.35)!
          : grafosVertexFill;
      canvas.drawCircle(at, r, _fill);
      _ringAt(canvas, at, r, visited ? searchColor : grafosEdgeIdle, 2, 0.9);

      if (p.path.contains(i)) {
        _ringAt(canvas, at, r + 4, grafosEdgePath, 2.5, 0.9);
      }
      if (p.frontier.contains(i)) {
        final blink = 0.5 + 0.5 * math.sin(_clock * 8);
        _ringAt(canvas, at, r + 4, grafosVertexFrontier, 2, 0.4 + 0.6 * blink);
      }
      if (p.current == i) {
        final grow = (_clock * 2) % 1;
        _ringAt(canvas, at, r + 4 + grow * 14, searchColor, 3, 1 - grow);
      }
      if (p.target == i) {
        _ringAt(canvas, at, r + 8, grafosVertexTarget, 3, 0.95);
      }
      if (p.playerVertex == i) {
        _ringAt(canvas, at, r + 8, grafosVertexPlayer, 2, 0.8);
      }

      _style(grafosVertexText, 10).render(
        canvas,
        GrafosLayoutConfig.vertexLabel(i),
        Vector2(at.dx + 1, at.dy + 1),
        anchor: Anchor.center,
      );

      final tag = switch (p.kind) {
        SearchKind.bfs when p.depth.containsKey(i) => 'd${p.depth[i]}',
        SearchKind.dfs when visited => '#${p.visitOrder[i]! + 1}',
        _ => null,
      };
      if (tag != null) {
        final tagAt = Vector2(at.dx + r + 4, at.dy - r - 2);
        final style = _style(searchColor, 8);
        final width = style.getLineMetrics(tag).width;
        _fill.color = grafosVertexFill.withValues(alpha: 0.85);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(tagAt.x - 3, tagAt.y - 3, width + 6, 14),
            const Radius.circular(3),
          ),
          _fill,
        );
        style.render(canvas, tag, tagAt);
      }
    }
  }

  void _ringAt(
    Canvas canvas,
    Offset at,
    double radius,
    Color color,
    double width,
    double alpha,
  ) {
    _ring
      ..color = color.withValues(alpha: alpha.clamp(0.0, 1.0))
      ..strokeWidth = width;
    canvas.drawCircle(at, radius, _ring);
  }
}
