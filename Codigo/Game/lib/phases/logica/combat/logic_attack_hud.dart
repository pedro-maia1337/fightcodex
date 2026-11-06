import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../logica_fx_config.dart';
import 'for_orb_combat.dart';
import 'if_else_attack.dart';

/// Instruções de combate persistentes; sem pseudocódigo e sem alterar o WHILE.
class LogicAttackHud extends PositionComponent {
  LogicAttackHud({required this.combat, required this.hidden})
    : super(priority: logicPriorityHud + 1);

  final ForOrbCombat combat;
  final bool Function() hidden;
  Vector2 _screen = Vector2(1280, 720);
  final Paint _paint = Paint();

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _screen = size.clone();
  }

  bool get visible =>
      !hidden() &&
      combat.state != ForOrbState.stopped &&
      combat.state != ForOrbState.waiting &&
      combat.state != ForOrbState.whileLoop;

  void _text(
    Canvas canvas,
    String text,
    double x,
    double y,
    double font,
    Color color, {
    Anchor anchor = Anchor.topLeft,
    double maxWidth = 390,
  }) {
    final style = TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: font,
        color: color,
      ),
    );
    final measured = style.toTextPainter(text).width;
    final scale = math.min(1.0, maxWidth / math.max(1, measured));
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(scale);
    style.render(canvas, text, Vector2.zero(), anchor: anchor);
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    if (!visible) return;
    final unit = math.min(
      (_screen.y / 720).clamp(0.7, 1.6),
      (_screen.x - 24) / 420,
    );
    canvas.save();
    canvas.translate((_screen.x - 420 * unit) / 2, 78 * unit);
    canvas.scale(unit);
    _paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xE6191728);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 420, 108),
        const Radius.circular(5),
      ),
      _paint,
    );
    _paint
      ..color = logicCyan.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 420, 108),
        const Radius.circular(5),
      ),
      _paint,
    );
    if (combat.state == ForOrbState.ifElse) {
      _ifElse(canvas);
    } else {
      _for(canvas);
    }
    canvas.restore();
  }

  void _bar(Canvas canvas, double progress, Color color) {
    _paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF40394E);
    canvas.drawRect(const Rect.fromLTWH(14, 95, 392, 4), _paint);
    _paint.color = color;
    canvas.drawRect(
      Rect.fromLTWH(14, 95, 392 * progress.clamp(0, 1), 4),
      _paint,
    );
  }

  void _for(Canvas canvas) {
    final exhausted = combat.state == ForOrbState.exhausted;
    final next = math.min(combat.explodedCount + 1, combat.repetitions);
    _text(
      canvas,
      exhausted
          ? 'FOR  |  SEQUÊNCIA ENCERRADA'
          : 'FOR  |  EXPLOSÃO $next DE ${combat.repetitions}',
      14,
      12,
      10,
      logicCyanHot,
    );
    final left = 210 - (combat.repetitions - 1) * 23;
    for (var i = 0; i < combat.repetitions; i++) {
      final done = i < combat.explodedCount;
      final lit = i < combat.litCount;
      final current = !done && i == combat.explodedCount;
      final color = done
          ? const Color(0xFF686574)
          : current
          ? logicAmberHot
          : logicCyan;
      _paint
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: lit ? 0.9 : 0.18);
      canvas.drawCircle(Offset(left + i * 46, 48), 13, _paint);
      _text(
        canvas,
        done ? '×' : '${i + 1}',
        left + i * 46,
        48,
        10,
        lit ? const Color(0xFF171626) : logicCyanHot,
        anchor: Anchor.center,
      );
      if (current) {
        _paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = logicAmberHot;
        canvas.drawCircle(Offset(left + i * 46, 48), 17, _paint);
      }
    }
    _text(
      canvas,
      exhausted
          ? 'CONTRA-ATAQUE: APROXIME-SE E USE J'
          : 'PULE OU SAIA DA PONTE LARANJA',
      210,
      76,
      9,
      exhausted ? logicCyanHot : logicAmberHot,
      anchor: Anchor.topCenter,
    );
    final progress = exhausted
        ? 1.0
        : combat.orbs.length > combat.explodedCount
        ? 1 -
              combat.orbs[combat.explodedCount].timeToExplosion /
                  ForOrbCombat.warningLead
        : 0.0;
    _bar(canvas, progress, exhausted ? logicCyan : logicAmberHot);
  }

  void _ifElse(Canvas canvas) {
    final attack = combat.ifElse;
    if (attack == null) return;
    final scanning = attack.state == IfElseState.scanning;
    final recovery = attack.state == IfElseState.recovery;
    _text(
      canvas,
      scanning
          ? 'IF / ELSE  |  LENDO SUA ALTURA'
          : recovery
          ? 'IF / ELSE  |  ATAQUE ENCERRADO'
          : 'IF / ELSE  |  DECISÃO TOMADA',
      14,
      12,
      10,
      logicCyanHot,
    );
    final low = attack.lowBranch;
    void branch(bool isLow, double y, String label) {
      final chosen = low == isLow;
      _paint
        ..style = PaintingStyle.fill
        ..color = chosen
            ? logicAmber.withValues(alpha: 0.22)
            : const Color(0xFF252235);
      canvas.drawRect(Rect.fromLTWH(12, y - 4, 396, 22), _paint);
      _text(
        canvas,
        '${chosen ? '>' : ' '} $label',
        20,
        y,
        9,
        chosen ? logicAmberHot : logicCyanHot,
      );
    }

    branch(true, 35, 'PONTE BAIXA: ONDA NO CHÃO → PULE');
    branch(false, 61, 'PONTE ALTA: TIRO → SAIA DA MIRA');
    final side = attack.dangerousLeft ? 'ESQUERDA' : 'DIREITA';
    _text(
      canvas,
      scanning
          ? 'MUDE DE ALTURA ANTES DA DECISÃO'
          : recovery && !attack.wasHit
          ? 'CONTRA-ATAQUE: ATAQUE COM J'
          : 'LADO PERIGOSO: $side  |  CYAN TROCA O LADO',
      210,
      83,
      7,
      logicAmberHot,
      anchor: Anchor.topCenter,
    );
    _bar(
      canvas,
      scanning
          ? attack.elapsed / attack.scanTime
          : attack.state == IfElseState.warning
          ? attack.elapsed / attack.warningTime
          : 1,
      scanning ? logicCyan : logicAmberHot,
    );
  }
}
