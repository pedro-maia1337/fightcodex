// Desenha o grafo por cima do arquipélago: arestas atrás das ilhas e os
// vértices (letra, distância/ordem, fila/pilha) na frente.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/text.dart';

import '../config/grafos_layout_config.dart';
import '../fx/grafos_clips.dart';
import '../grafos_assets.dart';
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

  // --- Guia da perseguição ---------------------------------------------

  /// Próximo salto da rota: ganha um arco tracejado.
  int? nextHop;
  int? hopFrom;

  /// Segundos desde que a rota foi refeita (a rota nova pisca); null fora
  /// disso.
  double? rerouted;

  /// Caminho certo mostrado depois de um erro (pisca em dourado).
  List<int> lesson = const [];

  Set<Edge> get lessonEdges => {
    for (var i = 0; i + 1 < lesson.length; i++)
      edgeOf(lesson[i], lesson[i + 1]),
  };

  /// Luz correndo pela aresta quando a busca descobre um vértice.
  final List<EdgePulse> pulses = [];

  // --- Golpes ----------------------------------------------------------

  /// Marcas em cada ilha ("d2", o "!" de onde ele vai reaparecer ou
  /// mergulhar) e a cor.
  Map<int, (String, Color)> strikeTags = {};

  /// Ilhas por onde o golpe já passou (seguras de novo).
  final Set<int> strikeDone = {};

  /// Tinta (ou raio) escorrendo de uma ilha para a próxima: mostra a
  /// onda se espalhando pelas arestas, na ordem da busca.
  final List<InkFlow> flows = [];
  Color flowColor = grafosInk;

  /// Arestas acesas pelo golpe (a árvore do leque ou do mergulho).
  Set<Edge> strikeEdges = {};
  Color strikeColor = grafosEdgeDfs;

  void clearStrike() {
    strikeTags = {};
    strikeDone.clear();
    strikeEdges = {};
    flows.clear();
  }

  void clearGuide() {
    nextHop = null;
    hopFrom = null;
    rerouted = null;
  }

  /// Vértices esperando na fila/pilha.
  Set<int> frontier = {};

  /// Vértice que acabou de sair da fronteira.
  int? current;

  final Set<Edge> treeEdges = {};

  /// Rota da perseguição, da ilha do player até o alvo: o que falta andar.
  /// Cada ilha mostra o número do salto (1 é o próximo).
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

  /// Faixa de luz das arestas e a cabeça do rio de tinta (uma linha por
  /// busca). Sem as imagens (carregando), ficam só os traços.
  Image? _edgeTexture;
  Image? _riverHead;
  final Paint _imagePaint = Paint()..filterQuality = FilterQuality.low;
  final Paint _headPaint = Paint()..filterQuality = FilterQuality.none;

  @override
  Future<void> onLoad() async {
    _edgeTexture = await Flame.images.load(grafosEdgeTextureAssetPath);
    _riverHead = await Flame.images.load(grafosRiverHeadAssetPath);
  }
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
    for (final f in presentation.flows) {
      f.age += dt;
    }
    final rerouted = presentation.rerouted;
    if (rerouted != null) presentation.rerouted = rerouted + dt;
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
    // A rota refeita acende forte e vai assentando.
    final rerouted = presentation.rerouted;
    final flash = rerouted == null ? 0.0 : (1 - rerouted / 0.8).clamp(0.0, 1.0);
    for (final MapEntry(key: edge, value: alpha) in _alpha.entries) {
      final a = islands[edge.$1].bodyCenter.toOffset();
      final b = islands[edge.$2].bodyCenter.toOffset();
      final storm = presentation.storms[edge];
      if (storm != null) _renderStorm(canvas, a, b, alpha);
      // Arestas grossas: com a câmera na ação elas precisam se ler de longe.
      if (lesson.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgePath, 0.4 * alpha, 18);
        _stroke(canvas, a, b, grafosEdgePath, blink * alpha, 7);
      } else if (strike.contains(edge)) {
        _stroke(canvas, a, b, presentation.strikeColor, 0.35 * alpha, 16);
        _stroke(canvas, a, b, presentation.strikeColor, 0.95 * alpha, 6);
      } else if (path.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgePath, (0.35 + 0.5 * flash) * alpha, 16 + 10 * flash);
        _stroke(canvas, a, b, grafosEdgePath, alpha * pulse, 7);
      } else if (trail.contains(edge)) {
        _stroke(canvas, a, b, grafosEdgeTrail, 0.9 * alpha, 6);
      } else if (tree.contains(edge)) {
        _stroke(canvas, a, b, searchColor, 0.25 * alpha, 13);
        _stroke(canvas, a, b, searchColor, 0.9 * alpha, 5);
      } else {
        _stroke(canvas, a, b, grafosEdgeIdle, 0.15 * alpha, 11);
        if (_edgeTexture == null) {
          _stroke(canvas, a, b, grafosEdgeIdle, 0.7 * alpha, 3.5);
        } else {
          _stroke(canvas, a, b, grafosEdgeIdle, 0.35 * alpha, 2);
          _textured(canvas, a, b, 0.85 * alpha);
        }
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
    _renderFlows(canvas);
    _renderPulses(canvas);
    _renderRouteChevrons(canvas);
    _renderHopArc(canvas);
  }

  /// Setas douradas andando pela rota, do player até o alvo: mostram o
  /// sentido de cada salto que falta.
  void _renderRouteChevrons(Canvas canvas) {
    final path = presentation.path;
    if (path.length < 2) return;
    for (var i = 0; i + 1 < path.length; i++) {
      final a = islands[path[i]].bodyCenter.toOffset();
      final b = islands[path[i + 1]].bodyCenter.toOffset();
      final d = b - a;
      final length = d.distance;
      if (length < 1) continue;
      final u = d / length;
      final n = Offset(-u.dy, u.dx);
      final next = i == 0;
      const spacing = 34.0;
      final shift = (_clock * (next ? 70 : 40)) % spacing;
      for (var s = 18 + shift; s < length - 18; s += spacing) {
        final tip = a + u * s;
        final size = next ? 9.0 : 6.0;
        final chevron = Path()
          ..moveTo(tip.dx - u.dx * size + n.dx * size, tip.dy - u.dy * size + n.dy * size)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(tip.dx - u.dx * size - n.dx * size, tip.dy - u.dy * size - n.dy * size);
        _paint
          ..color = (next ? const Color(0xFFFFFFFF) : grafosEdgePath).withValues(
            alpha: next ? 0.95 : 0.7,
          )
          ..strokeWidth = next ? 3 : 2;
        canvas.drawPath(chevron, _paint);
      }
    }
  }

  /// A onda avançando pela aresta: um rio de tinta que cresce da ilha de
  /// origem até a próxima, com bolhas correndo na frente.
  void _renderFlows(Canvas canvas) {
    final color = presentation.flowColor;
    final light = Color.lerp(color, const Color(0xFFFFFFFF), 0.55)!;
    for (final f in presentation.flows) {
      final k = f.duration <= 0 ? 1.0 : (f.age / f.duration).clamp(0.0, 1.0);
      if (k <= 0) continue;
      final a = islands[f.from].bodyCenter.toOffset();
      final b = islands[f.to].bodyCenter.toOffset();
      final head = Offset.lerp(a, b, k)!;
      _stroke(canvas, a, head, color, 0.35, 24);
      _stroke(canvas, a, head, color, 0.95, 10);
      _stroke(canvas, a, head, light, 0.6, 3);
      if (k < 1) {
        final wobble = math.sin(_clock * 20) * 2.5;
        _fill.color = color.withValues(alpha: 0.3);
        canvas.drawCircle(head, 22 + wobble, _fill);
        if (_riverHead == null) {
          _fill.color = color;
          canvas.drawCircle(head, 13 + wobble, _fill);
          _fill.color = light;
          canvas.drawCircle(head + const Offset(-3, -3), 4.5, _fill);
        } else {
          _renderRiverHead(canvas, head, b - a, color);
        }
      }
      // Bolhas descendo o rio.
      for (var i = 0; i < 3; i++) {
        final t = ((_clock * 1.6 + i / 3) % 1) * k;
        _fill.color = light.withValues(alpha: 0.8);
        canvas.drawCircle(Offset.lerp(a, b, t)!, 2.2, _fill);
      }
    }
  }

  /// Cabeça do rio: a arte animada virada para onde o rio corre, na linha
  /// da cor da busca.
  void _renderRiverHead(Canvas canvas, Offset at, Offset dir, Color color) {
    final image = _riverHead!;
    const clip = GrafosClip.riverHead;
    final row = color == grafosEdgeBfs
        ? 0
        : color == grafosEdgeDfs
        ? 1
        : 2;
    final frame = (_clock / clip.step).floor() % clip.frames;
    final src = Rect.fromLTWH(
      frame * clip.srcWidth,
      row * clip.srcHeight,
      clip.srcWidth,
      clip.srcHeight,
    );
    const scale = 1.7;
    final w = clip.width * scale;
    final h = clip.height * scale;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(math.atan2(dir.dy, dir.dx));
    // A ponta da arte fica na cabeça do rio; o rastro, para trás.
    canvas.drawImageRect(
      image,
      src,
      Rect.fromLTWH(-w * 0.75, -h / 2, w, h),
      _headPaint,
    );
    canvas.restore();
  }

  /// A faixa de luz correndo ao longo da aresta [a]→[b], repetida.
  void _textured(Canvas canvas, Offset a, Offset b, double alpha) {
    final image = _edgeTexture!;
    final d = b - a;
    final length = d.distance;
    if (length < 1 || alpha < 0.02) return;
    const height = 14.0;
    final tile = image.width * height / image.height;
    final shift = (_clock * 30) % tile;
    _imagePaint.color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
    canvas.save();
    canvas.translate(a.dx, a.dy);
    canvas.rotate(math.atan2(d.dy, d.dx));
    canvas.clipRect(Rect.fromLTWH(0, -height / 2, length, height));
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    for (var x = -shift; x < length; x += tile) {
      canvas.drawImageRect(
        image,
        src,
        Rect.fromLTWH(x, -height / 2, tile, height),
        _imagePaint,
      );
    }
    canvas.restore();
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
    const size = 14.0;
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
    canvas.drawCircle(at, heavy ? 14 : 11, _fill);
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
      fontSize: grafosStormWeightFont,
      color: grafosLightning,
    ),
  );
  final TextPaint _lightText = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: grafosWeightFont,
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

      _style(grafosVertexText, grafosVertexFont).render(
        canvas,
        GrafosLayoutConfig.vertexLabel(i),
        Vector2(at.dx + 1, at.dy + 1),
        anchor: Anchor.center,
      );

      if (p.prompt.contains(i)) {
        final bounce = math.sin(_clock * 6).abs() * 6;
        _bubble(canvas, Offset(at.dx, at.dy - r - 22 - bounce), '?');
      }
      if (p.showDegrees) {
        final degree = archipelago.graph.degree(i);
        _style(grafosVertexText, grafosTagFont)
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
          Offset(at.dx, island.position.y - 74),
          done ? 'ok' : strikeTag.$1,
          done ? grafosVertexPlayer : strikeTag.$2,
          big: !done,
        );
      }
      // Rota da perseguição: o número de cada salto que falta acima da
      // ilha; o próximo é grande e pula.
      final step = p.path.indexOf(i);
      if (step > 0 && i != p.target) {
        final next = step == 1;
        final bob = next ? math.sin(_clock * 6).abs() * 6 : 0.0;
        _pill(
          canvas,
          Offset(at.dx, island.position.y - 46 - bob),
          next ? 'PULE $step' : '$step',
          next ? grafosEdgePath : grafosHudDim,
          big: next,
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
        final style = _style(searchColor, grafosTagFont);
        final width = style.getLineMetrics(tag).width;
        _fill.color = grafosVertexFill.withValues(alpha: 0.85);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(tagAt.x - 3, tagAt.y - 3, width + 6, grafosTagFont + 7),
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
    final style = _style(
      big ? grafosVertexFill : grafosVertexText,
      big ? grafosVertexFont : grafosTagFont,
    );
    final width = style.getLineMetrics(text).width;
    final h = big ? grafosVertexFont + 11 : grafosTagFont + 9;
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
    canvas.drawCircle(at, 15, _fill);
    _style(grafosVertexFill, grafosVertexFont).render(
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

/// Tinta escorrendo de [from] para [to] em [duration] segundos (o tempo
/// que a onda leva de uma ilha à outra).
class InkFlow {
  InkFlow(this.from, this.to, this.duration);

  final int from;
  final int to;
  final double duration;
  double age = 0;
}
