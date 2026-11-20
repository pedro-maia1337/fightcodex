// Guias da caçada: o farol na ilha em que o Cartógrafo está (ou em que vai
// reaparecer) e, em cima da cabeça do player, a seta para essa ilha.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import 'graph_island.dart';

/// Coluna de luz que sobe da ilha-alvo até o céu, com uma seta pulando e o
/// nome do vértice: dá para achar o alvo de longe, mesmo com o zoom aberto.
class TargetBeacon extends Component {
  TargetBeacon({required this.islands}) : super(priority: grafosPriorityBeacon);

  final List<GraphIsland> islands;

  /// Ilha marcada (null: farol apagado).
  int? island;

  /// Cor da luz (dourada na perseguição, vermelha no golpe final).
  Color color = grafosEdgePath;

  double _clock = 0;
  double _alpha = 0;
  final Paint _paint = Paint();
  final TextPaint _label = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 12,
      color: grafosVertexFill,
    ),
  );

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    final target = island == null ? 0.0 : 1.0;
    _alpha += (target - _alpha) * (1 - math.exp(-6 * dt));
  }

  int? _shown;

  @override
  void render(Canvas canvas) {
    final i = island ?? _shown;
    if (i == null || _alpha < 0.02) return;
    _shown = i;
    final ground = islands[i].position;
    final pulse = 0.85 + 0.15 * math.sin(_clock * 4);
    const height = 520.0;
    const half = 34.0;
    _paint.shader = Gradient.linear(
      Offset(ground.x, ground.y),
      Offset(ground.x, ground.y - height),
      [
        color.withValues(alpha: 0.42 * _alpha * pulse),
        color.withValues(alpha: 0),
      ],
    );
    canvas.drawRect(
      Rect.fromLTRB(ground.x - half, ground.y - height, ground.x + half, ground.y),
      _paint,
    );
    _paint.shader = null;

    // Seta pulando acima do Cartógrafo.
    final bob = math.sin(_clock * 5).abs() * 12;
    final tip = Offset(ground.x, ground.y - 130 - bob);
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 16, tip.dy - 20)
      ..lineTo(tip.dx - 6, tip.dy - 20)
      ..lineTo(tip.dx - 6, tip.dy - 38)
      ..lineTo(tip.dx + 6, tip.dy - 38)
      ..lineTo(tip.dx + 6, tip.dy - 20)
      ..lineTo(tip.dx + 16, tip.dy - 20)
      ..close();
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.6 * _alpha);
    canvas.save();
    canvas.translate(2, 2);
    canvas.drawPath(arrow, _paint);
    canvas.restore();
    _paint.color = color.withValues(alpha: _alpha);
    canvas.drawPath(arrow, _paint);

    final label = GrafosLayoutConfig.vertexLabel(i);
    final at = Offset(tip.dx, tip.dy - 54);
    _paint.color = color.withValues(alpha: _alpha);
    canvas.drawCircle(at, 13, _paint);
    _label.render(canvas, label, Vector2(at.dx + 1, at.dy + 1), anchor: Anchor.center);
  }
}

/// Na caçada, acima da cabeça do player: uma seta que aponta para a ilha
/// em que o Cartógrafo vai reaparecer, com a letra dela, e um anel com o
/// tempo que falta para ele chegar lá.
class ChaseTag extends Component {
  ChaseTag({required this.follow, required this.islands})
    : super(priority: grafosPriorityBeacon + 1);

  /// Posição dos pés do player.
  final Vector2 Function() follow;
  final List<GraphIsland> islands;

  /// Ilha em que ele vai reaparecer (null: escondido).
  int? next;

  /// Fração do tempo que ainda falta para ele reaparecer (0..1).
  double timeFraction = 1;

  /// Pisca vermelho por um instante (saiu da rota).
  double _alarm = 0;
  double _clock = 0;

  void alarm() => _alarm = 0.8;

  final Paint _paint = Paint();
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final TextPaint _text = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 13,
      color: grafosVertexFill,
    ),
  );

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    _alarm = math.max(0, _alarm - dt);
  }

  @override
  void render(Canvas canvas) {
    final n = next;
    if (n == null) return;
    final head = follow() - Vector2(0, 96);
    final center = head.toOffset();
    final goal = islands[n].position - Vector2(0, 20);
    final d = goal - head;
    final angle = math.atan2(d.y, d.x);
    final alarm = _alarm > 0 && (_clock * 16).floor().isEven;
    final color = alarm
        ? grafosHudDanger
        : timeFraction < 0.25
        ? Color.lerp(grafosEdgePath, grafosHudDanger, 0.5 + 0.5 * math.sin(_clock * 12))!
        : grafosEdgePath;

    // Disco escuro e o anel do tempo.
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.7);
    canvas.drawCircle(center, 18, _paint);
    _ring
      ..strokeWidth = 3
      ..color = color.withValues(alpha: 0.9);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 18),
      -math.pi / 2,
      2 * math.pi * timeFraction.clamp(0.0, 1.0),
      false,
      _ring,
    );
    _paint.color = color;
    canvas.drawCircle(center, 13, _paint);
    _text.render(
      canvas,
      GrafosLayoutConfig.vertexLabel(n),
      head + Vector2(1, 1),
      anchor: Anchor.center,
    );

    // A seta, fora do disco, apontando para a ilha.
    final push = 4 * math.sin(_clock * 8).abs();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final arrow = Path()
      ..moveTo(36 + push, 0)
      ..lineTo(23 + push, -10)
      ..lineTo(23 + push, 10)
      ..close();
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.6);
    canvas.save();
    canvas.translate(1.5, 1.5);
    canvas.drawPath(arrow, _paint);
    canvas.restore();
    _paint.color = color;
    canvas.drawPath(arrow, _paint);
    canvas.restore();
  }
}
