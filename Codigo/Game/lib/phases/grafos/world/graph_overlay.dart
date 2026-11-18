// Desenha o grafo por cima do arquipélago: arestas atrás das ilhas e os
// vértices (letra, distância/ordem, fila/pilha) na frente.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import '../graph/archipelago_graph.dart';
import '../graph/graph_search.dart';
import 'archipelago.dart';
import 'graph_island.dart';

export '../graph/archipelago_graph.dart' show Edge, edgeOf;

/// O que a luta quer destacar no grafo. O diretor do Cartógrafo escreve
/// aqui; as camadas só leem.
class GraphPresentation {
  SearchKind? kind;

  /// Ordem de visita de cada vértice já tirado da fronteira.
  final Map<int, int> visitOrder = {};

  /// Distância à origem na árvore da busca (mostrada na BFS).
  final Map<int, int> depth = {};

  /// Custo acumulado de cada vértice visitado (mostrado no Dijkstra).
  final Map<int, int> cost = {};

  /// Peso das arestas com tempestade (as outras pesam 1). Com
  /// [showWeights], todo peso aparece no meio da aresta.
  final Map<Edge, int> storms = {};
  bool showWeights = false;

  int weightOf(int a, int b) => storms[edgeOf(a, b)] ?? 1;

  /// Antecipe a pilha: vértices com "?" esperando o player escolher.
  Set<int> prompt = {};

  /// Debug (M): mostra o grau de todos os vértices.
  bool showDegrees = false;

  /// Vértice marcado pela Mancha de Grau.
  int? stained;

  // --- Guia da perseguição ---------------------------------------------

  /// Rótulo em cima de cada vizinho do player ("faltam 2", "+3 > 1") e se
  /// aquele salto mantém o caminho mínimo.
  Map<int, (String, bool)> hints = {};

  /// Próximo salto do caminho mínimo (Ato I): ganha um arco tracejado.
  int? nextHop;
  int? hopFrom;

  /// Caminho certo mostrado depois de um erro (pisca em dourado).
  List<int> lesson = const [];

  Set<Edge> get lessonEdges => {
    for (var i = 0; i + 1 < lesson.length; i++)
      edgeOf(lesson[i], lesson[i + 1]),
  };

  /// Luz correndo pela aresta quando a busca descobre um vértice.
  final List<EdgePulse> pulses = [];

  // --- Golpes ----------------------------------------------------------

  /// Marcas do golpe em cada ilha ("d2", "#3", "c4") e a cor.
  Map<int, (String, Color)> strikeTags = {};

  /// Ilhas por onde o golpe já passou (seguras de novo).
  final Set<int> strikeDone = {};

  /// Arestas acesas pelo golpe (a árvore do Mergulho).
  Set<Edge> strikeEdges = {};
  Color strikeColor = grafosEdgeDfs;

  /// Arestas cortadas (desenhadas quebradas, em vermelho).
  Set<Edge> cutEdges = {};

  /// Aresta prestes a ser cortada (pisca).
  Edge? cutWarning;

  void clearStrike() {
    strikeTags = {};
    strikeDone.clear();
    strikeEdges = {};
  }

  void clearGuide() {
    hints = {};
    nextHop = null;
    hopFrom = null;
  }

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
    cost.clear();
    prompt = {};
    pulses.clear();
    lesson = const [];
    clearGuide();
  }

  /// Tira as tempestades (fim da rodada ponderada).
  void clearStorms() {
    storms.clear();
    showWeights = false;
  }
}

/// Cor de cada busca: ciano na BFS, laranja na DFS, violeta no Dijkstra.
Color searchColorOf(SearchKind? kind) => switch (kind) {
  SearchKind.dfs => grafosEdgeDfs,
  SearchKind.dijkstra => grafosEdgeDijkstra,
  _ => grafosEdgeBfs,
};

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
  final Paint _fill = Paint();
  final Paint _paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    for (final p in presentation.pulses) {
      p.age += dt;
    }
    presentation.pulses.removeWhere((p) => p.age > EdgePulse.duration);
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
    final searchColor = searchColorOf(presentation.kind);
    final pulse = 0.75 + 0.25 * math.sin(_clock * 6);
    final graph = archipelago.graph;

    final lesson = presentation.lessonEdges;
    final strike = presentation.strikeEdges;
    final blink = 0.5 + 0.5 * math.sin(_clock * 10);
    for (final MapEntry(key: edge, value: alpha) in _alpha.entries) {
      final a = islands[edge.$1].bodyCenter.toOffset();
      final b = islands[edge.$2].bodyCenter.toOffset();
      final storm = presentation.storms[edge];
      if (storm != null) _renderStorm(canvas, a, b, alpha);
      if (presentation.cutWarning == edge) {
        _stroke(canvas, a, b, grafosHudDanger, 0.9 * blink * alpha, 8);
      }
      if (lesson.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgePath, 0.4 * alpha, 14);
        _stroke(canvas, a, b, grafosEdgePath, blink * alpha, 5);
      } else if (strike.contains(edge)) {
        _stroke(canvas, a, b, presentation.strikeColor, 0.35 * alpha, 12);
        _stroke(canvas, a, b, presentation.strikeColor, 0.95 * alpha, 4);
      } else if (path.contains(edge)) {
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
      switch (graph.flowOf(edge)) {
        case EdgeFlow.forward:
          _arrow(canvas, a, b, alpha);
        case EdgeFlow.backward:
          _arrow(canvas, b, a, alpha);
        case EdgeFlow.both:
          break;
      }
      if (presentation.showWeights) {
        _weightBadge(canvas, a, b, storm ?? 1, alpha);
      }
    }
    for (final edge in presentation.cutEdges) {
      _renderCut(
        canvas,
        islands[edge.$1].bodyCenter.toOffset(),
        islands[edge.$2].bodyCenter.toOffset(),
      );
    }
    _renderPulses(canvas);
    _renderHopArc(canvas);
  }

  /// Aresta cortada: dois tocos vermelhos com um vão no meio.
  void _renderCut(Canvas canvas, Offset a, Offset b) {
    final m1 = Offset.lerp(a, b, 0.4)!;
    final m2 = Offset.lerp(a, b, 0.6)!;
    _stroke(canvas, a, m1, grafosHudDanger, 0.8, 3);
    _stroke(canvas, m2, b, grafosHudDanger, 0.8, 3);
    final mid = Offset.lerp(a, b, 0.5)!;
    _stroke(canvas, mid + const Offset(-7, -7), mid + const Offset(7, 7),
        grafosHudDanger, 1, 3);
    _stroke(canvas, mid + const Offset(-7, 7), mid + const Offset(7, -7),
        grafosHudDanger, 1, 3);
  }

  /// Bolinhas de luz correndo do pai para o filho na árvore da busca.
  void _renderPulses(Canvas canvas) {
    final color = searchColorOf(presentation.kind);
    for (final p in presentation.pulses) {
      final t = (p.age / EdgePulse.duration).clamp(0.0, 1.0);
      final a = islands[p.from].bodyCenter.toOffset();
      final b = islands[p.to].bodyCenter.toOffset();
      final at = Offset.lerp(a, b, t)!;
      _fill.color = color.withValues(alpha: 0.35);
      canvas.drawCircle(at, 12, _fill);
      _fill.color = const Color(0xFFFFFFFF);
      canvas.drawCircle(at, 5, _fill);
    }
  }

  /// Arco tracejado do pulo sugerido (de pé em [hopFrom] até [nextHop]).
  void _renderHopArc(Canvas canvas) {
    final from = presentation.hopFrom;
    final to = presentation.nextHop;
    if (from == null || to == null) return;
    final a = islands[from].position - Vector2(0, 30);
    final b = islands[to].position - Vector2(0, 30);
    final peak = math.min(a.y, b.y) - 70;
    const dots = 14;
    final shift = (_clock * 2) % 1;
    for (var i = 0; i < dots; i++) {
      final t = (i + shift) / dots;
      final x = a.x + (b.x - a.x) * t;
      final y = (1 - t) * (1 - t) * a.y + 2 * (1 - t) * t * peak + t * t * b.y;
      _fill.color = grafosEdgeTrail.withValues(alpha: 0.35 + 0.6 * t);
      canvas.drawCircle(Offset(x, y), 3 + 2 * t, _fill);
    }
  }

  /// Nuvem escura de tempestade ao longo da aresta.
  void _renderStorm(Canvas canvas, Offset a, Offset b, double alpha) {
    _stroke(canvas, a, b, grafosStorm, 0.55 * alpha, 16);
    const puffs = 5;
    _fill.color = grafosStorm.withValues(alpha: 0.5 * alpha);
    for (var i = 1; i < puffs; i++) {
      final t = i / puffs;
      final wobble = math.sin(_clock * 2 + i * 1.7) * 4;
      final at = Offset.lerp(a, b, t)! + Offset(0, wobble);
      canvas.drawCircle(at, 11 + 3 * math.sin(_clock * 3 + i), _fill);
    }
  }

  /// Ponta de seta no meio da aresta, de [from] para [to]: mão única.
  void _arrow(Canvas canvas, Offset from, Offset to, double alpha) {
    final d = to - from;
    final length = d.distance;
    if (length < 1) return;
    final u = d / length;
    final n = Offset(-u.dy, u.dx);
    // A seta anda um pouco, como o vento.
    final slide = ((_clock * 0.6) % 1) * 0.2 - 0.1;
    final tip = Offset.lerp(from, to, 0.55 + slide)!;
    const size = 11.0;
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - u.dx * size + n.dx * size * 0.65,
        tip.dy - u.dy * size + n.dy * size * 0.65,
      )
      ..lineTo(
        tip.dx - u.dx * size - n.dx * size * 0.65,
        tip.dy - u.dy * size - n.dy * size * 0.65,
      )
      ..close();
    _fill.color = grafosWind.withValues(alpha: 0.95 * alpha);
    canvas.drawPath(path, _fill);
  }

  void _weightBadge(
    Canvas canvas,
    Offset a,
    Offset b,
    int weight,
    double alpha,
  ) {
    final at = Offset.lerp(a, b, 0.5)!;
    final heavy = weight > 1;
    _fill.color = (heavy ? grafosStorm : grafosVertexFill).withValues(
      alpha: 0.9 * alpha,
    );
    canvas.drawCircle(at, heavy ? 11 : 8, _fill);
    (heavy ? _heavyText : _lightText).render(
      canvas,
      '$weight',
      Vector2(at.dx + 1, at.dy + 1),
      anchor: Anchor.center,
    );
  }

  final TextPaint _heavyText = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 10,
      color: grafosLightning,
    ),
  );
  final TextPaint _lightText = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 7,
      color: grafosVertexText,
    ),
  );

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
  GraphVertexLayer({
    required this.islands,
    required this.presentation,
    required this.archipelago,
  }) : super(priority: grafosPriorityVertices);

  final List<GraphIsland> islands;
  final Archipelago archipelago;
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
    final searchColor = searchColorOf(p.kind);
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

      if (p.prompt.contains(i)) {
        final bounce = math.sin(_clock * 6).abs() * 6;
        _bubble(canvas, Offset(at.dx, at.dy - r - 22 - bounce), '?');
      }
      if (p.showDegrees || p.stained == i) {
        final degree = archipelago.graph.degree(i);
        _style(p.stained == i ? grafosVertexTarget : grafosVertexText, 7)
            .render(
              canvas,
              'g$degree',
              Vector2(at.dx - r - 4, at.dy - r - 2),
              anchor: Anchor.topRight,
            );
      }

      final strikeTag = p.strikeTags[i];
      if (strikeTag != null) {
        final done = p.strikeDone.contains(i);
        _pill(
          canvas,
          Offset(at.dx, island.position.y - 64),
          done ? 'ok' : strikeTag.$1,
          done ? grafosVertexPlayer : strikeTag.$2,
          big: !done,
        );
      }
      final hint = p.hints[i];
      if (hint != null) {
        _pill(
          canvas,
          Offset(at.dx, island.position.y - 46),
          hint.$1,
          hint.$2 ? grafosEdgeTrail : grafosHudDim,
          big: hint.$2,
        );
      }

      final tag = switch (p.kind) {
        SearchKind.bfs when p.depth.containsKey(i) => 'd${p.depth[i]}',
        SearchKind.dfs when visited => '#${p.visitOrder[i]! + 1}',
        SearchKind.dijkstra when p.cost.containsKey(i) => 'c${p.cost[i]}',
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

  /// Etiqueta acima do chão da ilha (onde o player olha ao pular).
  void _pill(
    Canvas canvas,
    Offset at,
    String text,
    Color color, {
    bool big = false,
  }) {
    final style = _style(big ? grafosVertexFill : grafosVertexText, big ? 11 : 9);
    final width = style.getLineMetrics(text).width;
    final h = big ? 20.0 : 16.0;
    _fill.color = color.withValues(alpha: big ? 0.95 : 0.8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: at, width: width + 14, height: h),
        const Radius.circular(5),
      ),
      _fill,
    );
    style.render(
      canvas,
      text,
      Vector2(at.dx + 1, at.dy + 1),
      anchor: Anchor.center,
    );
  }

  void _bubble(Canvas canvas, Offset at, String text) {
    _fill.color = grafosVertexFrontier;
    canvas.drawCircle(at, 11, _fill);
    _style(grafosVertexFill, 11).render(
      canvas,
      text,
      Vector2(at.dx + 1, at.dy + 1),
      anchor: Anchor.center,
    );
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

/// Uma luz que corre de [from] para [to] em [duration] segundos.
class EdgePulse {
  EdgePulse(this.from, this.to);

  static const double duration = 0.35;

  final int from;
  final int to;
  double age = 0;
}
