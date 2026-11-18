// Guias da perseguição: o farol na ilha do Cartógrafo e o contador de
// saltos em cima da cabeça do player.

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

/// "2 / 3" em cima da cabeça do player na perseguição: bolinhas cheias
/// para os saltos dados, vazias para os que restam (ou o custo, no Ato III).
class ChaseTag extends Component {
  ChaseTag({required this.follow}) : super(priority: grafosPriorityBeacon + 1);

  /// Posição dos pés do player.
  final Vector2 Function() follow;

  int? spent;
  int? budget;

  /// Mostra números em vez de bolinhas (custo).
  bool numeric = false;

  final Paint _paint = Paint();
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  final TextPaint _text = TextPaint(
    style: const TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 10,
      color: grafosHudText,
    ),
  );

  @override
  void render(Canvas canvas) {
    final s = spent;
    final b = budget;
    if (s == null || b == null) return;
    final head = follow() - Vector2(0, 92);
    final over = s >= b;
    final color = over ? grafosHudDanger : grafosEdgeTrail;
    if (numeric || b > 6) {
      final text = '$s / $b';
      final width = _text.getLineMetrics(text).width;
      _paint.color = const Color(0xFF07020D).withValues(alpha: 0.7);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: head.toOffset(), width: width + 14, height: 18),
          const Radius.circular(5),
        ),
        _paint,
      );
      _text.render(canvas, text, head + Vector2(1, 1), anchor: Anchor.center);
      return;
    }
    const gap = 14.0;
    final left = head.x - (b - 1) * gap / 2;
    for (var i = 0; i < b; i++) {
      final at = Offset(left + i * gap, head.y);
      if (i < s) {
        _paint.color = color;
        canvas.drawCircle(at, 5, _paint);
      } else {
        _ring.color = color.withValues(alpha: 0.8);
        canvas.drawCircle(at, 5, _ring);
      }
    }
  }
}
