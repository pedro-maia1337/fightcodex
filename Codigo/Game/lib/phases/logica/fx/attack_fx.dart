// Efeitos dos ataques do `for` e do `while`: o tiro do canhão que acende
// um orbe, a zona de perigo sobre a ponte da volta, o feixe que desce na
// explosão e o marcador do alvo que quebra o laço (`while`).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../logica_fx_config.dart';

double _easeOut(double t) {
  final k = 1 - t.clamp(0.0, 1.0);
  return 1 - k * k * k;
}

// ---------------------------------------------------------------------------
// for
// ---------------------------------------------------------------------------

/// O tiro do canhão do `for`: uma esfera ciano que voa até o orbe em
/// [flight] s (sem rastro de linha: só a cabeça e faíscas) e avisa
/// [onArrive] ao chegar.
class CannonShot extends PositionComponent {
  CannonShot({
    required Vector2 from,
    required this.to,
    required this.onArrive,
    this.flight = 0.14,
  }) : _from = from.clone(),
       super(position: from.clone(), priority: logicPriorityProjectile);

  final Vector2 _from;
  final Vector2 to;
  final double flight;
  final void Function() onArrive;
  double _age = 0;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    final k = (_age / flight).clamp(0.0, 1.0);
    // Leve arco para cima (o canhão aponta para o alto).
    final lift = math.sin(k * math.pi) * 26;
    position
      ..setFrom(_from + (to - _from) * _easeOut(k))
      ..y -= lift;
    if (k >= 1) {
      onArrive();
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final pulse = 0.85 + 0.15 * math.sin(_age * 90);
    _paint.shader = Gradient.radial(Offset.zero, 22 * pulse, [
      const Color(0xFFFFFFFF).withValues(alpha: 0.95),
      logicCyanHot.withValues(alpha: 0.7),
      logicCyan.withValues(alpha: 0),
    ], const [0, 0.35, 1]);
    canvas.drawCircle(Offset.zero, 22 * pulse, _paint);
  }
}

/// A zona de perigo de uma ponte do laço: uma coluna vermelha sobre a
/// ponte, faixas de alerta no piso e uma barra de contagem (sob o orbe)
/// que enche até a explosão. Some sozinha em [duration] s.
class BridgeDangerZone extends PositionComponent {
  BridgeDangerZone({
    required this.area,
    required this.floors,
    required this.duration,
    required this.labelX,
    required this.barY,
  }) : super(priority: logicPriorityGroundFx);

  final Rect area;

  /// Onde fica a contagem (sob o orbe da ponte).
  final double labelX;

  /// As alturas dos pisos da ponte (onde as faixas de alerta vão).
  final List<double> floors;
  final double duration;

  /// Altura da barra de contagem (logo abaixo do orbe).
  final double barY;
  double _age = 0;
  final Paint _paint = Paint();

  double get progress => (_age / duration).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration + 0.05) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = progress;
    final appear = _easeOut(math.min(1, _age / 0.12));
    final blink = 0.5 + 0.5 * math.sin(_age * (18 + 26 * k));
    final a = area;
    // Coluna: escurece em cima, arde embaixo; fica mais forte no fim.
    _paint
      ..style = PaintingStyle.fill
      ..shader = Gradient.linear(
        Offset(0, a.top),
        Offset(0, a.bottom),
        [
          logicDanger.withValues(alpha: 0.04 * appear),
          logicDanger.withValues(alpha: (0.22 + 0.3 * k) * appear * (0.7 + 0.3 * blink)),
          logicMagma.withValues(alpha: (0.18 + 0.2 * k) * appear),
        ],
        const [0, 0.6, 1],
      );
    canvas.drawRect(a, _paint);
    _paint.shader = null;
    // Bordas laterais da coluna.
    _paint.color = logicDanger.withValues(alpha: (0.35 + 0.45 * k) * appear * blink);
    canvas
      ..drawRect(Rect.fromLTWH(a.left, a.top + 20, 2, a.height - 20), _paint)
      ..drawRect(Rect.fromLTWH(a.right - 2, a.top + 20, 2, a.height - 20), _paint);
    // Faixas de alerta em cada piso.
    for (final y in floors) {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(a.left, y - 6, a.right, y + 2));
      _paint.color = logicAmberHot.withValues(alpha: (0.5 + 0.4 * blink) * appear);
      final shift = (_age * 60) % 20;
      for (var x = a.left - 20 + shift; x < a.right + 20; x += 20) {
        final path = Path()
          ..moveTo(x, y + 2)
          ..lineTo(x + 8, y + 2)
          ..lineTo(x + 16, y - 6)
          ..lineTo(x + 8, y - 6)
          ..close();
        canvas.drawPath(path, _paint);
      }
      canvas.restore();
    }
    // Contagem: uma barra que enche no alto da coluna.
    final barW = math.min(80.0, a.width - 24);
    final bar = Rect.fromCenter(
      center: Offset(labelX, barY),
      width: barW,
      height: 7,
    );
    _paint.color = const Color(0xCC07020D);
    canvas.drawRect(bar.inflate(2), _paint);
    _paint.color = Color.lerp(logicAmberHot, logicDanger, k)!.withValues(alpha: appear);
    canvas.drawRect(
      Rect.fromLTWH(bar.left, bar.top, bar.width * k, bar.height),
      _paint,
    );
  }
}

/// O orbe mergulha na ponte: um feixe vertical que nasce fino, engrossa
/// num clarão branco e some, de [top] até [bottom] em [x].
class OrbStrikeBeam extends Component {
  OrbStrikeBeam({
    required this.x,
    required this.top,
    required this.bottom,
    this.width = 70,
    this.duration = 0.32,
  }) : super(priority: logicPriorityImpactFx);

  final double x;
  final double top;
  final double bottom;
  final double width;
  final double duration;
  double _age = 0;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    if (_age >= duration) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = (_age / duration).clamp(0.0, 1.0);
    // A frente desce no primeiro quinto; depois o feixe aperta e apaga.
    final reach = _easeOut(math.min(1, k * 5));
    final end = top + (bottom - top) * reach;
    final fade = k < 0.25 ? 1.0 : 1 - (k - 0.25) / 0.75;
    final w = width * (k < 0.2 ? 0.4 + 3 * k : 1 - 0.7 * (k - 0.2));
    for (final (scale, color, alpha) in [
      (1.0, logicAmber, 0.35),
      (0.5, logicAmberHot, 0.7),
      (0.18, const Color(0xFFFFFFFF), 0.95),
    ]) {
      final half = w * scale / 2;
      _paint.shader = Gradient.linear(
        Offset(x - half, 0),
        Offset(x + half, 0),
        [
          color.withValues(alpha: 0),
          color.withValues(alpha: alpha * fade),
          color.withValues(alpha: 0),
        ],
        const [0, 0.5, 1],
      );
      canvas.drawRect(Rect.fromLTRB(x - half, top, x + half, end), _paint);
    }
    _paint.shader = null;
  }
}

// ---------------------------------------------------------------------------
// while: o alvo que quebra o laço
// ---------------------------------------------------------------------------

/// Destaca o que o jogador tem de golpear para quebrar o `while` (o
/// cristal laranja, a runa `x = x + 1`):
/// - anel duplo girando e pulsando em volta do alvo;
/// - seta quicando acima com "GOLPEIE!";
/// - um fio de energia pontilhado do alvo até o escudo da Sentinela, com
///   pulsos correndo para ela (é o alvo que alimenta o laço);
/// - fora da tela, uma seta na borda apontando para o alvo.
class LoopTargetMarker extends Component {
  LoopTargetMarker({
    required this.target,
    required this.source,
    required this.camera,
    this.label = 'GOLPEIE!',
    this.color = logicAmberHot,
    this.radius = 48,
  }) : super(priority: logicPriorityRune + 1);

  /// Centro do alvo, no mundo (segue a runa quando ela muda de lugar).
  final Vector2 Function() target;

  /// De onde o laço tira força (o peito da Sentinela).
  final Vector2 Function() source;
  final CameraComponent camera;
  final String label;
  final Color color;
  final double radius;

  double _clock = 0;
  double _appear = 0;
  bool _leaving = false;
  final Paint _paint = Paint();
  final Paint _glow = Paint()..blendMode = BlendMode.plus;

  /// Some suavemente e se remove.
  void dismiss() => _leaving = true;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    if (_leaving) {
      _appear -= dt * 4;
      if (_appear <= 0) removeFromParent();
    } else {
      _appear = math.min(1, _appear + dt * 3);
    }
  }

  TextPaint _text(double size, double alpha) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: size,
      color: color.withValues(alpha: alpha),
      shadows: [Shadow(color: const Color(0xFF07020D).withValues(alpha: alpha), offset: const Offset(2, 2))],
    ),
  );

  @override
  void render(Canvas canvas) {
    final a = _easeOut(_appear);
    if (a <= 0.01) return;
    final t = target();
    final c = t.toOffset();
    _renderTether(canvas, source().toOffset(), c, a);

    // Brilho de fundo pulsando.
    final beat = 0.5 + 0.5 * math.sin(_clock * 6);
    _glow.shader = Gradient.radial(c, radius * 1.6, [
      color.withValues(alpha: (0.28 + 0.2 * beat) * a),
      color.withValues(alpha: 0),
    ]);
    canvas.drawCircle(c, radius * 1.6, _glow);

    // Anéis: um cheio que respira e um tracejado girando.
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = color.withValues(alpha: (0.6 + 0.35 * beat) * a);
    canvas.drawCircle(c, radius + 4 * beat, _paint);
    _paint
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = logicDanger.withValues(alpha: 0.85 * a);
    const dashes = 6;
    for (var i = 0; i < dashes; i++) {
      final start = _clock * 2.2 + i * math.pi * 2 / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius + 14),
        start,
        math.pi / dashes,
        false,
        _paint,
      );
    }
    // Ondas que se abrem do alvo.
    final wave = (_clock * 1.2) % 1.0;
    _paint
      ..strokeWidth = 2
      ..color = color.withValues(alpha: (1 - wave) * 0.6 * a);
    canvas.drawCircle(c, radius + 14 + wave * 40, _paint);

    // Seta quicando acima.
    final bounce = math.sin(_clock * 7).abs() * 12;
    final tip = Offset(c.dx, c.dy - radius - 26 - bounce);
    _paint
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: a);
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 16, tip.dy - 18)
      ..lineTo(tip.dx - 6, tip.dy - 18)
      ..lineTo(tip.dx - 6, tip.dy - 34)
      ..lineTo(tip.dx + 6, tip.dy - 34)
      ..lineTo(tip.dx + 6, tip.dy - 18)
      ..lineTo(tip.dx + 16, tip.dy - 18)
      ..close();
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.8 * a);
    canvas.drawPath(arrow.shift(const Offset(2, 2)), _paint);
    _paint.color = color.withValues(alpha: a);
    canvas.drawPath(arrow, _paint);
    // O texto fica sobre uma placa escura e nunca sai da tela.
    const fontSize = 12.0;
    final textW = label.length * fontSize + 14;
    var lx = tip.dx;
    if (camera.parent != null) {
      final view = camera.visibleWorldRect.deflate(8);
      if (view.width > textW) {
        lx = lx.clamp(view.left + textW / 2, view.right - textW / 2);
      }
    }
    final ly = tip.dy - 50;
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.7 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(lx, ly), width: textW, height: 24),
        const Radius.circular(4),
      ),
      _paint,
    );
    _text(fontSize, a).render(canvas, label, Vector2(lx, ly), anchor: Anchor.center);

    _renderOffscreen(canvas, t, a);
  }

  /// O fio do alvo até a Sentinela: pontos que pulsam correndo para ela.
  void _renderTether(Canvas canvas, Offset from, Offset to, double a) {
    final line = from - to;
    final length = line.distance;
    if (length < 40) return;
    final dir = line / length;
    const gap = 18.0;
    final flow = (_clock * 90) % gap;
    _paint.style = PaintingStyle.fill;
    for (var d = radius + 16 + flow; d < length - 30; d += gap) {
      final p = to + dir * d;
      // Um pulso mais forte corre pela linha.
      final pulse = math.max(0.0, 1 - ((d - (_clock * 260) % length).abs() / 60));
      final s = 2.5 + 2.5 * pulse;
      _paint.color = color.withValues(alpha: (0.45 + 0.55 * pulse) * a);
      canvas.drawRect(Rect.fromCenter(center: p, width: s, height: s), _paint);
    }
  }

  /// Fora da tela: uma seta na borda visível apontando para o alvo.
  void _renderOffscreen(Canvas canvas, Vector2 t, double a) {
    if (camera.parent == null) return;
    final view = camera.visibleWorldRect.deflate(60);
    if (view.isEmpty || view.contains(t.toOffset())) return;
    final center = view.center;
    final dir = Offset(t.x - center.dx, t.y - center.dy);
    final len = dir.distance;
    if (len < 1) return;
    final u = dir / len;
    // Onde a reta do centro ao alvo cruza a borda.
    final sx = u.dx == 0 ? double.infinity : (view.width / 2) / u.dx.abs();
    final sy = u.dy == 0 ? double.infinity : (view.height / 2) / u.dy.abs();
    final edge = center + u * math.min(sx, sy);
    final pulse = 0.75 + 0.25 * math.sin(_clock * 8);
    final angle = math.atan2(u.dy, u.dx);
    canvas
      ..save()
      ..translate(edge.dx, edge.dy)
      ..rotate(angle);
    final arrow = Path()
      ..moveTo(22, 0)
      ..lineTo(-10, -16)
      ..lineTo(-4, 0)
      ..lineTo(-10, 16)
      ..close();
    _paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF07020D).withValues(alpha: 0.7 * a);
    canvas.drawCircle(Offset.zero, 30, _paint);
    _paint.color = color.withValues(alpha: pulse * a);
    canvas
      ..drawPath(arrow, _paint)
      ..restore();
    // O texto vai logo abaixo (ou acima) da seta, puxado para dentro da
    // tela, sobre uma placa escura para ler por cima de qualquer fundo.
    const fontSize = 9.0;
    final textW = label.length * fontSize + 12;
    final below = edge.dy < view.bottom - 50;
    final cx = (edge.dx - u.dx * 10).clamp(view.left + textW / 2, view.right - textW / 2);
    final cy = edge.dy + (below ? 46 : -46);
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.75 * a);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: textW, height: 20),
        const Radius.circular(4),
      ),
      _paint,
    );
    _text(fontSize, a).render(canvas, label, Vector2(cx, cy), anchor: Anchor.center);
  }
}
