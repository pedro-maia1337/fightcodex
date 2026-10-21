// HUD da luta: o BossHud compartilhado mais a faixa da estrutura de dados
// (fila da BFS / pilha da DFS) e o contador de saltos da perseguição.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../../../shared/hud/boss_hud.dart';
import '../boss/cartographer_config.dart';
import '../config/grafos_layout_config.dart';
import '../grafos_fx_config.dart';
import '../graph/graph_search.dart';

const BossHudPalette grafosHudPalette = BossHudPalette(
  text: grafosHudText,
  life: grafosHudLife,
  dim: grafosHudDim,
  bossFill: grafosHudBoss,
  danger: grafosHudDanger,
);

/// O que a faixa de baixo mostra agora.
class GrafosHudStrip {
  SearchKind? kind;

  /// Conteúdo da fila/pilha (na pilha, o topo é o último).
  List<int> frontier = const [];

  /// Ordem em que os vértices saíram da fronteira.
  List<int> visited = const [];

  /// Perseguição: saltos dados, limite (menor caminho) e tempo restante.
  int? hops;
  int? hopBudget;
  double? timeLeft;

  /// Dica curta abaixo da estrutura.
  String hint = '';

  void clear() {
    kind = null;
    frontier = const [];
    visited = const [];
    hops = null;
    hopBudget = null;
    timeLeft = null;
    hint = '';
  }
}

class GrafosHud extends BossHud {
  GrafosHud({
    required super.playerHp,
    required super.actLabel,
    required super.bossHp,
    required super.bossExposed,
    required super.hidden,
  }) : super(
         bossName: cartographerName,
         bossThresholds: () => const [],
         palette: grafosHudPalette,
         exposedLabel: 'ENCONTRADO',
         priority: grafosPriorityHud,
       );

  final GrafosHudStrip strip = GrafosHudStrip();

  Vector2 _screen = Vector2(1280, 720);
  final Paint _paint = Paint();
  final Map<(Color, double), TextPaint> _text = {};

  TextPaint _style(Color color, double size) => _text.putIfAbsent(
    (color, size),
    () => TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: size,
        color: color,
        letterSpacing: size * 0.1,
      ),
    ),
  );

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _screen = size.clone();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final unit = (_screen.y / 720).clamp(0.8, 2.0);
    _renderStructure(canvas, unit);
    _renderChase(canvas, unit);
  }

  /// "FILA  [B][E][F]" ou "PILHA [B][E][F]<-topo", e a ordem de visita.
  void _renderStructure(Canvas canvas, double unit) {
    final kind = strip.kind;
    if (kind == null) return;
    final color = kind == SearchKind.dfs ? grafosEdgeDfs : grafosEdgeBfs;
    final cell = 24 * unit;
    final font = 9 * unit;
    final bottom = _screen.y - 30 * unit;
    final items = strip.frontier;

    final label = '${kind.label} · ${kind.frontierLabel}';
    final labelWidth = _style(color, font).getLineMetrics(label).width;
    final cellsWidth = math.max(1, items.length) * (cell + 4 * unit);
    final total = labelWidth + 16 * unit + cellsWidth;
    var x = (_screen.x - total) / 2;
    final top = bottom - cell;

    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x - 14 * unit,
          top - 30 * unit,
          total + 28 * unit,
          cell + 44 * unit,
        ),
        Radius.circular(6 * unit),
      ),
      _paint,
    );

    _style(color, font).render(
      canvas,
      label,
      Vector2(x, top + cell / 2),
      anchor: Anchor.centerLeft,
    );
    x += labelWidth + 16 * unit;

    if (items.isEmpty) {
      _style(grafosHudDim, font).render(
        canvas,
        'vazia',
        Vector2(x, top + cell / 2),
        anchor: Anchor.centerLeft,
      );
    }
    for (var i = 0; i < items.length; i++) {
      // Quem sai primeiro: o início da fila, o topo (fim) da pilha.
      final next = kind == SearchKind.bfs ? i == 0 : i == items.length - 1;
      final rect = Rect.fromLTWH(x, top, cell, cell);
      _paint.color = (next ? color : grafosHudDim).withValues(alpha: 0.9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(3 * unit)),
        _paint,
      );
      _style(next ? const Color(0xFF07020D) : grafosHudText, font).render(
        canvas,
        GrafosLayoutConfig.vertexLabel(items[i]),
        Vector2(rect.center.dx + unit, rect.center.dy + unit),
        anchor: Anchor.center,
      );
      x += cell + 4 * unit;
    }

    final order = strip.visited.map(GrafosLayoutConfig.vertexLabel).join(' ');
    _style(grafosHudText, 7 * unit).render(
      canvas,
      'visitados: $order',
      Vector2(_screen.x / 2, top - 18 * unit),
      anchor: Anchor.center,
    );
  }

  /// Dica da etapa e, na perseguição, o contador de saltos e o tempo,
  /// numa placa logo acima da faixa da fila/pilha.
  void _renderChase(Canvas canvas, double unit) {
    final budget = strip.hopBudget;
    final hops = strip.hops;
    final time = strip.timeLeft;
    final hasCounter = budget != null && hops != null;
    if (strip.hint.isEmpty && !hasCounter) return;

    final hintStyle = _style(grafosHudText, 9 * unit);
    final counter = !hasCounter
        ? ''
        : time == null
        ? 'SALTOS $hops / $budget'
        : 'SALTOS $hops / $budget   ${time.ceil()}s';
    final danger = hasCounter && (hops >= budget || (time ?? 99) < 3);
    final counterStyle = _style(
      danger ? grafosHudDanger : grafosEdgePath,
      13 * unit,
    );
    final width = math.max(
      hintStyle.getLineMetrics(strip.hint).width,
      hasCounter ? counterStyle.getLineMetrics(counter).width : 0.0,
    );
    final height =
        (strip.hint.isEmpty ? 0 : 20 * unit) + (hasCounter ? 26 * unit : 0);
    final bottom = _screen.y - (strip.kind == null ? 40 : 112) * unit;
    final top = bottom - height;

    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.65);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          (_screen.x - width) / 2 - 14 * unit,
          top - 8 * unit,
          width + 28 * unit,
          height + 12 * unit,
        ),
        Radius.circular(6 * unit),
      ),
      _paint,
    );
    var y = top;
    if (strip.hint.isNotEmpty) {
      hintStyle.render(
        canvas,
        strip.hint,
        Vector2(_screen.x / 2, y + 8 * unit),
        anchor: Anchor.center,
      );
      y += 20 * unit;
    }
    if (hasCounter) {
      counterStyle.render(
        canvas,
        counter,
        Vector2(_screen.x / 2, y + 11 * unit),
        anchor: Anchor.center,
      );
    }
  }
}
