// Desenho em "pixels gordos": linhas e círculos viram quadradinhos de lado
// [PixelPen.u], alinhados numa grade, para combinar com a pixel art.

import 'dart:math' as math;
import 'dart:ui';

class PixelPen {
  PixelPen(this.u);

  /// Lado de cada pixel, em pixels de tela.
  final double u;

  final Path _path = Path();

  double _snap(double v) => (v / u).floorToDouble() * u;

  void dot(double x, double y, [double size = 1]) {
    _path.addRect(Rect.fromLTWH(_snap(x), _snap(y), u * size, u * size));
  }

  /// Retângulo cheio, com as bordas na grade.
  void rect(Rect r) {
    final left = _snap(r.left);
    final top = _snap(r.top);
    _path.addRect(Rect.fromLTRB(left, top, math.max(left + u, _snap(r.right)), math.max(top + u, _snap(r.bottom))));
  }

  /// Contorno de [r] com [thickness] pixels de espessura.
  void frame(Rect r, [double thickness = 1]) {
    final t = u * thickness;
    rect(Rect.fromLTWH(r.left, r.top, r.width, t));
    rect(Rect.fromLTWH(r.left, r.bottom - t, r.width, t));
    rect(Rect.fromLTWH(r.left, r.top, t, r.height));
    rect(Rect.fromLTWH(r.right - t, r.top, t, r.height));
  }

  void line(Offset a, Offset b, [double width = 1]) {
    final steps = math.max(1, ((b - a).distance / u).ceil());
    final half = u * (width - 1) / 2;
    for (var i = 0; i <= steps; i++) {
      final p = Offset.lerp(a, b, i / steps)!;
      dot(p.dx - half, p.dy - half, width);
    }
  }

  /// Polilinha que passa por [points].
  void polyline(List<Offset> points, [double width = 1]) {
    for (var i = 1; i < points.length; i++) {
      line(points[i - 1], points[i], width);
    }
  }

  /// Anel com raio externo [r] e [thickness] pixels de espessura.
  void ring(Offset c, double r, [double thickness = 1]) => _circle(c, r, r - u * thickness);

  void disc(Offset c, double r) => _circle(c, r, -1);

  void _circle(Offset c, double outer, double inner) {
    final x0 = _snap(c.dx - outer);
    final y0 = _snap(c.dy - outer);
    for (var y = y0; y <= c.dy + outer; y += u) {
      for (var x = x0; x <= c.dx + outer; x += u) {
        final d = (Offset(x + u / 2, y + u / 2) - c).distance;
        if (d <= outer && d > inner) _path.addRect(Rect.fromLTWH(x, y, u, u));
      }
    }
  }

  /// Ponta de seta em [tip], apontando na direção [dir].
  void arrowHead(Offset tip, Offset dir, double length, [double width = 1]) {
    final n = dir.distance == 0 ? const Offset(1, 0) : dir / dir.distance;
    for (final angle in const [2.6, -2.6]) {
      final c = math.cos(angle);
      final s = math.sin(angle);
      final wing = Offset(n.dx * c - n.dy * s, n.dx * s + n.dy * c);
      line(tip, tip + wing * length, width);
    }
  }

  /// Desenha o que foi acumulado com [paint] e começa de novo.
  void flush(Canvas canvas, Paint paint) {
    canvas.drawPath(_path, paint);
    _path.reset();
  }
}
