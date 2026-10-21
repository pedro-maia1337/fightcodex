// Desenhos da prova em pixel art: mesa, folha, bolinhas marcadas a lápis e
// a correção em caneta vermelha.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/fx/pixel_pen.dart';

abstract final class ExamColors {
  static const paper = Color(0xFFF4ECD6);
  static const paperShade = Color(0xFFE3D6B4);
  static const paperEdge = Color(0xFFB9A57A);
  static const card = Color(0xFFE6F0DF);
  static const cardEdge = Color(0xFF8DB08A);
  static const cardInk = Color(0xFF3E7A55);
  static const ink = Color(0xFF2B2F4A);
  static const inkMuted = Color(0xFF6E6A7E);
  static const pencil = Color(0xFF45444F);
  static const red = Color(0xFFC8323C);
  static const margin = Color(0xFFE59A9A);
  static const highlight = Color(0xB3FFF09A);
  static const desk = Color(0xFF6B472B);
  static const deskDark = Color(0xFF3A2616);
}

/// Mesa de madeira que fica atrás da prova, com um lápis e uma borracha.
class DeskPainter extends CustomPainter {
  const DeskPainter({required this.u, required this.origin});

  /// Tamanho do pixel.
  final double u;

  /// Canto da área de 1280x720 (em pixels de tela) usada pelo layout.
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    final plank = u * 30;
    final rng = math.Random(11);
    for (var y = 0.0, i = 0; y < size.height; y += plank, i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, plank),
        Paint()..color = i.isEven ? ExamColors.desk : const Color(0xFF633F25),
      );
      pen.rect(Rect.fromLTWH(0, y + plank - u, size.width, u));
      // Veios da madeira.
      for (var k = 0; k < size.width / (u * 30); k++) {
        final gx = rng.nextDouble() * size.width;
        final gy = y + u * (2 + rng.nextInt(math.max(1, (plank / u).floor() - 4)));
        pen.rect(Rect.fromLTWH(gx, gy, u * (6 + rng.nextInt(20)), u));
      }
      // Emendas das tábuas, desencontradas.
      final seam = (i.isEven ? 0.3 : 0.7) * size.width + rng.nextDouble() * u * 40;
      pen.rect(Rect.fromLTWH(seam, y, u, plank));
    }
    pen.flush(canvas, Paint()..color = const Color(0x55301C0E));

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.9,
          colors: const [Color(0x00000000), Color(0x99000000)],
        ).createShader(Offset.zero & size),
    );

    _pencil(canvas, origin + Offset(u * 14, u * 128));
    _eraser(canvas, origin + Offset(u * 10, u * 96));
  }

  void _pencil(Canvas canvas, Offset at) {
    final pen = PixelPen(u);
    final body = Rect.fromLTWH(at.dx, at.dy, u * 7, u * 70);
    canvas.drawRect(body.translate(u * 2, u * 2), Paint()..color = const Color(0x55000000));
    pen.rect(body);
    pen.flush(canvas, Paint()..color = const Color(0xFFF2C14E));
    pen.rect(Rect.fromLTWH(body.left + u * 2, body.top, u, body.height));
    pen.flush(canvas, Paint()..color = const Color(0xFFD9A233));
    // Borracha e anel de metal no topo.
    pen.rect(Rect.fromLTWH(body.left, body.top - u * 8, body.width, u * 5));
    pen.flush(canvas, Paint()..color = const Color(0xFFF28CA0));
    pen.rect(Rect.fromLTWH(body.left, body.top - u * 3, body.width, u * 3));
    pen.flush(canvas, Paint()..color = const Color(0xFFB8B8C4));
    // Ponta apontada.
    for (var r = 0; r < 6; r++) {
      final inset = u * (r * 0.6);
      pen.rect(Rect.fromLTWH(body.left + inset, body.bottom + u * r, body.width - inset * 2, u));
    }
    pen.flush(canvas, Paint()..color = const Color(0xFFE8C79A));
    pen.rect(Rect.fromLTWH(body.left + u * 3, body.bottom + u * 5, u, u * 2));
    pen.flush(canvas, Paint()..color = ExamColors.pencil);
  }

  void _eraser(Canvas canvas, Offset at) {
    final pen = PixelPen(u);
    final r = Rect.fromLTWH(at.dx, at.dy, u * 14, u * 8);
    canvas.drawRect(r.translate(u * 2, u * 2), Paint()..color = const Color(0x55000000));
    pen.rect(r);
    pen.flush(canvas, Paint()..color = const Color(0xFFF7F3EA));
    pen.rect(Rect.fromLTWH(r.left, r.top, u * 6, r.height));
    pen.flush(canvas, Paint()..color = const Color(0xFF5A8FD6));
  }

  @override
  bool shouldRepaint(DeskPainter old) => old.u != u || old.origin != origin;
}

/// Folha de prova: papel com furos, margem vermelha e a orelha dobrada.
class PaperPainter extends CustomPainter {
  const PaperPainter({
    required this.u,
    this.color = ExamColors.paper,
    this.edge = ExamColors.paperEdge,
    this.holes = true,
    this.marginX,
    this.dogEar = true,
  });

  final double u;
  final Color color;
  final Color edge;
  final bool holes;

  /// Posição da margem vermelha; null não desenha.
  final double? marginX;
  final bool dogEar;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    final ear = dogEar ? u * 12 : 0.0;
    final shape = Path()
      ..moveTo(u, 0)
      ..lineTo(size.width - ear - u, 0)
      ..lineTo(size.width, ear + u)
      ..lineTo(size.width, size.height - u)
      ..lineTo(size.width - u, size.height)
      ..lineTo(u, size.height)
      ..lineTo(0, size.height - u)
      ..lineTo(0, u)
      ..close();
    canvas.drawPath(shape.shift(Offset(u * 3, u * 3)), Paint()..color = const Color(0x66000000));
    canvas.drawPath(shape, Paint()..color = color);

    // Fibras do papel.
    final rng = math.Random(5);
    for (var i = 0; i < size.width * size.height / (u * u * 90); i++) {
      pen.dot(rng.nextDouble() * size.width, rng.nextDouble() * size.height);
    }
    pen.flush(canvas, Paint()..color = const Color(0x14000000));

    final mx = marginX;
    if (mx != null) {
      pen.rect(Rect.fromLTWH(mx, 0, u, size.height));
      pen.rect(Rect.fromLTWH(mx + u * 2, 0, u, size.height));
      pen.flush(canvas, Paint()..color = ExamColors.margin);
    }

    if (holes) {
      for (final f in const [0.15, 0.5, 0.85]) {
        final c = Offset(u * 9, size.height * f);
        pen.disc(c, u * 4);
        pen.flush(canvas, Paint()..color = ExamColors.deskDark);
        pen.ring(c, u * 4.5, 1);
        pen.flush(canvas, Paint()..color = ExamColors.paperShade);
      }
    }

    // Contorno, com o corte da orelha.
    pen.rect(Rect.fromLTWH(u, 0, size.width - ear - u * 2, u));
    pen.rect(Rect.fromLTWH(u, size.height - u, size.width - u * 2, u));
    pen.rect(Rect.fromLTWH(0, u, u, size.height - u * 2));
    pen.rect(Rect.fromLTWH(size.width - u, ear + u, u, size.height - ear - u * 2));
    if (dogEar) pen.line(Offset(size.width - ear - u, 0), Offset(size.width - u, ear));
    pen.flush(canvas, Paint()..color = edge);

    if (dogEar) {
      final fold = Path()
        ..moveTo(size.width - ear - u, 0)
        ..lineTo(size.width - ear - u, ear)
        ..lineTo(size.width - u, ear)
        ..close();
      canvas.drawPath(fold, Paint()..color = ExamColors.paperShade);
      pen.rect(Rect.fromLTWH(size.width - ear - u, 0, u, ear));
      pen.rect(Rect.fromLTWH(size.width - ear - u, ear, ear, u));
      pen.flush(canvas, Paint()..color = edge);
    }
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.u != u || old.color != color || old.marginX != marginX || old.holes != holes;
}

/// Bolinha de alternativa. [fill] vai de 0 a 1 enquanto o lápis preenche,
/// de baixo para cima.
class BubblePainter extends CustomPainter {
  const BubblePainter({
    required this.u,
    required this.letter,
    required this.fill,
    this.ink = ExamColors.ink,
    this.circled = false,
    this.crossed = false,
  });

  final double u;
  final String letter;
  final double fill;
  final Color ink;

  /// Gabarito: círculo vermelho em volta.
  final bool circled;

  /// Marcada errada: X vermelho por cima.
  final bool crossed;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - u;
    pen.ring(c, r, 1);
    pen.flush(canvas, Paint()..color = ink);

    if (fill < 1) {
      final painter = TextPainter(
        text: TextSpan(
          text: letter,
          style: TextStyle(fontFamily: 'PressStart2P', fontSize: r * 0.95, color: ink.withValues(alpha: 0.75)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, c - Offset(painter.width / 2, painter.height / 2 - r * 0.05));
      painter.dispose();
    }

    if (fill > 0) {
      // Rabisco de lápis: um disco com falhinhas, subindo com o [fill].
      final top = c.dy + r - (r * 2) * fill;
      final inner = r - u * 1.5;
      for (var y = c.dy - inner; y <= c.dy + inner; y += u) {
        if (y < top) continue;
        for (var x = c.dx - inner; x <= c.dx + inner; x += u) {
          if ((Offset(x + u / 2, y + u / 2) - c).distance > inner) continue;
          final gap = ((x / u).floor() * 7 + (y / u).floor() * 13) % 11 == 0;
          if (!gap) pen.dot(x, y);
        }
      }
      pen.flush(canvas, Paint()..color = ExamColors.pencil);
    }

    if (circled) {
      pen.ring(c, r + u * 4, 2);
      pen.flush(canvas, Paint()..color = ExamColors.red);
    }
    if (crossed) {
      final d = r + u * 2;
      pen.line(c + Offset(-d, -d), c + Offset(d, d), 2);
      pen.line(c + Offset(-d, d), c + Offset(d, -d), 2);
      pen.flush(canvas, Paint()..color = ExamColors.red);
    }
  }

  @override
  bool shouldRepaint(BubblePainter old) =>
      old.fill != fill || old.circled != circled || old.crossed != crossed || old.ink != ink || old.u != u;
}

/// Certo (✓) ou errado (✗) em caneta vermelha. [progress] desenha o traço.
class RedMarkPainter extends CustomPainter {
  const RedMarkPainter({required this.u, required this.right, this.progress = 1});

  final double u;
  final bool right;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    Offset p(double x, double y) => Offset(size.width * x, size.height * y);
    final strokes = right
        ? [
            [p(.08, .55), p(.38, .88)],
            [p(.38, .88), p(.95, .1)],
          ]
        : [
            [p(.12, .12), p(.88, .88)],
            [p(.88, .12), p(.12, .88)],
          ];
    for (var i = 0; i < strokes.length; i++) {
      final t = (progress * strokes.length - i).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final a = strokes[i][0];
      final b = strokes[i][1];
      pen.line(a, Offset.lerp(a, b, t)!, 2);
    }
    pen.flush(canvas, Paint()..color = ExamColors.red);
  }

  @override
  bool shouldRepaint(RedMarkPainter old) => old.right != right || old.progress != progress || old.u != u;
}

/// Círculo de caneta, meio torto, em volta da nota.
class RedCirclePainter extends CustomPainter {
  const RedCirclePainter({required this.u, required this.progress});

  final double u;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = PixelPen(u);
    final c = size.center(Offset.zero);
    final rx = size.width / 2 - u * 2;
    final ry = size.height / 2 - u * 2;
    const turns = 1.15;
    final steps = (60 * progress).ceil();
    final points = [
      for (var i = 0; i <= steps; i++)
        () {
          final a = -2.2 + i / 60 * turns * 2 * math.pi;
          final wobble = 1 + 0.06 * math.sin(a * 3);
          return c + Offset(math.cos(a) * rx * wobble, math.sin(a) * ry * wobble);
        }(),
    ];
    pen.polyline(points, 2);
    pen.flush(canvas, Paint()..color = ExamColors.red);
  }

  @override
  bool shouldRepaint(RedCirclePainter old) => old.progress != progress || old.u != u;
}

/// Contorno em pixels, para caixas e botões de papel.
class PixelBoxPainter extends CustomPainter {
  const PixelBoxPainter({required this.u, required this.color, this.fill, this.thickness = 1});

  final double u;
  final Color color;
  final Color? fill;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final f = fill;
    if (f != null) canvas.drawRect(rect.deflate(u), Paint()..color = f);
    final pen = PixelPen(u);
    final t = u * thickness;
    // Cantos recortados de um pixel.
    pen.rect(Rect.fromLTWH(t, 0, size.width - t * 2, t));
    pen.rect(Rect.fromLTWH(t, size.height - t, size.width - t * 2, t));
    pen.rect(Rect.fromLTWH(0, t, t, size.height - t * 2));
    pen.rect(Rect.fromLTWH(size.width - t, t, t, size.height - t * 2));
    pen.flush(canvas, Paint()..color = color);
  }

  @override
  bool shouldRepaint(PixelBoxPainter old) =>
      old.color != color || old.fill != fill || old.u != u || old.thickness != thickness;
}
