// Quadro-negro da aula: o diagrama de cada passo, desenhado a giz.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart';

import '../../shared/fx/pixel_pen.dart';

enum Chalk {
  white(Color(0xFFF1EFE4)),
  yellow(Color(0xFFF7D96B)),
  cyan(Color(0xFF8FE3F2)),
  pink(Color(0xFFF59AB4)),
  dim(Color(0x66F1EFE4));

  const Chalk(this.color);

  final Color color;
}

enum BoardShape {
  /// Vértice ou nó de árvore.
  circle,

  /// Nó de lista encadeada: valor à esquerda, ponteiro à direita.
  box,

  /// Só o texto, sem contorno.
  label,

  /// Célula de tabela.
  cell,
}

class BoardNode {
  const BoardNode(this.label, this.x, this.y, {this.shape = BoardShape.circle, this.chalk = Chalk.white});

  final String label;

  /// Posição de 0 a 1 dentro da área do desenho.
  final double x;
  final double y;
  final BoardShape shape;
  final Chalk chalk;
}

class BoardEdge {
  const BoardEdge(this.from, this.to, {this.directed = true, this.label, this.chalk = Chalk.white, this.bend = 0});

  final int from;
  final int to;
  final bool directed;
  final String? label;
  final Chalk chalk;

  /// Curvatura da aresta, em fração do comprimento (0 = reta).
  final double bend;
}

class Board {
  const Board({required this.nodes, this.edges = const [], this.walk = const [], this.note});

  final List<BoardNode> nodes;
  final List<BoardEdge> edges;

  /// Nós visitados em sequência, em loop, depois que o desenho aparece.
  final List<int> walk;

  /// Frase escrita no pé do quadro.
  final String? note;
}

/// Desenha o quadro inteiro: moldura, lousa, título, progresso e o [board].
/// [shownAt] é o instante (em [clock]) em que o [board] entrou, para animar
/// o giz desenhando cada peça.
class ChalkboardPainter extends CustomPainter {
  ChalkboardPainter({
    required this.board,
    required this.title,
    required this.step,
    required this.steps,
    required this.clock,
    required this.shownAt,
  }) : super(repaint: clock);

  final Board board;
  final String title;
  final int step;
  final int steps;
  final ValueListenable<double> clock;
  final double shownAt;

  static const double _itemTime = 0.11;
  static const double _walkStep = 0.8;

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.max(1.5, size.width / 290);
    final inner = _paintFrame(canvas, size, u);
    _paintSlate(canvas, inner, u);

    final titleSize = u * 3.2;
    _text(canvas, title, inner.topLeft + Offset(u * 6, u * 5), titleSize, Chalk.white.color.withValues(alpha: 0.85));
    _paintProgress(canvas, inner, u);

    final note = board.note;
    final noteH = note == null ? 0.0 : u * 10;
    final area = Rect.fromLTRB(
      inner.left + u * 14,
      inner.top + u * 14 + titleSize,
      inner.right - u * 14,
      inner.bottom - u * 8 - noteH,
    );
    final elapsed = clock.value - shownAt;
    _paintDiagram(canvas, area, u, elapsed);
    if (note != null) {
      final items = board.nodes.length + board.edges.length;
      final t = ((elapsed / _itemTime - items) / 4).clamp(0.0, 1.0);
      _text(
        canvas,
        note,
        Offset(inner.center.dx, inner.bottom - u * 6 - noteH / 2),
        u * 3.4,
        Chalk.yellow.color.withValues(alpha: t),
        center: true,
        maxWidth: inner.width - u * 12,
      );
    }
  }

  Rect _paintFrame(Canvas canvas, Size size, double u) {
    final pen = PixelPen(u);
    final outer = Offset.zero & size;
    final tray = u * 7;
    final wood = Rect.fromLTRB(outer.left, outer.top, outer.right, outer.bottom - tray);
    canvas.drawRect(wood.translate(u * 2, u * 2), Paint()..color = const Color(0x66000000));
    canvas.drawRect(wood, Paint()..color = const Color(0xFF7A4A26));
    pen.frame(wood, 1);
    pen.flush(canvas, Paint()..color = const Color(0xFF3B2213));
    pen.rect(Rect.fromLTWH(wood.left + u, wood.top + u, wood.width - u * 2, u));
    pen.flush(canvas, Paint()..color = const Color(0xFFA36A3A));

    // Bandeja do giz, com dois pedaços e o apagador.
    final trayRect = Rect.fromLTRB(outer.left + u * 10, wood.bottom - u * 2, outer.right - u * 10, outer.bottom);
    canvas.drawRect(trayRect, Paint()..color = const Color(0xFF5C3519));
    pen.rect(Rect.fromLTWH(trayRect.left, trayRect.top, trayRect.width, u));
    pen.flush(canvas, Paint()..color = const Color(0xFFA36A3A));
    pen.rect(Rect.fromLTWH(trayRect.left + u * 20, trayRect.top - u * 2, u * 9, u * 2));
    pen.flush(canvas, Paint()..color = Chalk.white.color);
    pen.rect(Rect.fromLTWH(trayRect.left + u * 32, trayRect.top - u * 2, u * 6, u * 2));
    pen.flush(canvas, Paint()..color = Chalk.yellow.color);
    final eraser = Rect.fromLTWH(trayRect.right - u * 40, trayRect.top - u * 4, u * 18, u * 4);
    pen.rect(eraser);
    pen.flush(canvas, Paint()..color = const Color(0xFF8A6A4A));
    pen.rect(Rect.fromLTWH(eraser.left, eraser.bottom - u * 1.5, eraser.width, u * 1.5));
    pen.flush(canvas, Paint()..color = const Color(0xFF3C3C46));

    return wood.deflate(u * 5);
  }

  void _paintSlate(Canvas canvas, Rect inner, double u) {
    canvas.drawRect(inner, Paint()..color = const Color(0xFF27493A));
    final rng = math.Random(7);
    final pen = PixelPen(u);
    // Marcas de apagador e pó de giz, sempre iguais.
    for (var i = 0; i < 9; i++) {
      final w = inner.width * (0.12 + rng.nextDouble() * 0.22);
      final h = u * (3 + rng.nextInt(6));
      pen.rect(Rect.fromLTWH(
        inner.left + rng.nextDouble() * (inner.width - w),
        inner.top + rng.nextDouble() * (inner.height - h),
        w,
        h,
      ));
    }
    pen.flush(canvas, Paint()..color = const Color(0x0DFFFFFF));
    for (var i = 0; i < 140; i++) {
      pen.dot(inner.left + rng.nextDouble() * inner.width, inner.top + rng.nextDouble() * inner.height);
    }
    pen.flush(canvas, Paint()..color = const Color(0x1AFFFFFF));
    pen.frame(inner, 1);
    pen.flush(canvas, Paint()..color = const Color(0xFF1B3529));
  }

  void _paintProgress(Canvas canvas, Rect inner, double u) {
    final pen = PixelPen(u);
    final box = u * 3;
    final gap = u * 2;
    var x = inner.right - u * 6 - steps * (box + gap) + gap;
    final y = inner.top + u * 5;
    final done = PixelPen(u);
    for (var i = 0; i < steps; i++) {
      final r = Rect.fromLTWH(x, y, box, box);
      if (i <= step) {
        done.rect(r);
      } else {
        pen.rect(r);
      }
      x += box + gap;
    }
    pen.flush(canvas, Paint()..color = Chalk.white.color.withValues(alpha: 0.18));
    done.flush(canvas, Paint()..color = Chalk.yellow.color);
  }

  void _paintDiagram(Canvas canvas, Rect area, double u, double elapsed) {
    final nodes = board.nodes;
    final edges = board.edges;
    final r = area.height * 0.085;
    Offset at(BoardNode n) => Offset(area.left + n.x * area.width, area.top + n.y * area.height);
    double shown(int item) => (elapsed / _itemTime - item).clamp(0.0, 1.0);

    // Percurso: quantos passos do walk já foram dados.
    final walk = board.walk;
    var walked = -1;
    var current = -1;
    final appear = (nodes.length + edges.length) * _itemTime + 0.3;
    if (walk.isNotEmpty && elapsed > appear) {
      final i = ((elapsed - appear) / _walkStep).floor() % (walk.length + 3);
      walked = math.min(i, walk.length - 1);
      current = i < walk.length ? walk[i] : -1;
    }
    final pathEdges = <int>{};
    for (var k = 1; k <= walked; k++) {
      final a = walk[k - 1];
      final b = walk[k];
      final e = edges.indexWhere((e) => (e.from == a && e.to == b) || (e.from == b && e.to == a));
      if (e >= 0) pathEdges.add(e);
    }

    for (var i = 0; i < edges.length; i++) {
      final t = shown(nodes.length + i);
      if (t <= 0) continue;
      final e = edges[i];
      final chalk = pathEdges.contains(i) ? Chalk.yellow : e.chalk;
      _paintEdge(canvas, e, nodes[e.from], nodes[e.to], at, r, u, t, chalk);
    }

    for (var i = 0; i < nodes.length; i++) {
      final t = shown(i);
      if (t <= 0) continue;
      final order = walked >= 0 ? walk.sublist(0, walked + 1).indexOf(i) : -1;
      _paintNode(canvas, nodes[i], at(nodes[i]), r, u, t, visited: order, current: current == i);
    }
  }

  void _paintNode(
    Canvas canvas,
    BoardNode node,
    Offset c,
    double r,
    double u,
    double t, {
    required int visited,
    required bool current,
  }) {
    final pen = PixelPen(u);
    final color = node.chalk.color.withValues(alpha: node.chalk.color.a * t);
    final label = node.label;
    switch (node.shape) {
      case BoardShape.circle:
        pen.ring(c, r, 2);
        pen.flush(canvas, Paint()..color = color);
        _text(canvas, label, c, math.min(r * 0.62, r * 1.5 / math.max(label.length, 1)), color, center: true);
      case BoardShape.box:
        final rect = _boxRect(c, r);
        final split = rect.left + rect.width * 0.62;
        pen.frame(rect, 2);
        pen.rect(Rect.fromLTWH(split, rect.top, u * 2, rect.height));
        pen.disc(_pointerOf(c, r), u * 2);
        pen.flush(canvas, Paint()..color = color);
        _text(canvas, label, Offset((rect.left + split) / 2, c.dy), r * 0.62, color, center: true);
      case BoardShape.label:
        _text(canvas, label, c, r * 0.55, color, center: true);
      case BoardShape.cell:
        pen.frame(Rect.fromCenter(center: c, width: r * 1.3, height: r * 1.3), 1);
        pen.flush(canvas, Paint()..color = Chalk.dim.color.withValues(alpha: 0.4 * t));
        _text(canvas, label, c, r * 0.55, color, center: true);
    }

    if (visited < 0) return;
    final yellow = Chalk.yellow.color;
    final pulse = current ? 0.5 + 0.5 * math.sin(clock.value * 10) : 0.0;
    final reach = node.shape == BoardShape.box ? _boxRect(c, r).width / 2 : r;
    pen.ring(c, reach + u * (3 + pulse * 2), current ? 2 : 1);
    pen.flush(canvas, Paint()..color = yellow.withValues(alpha: current ? 1 : 0.6));
    final badge = c + Offset(reach * 0.8, -r * 1.05);
    pen.disc(badge, r * 0.36);
    pen.flush(canvas, Paint()..color = yellow);
    _text(canvas, '${visited + 1}', badge, r * 0.36, const Color(0xFF27493A), center: true);
  }

  static Rect _boxRect(Offset c, double r) => Rect.fromCenter(center: c, width: r * 2.9, height: r * 1.6);

  static Offset _pointerOf(Offset c, double r) {
    final rect = _boxRect(c, r);
    return Offset(rect.left + rect.width * 0.81, c.dy);
  }

  /// Ponto na borda de [node] (centro [c]) na direção de [toward].
  Offset _rim(BoardNode node, Offset c, Offset toward, double r, double u) {
    final d = toward - c;
    if (d.distance == 0) return c;
    final n = d / d.distance;
    if (node.shape == BoardShape.circle) return c + n * (r + u * 2);
    final Rect rect;
    if (node.shape == BoardShape.box) {
      rect = _boxRect(c, r);
    } else {
      final w = r * 0.55 * math.max(node.label.length, 1) + u * 6;
      rect = Rect.fromCenter(center: c, width: w, height: r * 1.1);
    }
    final hw = rect.width / 2 + u * 2;
    final hh = rect.height / 2 + u * 2;
    final k = math.min(n.dx == 0 ? double.infinity : hw / n.dx.abs(), n.dy == 0 ? double.infinity : hh / n.dy.abs());
    return c + n * k;
  }

  void _paintEdge(
    Canvas canvas,
    BoardEdge e,
    BoardNode from,
    BoardNode to,
    Offset Function(BoardNode) at,
    double r,
    double u,
    double t,
    Chalk chalk,
  ) {
    final a = at(from);
    final b = at(to);
    final len = (b - a).distance;
    if (len == 0) return;
    final normal = Offset(-(b - a).dy, (b - a).dx) / len;
    final control = (a + b) / 2 + normal * e.bend * len;
    final start = from.shape == BoardShape.box && e.directed ? _pointerOf(a, r) : _rim(from, a, control, r, u);
    final end = _rim(to, b, control, r, u);

    const segments = 18;
    final points = [
      for (var i = 0; i <= segments; i++) _bezier(start, control, end, i / segments),
    ];
    final visible = math.max(2, (points.length * t).ceil());
    final pen = PixelPen(u);
    pen.polyline(points.sublist(0, visible), 1.5);
    if (e.directed && t >= 1) {
      pen.arrowHead(end, end - points[segments - 1], r * 0.4, 1.5);
    }
    pen.flush(canvas, Paint()..color = chalk.color.withValues(alpha: chalk.color.a * t));

    final label = e.label;
    if (label != null && t >= 1) {
      final mid = _bezier(start, control, end, 0.5);
      final side = e.bend == 0 ? -1.0 : -e.bend.sign;
      _text(canvas, label, mid + normal * side * r * 0.5, r * 0.45, Chalk.yellow.color, center: true);
    }
  }

  static Offset _bezier(Offset a, Offset c, Offset b, double t) {
    final m = 1 - t;
    return a * (m * m) + c * (2 * m * t) + b * (t * t);
  }

  void _text(
    Canvas canvas,
    String text,
    Offset at,
    double size,
    Color color, {
    bool center = false,
    double maxWidth = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: 'PressStart2P', fontSize: size, color: color, height: 1.3),
      ),
      textAlign: center ? TextAlign.center : TextAlign.left,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    final offset = center ? at - Offset(painter.width / 2, painter.height / 2) : at;
    painter.paint(canvas, offset);
    painter.dispose();
  }

  @override
  bool shouldRepaint(ChalkboardPainter old) =>
      old.board != board || old.step != step || old.shownAt != shownAt || old.title != title;
}
