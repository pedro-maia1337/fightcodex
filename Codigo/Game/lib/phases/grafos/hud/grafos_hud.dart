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
import '../world/graph_overlay.dart' show searchColorOf;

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

  /// Conteúdo da fila/pilha/heap (na pilha, o topo é o último; no heap,
  /// do menor custo para o maior, com os custos em [frontierCosts]).
  List<int> frontier = const [];
  List<int> frontierCosts = const [];

  /// Antecipe a pilha: esconde quem sai primeiro (vira "?").
  bool hideNext = false;

  /// Ordem em que os vértices saíram da fronteira.
  List<int> visited = const [];

  /// Perseguição: saltos dados, limite (menor caminho) e tempo restante.
  int? hops;
  int? hopBudget;
  double? timeLeft;

  /// No Ato III o orçamento é de custo, não de saltos.
  String counterLabel = 'SALTOS';

  /// Lista de adjacência da ilha do player ("F -> B E G").
  String adjacency = '';

  /// Dica curta abaixo da estrutura.
  String hint = '';

  void clear() {
    kind = null;
    frontier = const [];
    frontierCosts = const [];
    hideNext = false;
    visited = const [];
    adjacency = '';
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
    required super.bossThresholds,
    this.target,
  }) : super(
         bossName: cartographerName,
         palette: grafosHudPalette,
         exposedLabel: 'ENCONTRADO',
         priority: grafosPriorityHud,
       );

  final GrafosHudStrip strip = GrafosHudStrip();

  /// Alvo da perseguição na tela (posição e letra), ou null. Quando ele
  /// está fora da tela, uma seta na borda aponta para ele.
  final (Vector2, String)? Function()? target;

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
    if (hidden()) return;
    _renderStructure(canvas, unit);
    _renderChase(canvas, unit);
    _renderTargetArrow(canvas, unit);
  }

  /// Seta na borda da tela apontando para o alvo fora dela.
  void _renderTargetArrow(Canvas canvas, double unit) {
    final found = target?.call();
    if (found == null) return;
    final (at, label) = found;
    final margin = 46 * unit;
    final inside = at.x >= margin &&
        at.x <= _screen.x - margin &&
        at.y >= margin &&
        at.y <= _screen.y - margin;
    if (inside) return;
    final center = _screen / 2;
    final d = at - center;
    if (d.length2 == 0) return;
    // Onde a reta do centro até o alvo cruza a borda (com margem).
    final sx = (_screen.x / 2 - margin) / d.x.abs().clamp(1e-6, 1e9);
    final sy = (_screen.y / 2 - margin) / d.y.abs().clamp(1e-6, 1e9);
    final edge = center + d * math.min(sx, sy);
    final angle = math.atan2(d.y, d.x);
    final pulse = 1 + 0.15 * math.sin(_clock * 8);
    canvas.save();
    canvas.translate(edge.x, edge.y);
    _paint.color = const Color(0xFF07020D).withValues(alpha: 0.7);
    canvas.drawCircle(Offset.zero, 22 * unit, _paint);
    canvas.rotate(angle);
    final s = 16 * unit * pulse;
    final arrow = Path()
      ..moveTo(s, 0)
      ..lineTo(-s * 0.6, -s * 0.7)
      ..lineTo(-s * 0.3, 0)
      ..lineTo(-s * 0.6, s * 0.7)
      ..close();
    _paint.color = grafosEdgePath;
    canvas.drawPath(arrow, _paint);
    canvas.restore();
    _style(grafosEdgePath, 9 * unit).render(
      canvas,
      label,
      Vector2(edge.x - d.x.sign * 0, edge.y + 32 * unit),
      anchor: Anchor.center,
    );
  }

  double _clock = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  /// "FILA  [B][E][F]" ou "PILHA [B][E][F]<-topo", e a ordem de visita.
  void _renderStructure(Canvas canvas, double unit) {
    final kind = strip.kind;
    if (kind == null) return;
    final color = searchColorOf(kind);
    final costs = strip.frontierCosts;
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
      // Quem sai primeiro: o início da fila, o topo (fim) da pilha, o
      // menor custo do heap. Na antecipação, ele vira "?".
      final next = i == kind.nextIndex(items.length);
      final hidden = next && strip.hideNext;
      final rect = Rect.fromLTWH(x, top, cell, cell);
      _paint.color = (hidden
              ? grafosVertexFrontier
              : next
              ? color
              : grafosHudDim)
          .withValues(alpha: 0.9);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(3 * unit)),
        _paint,
      );
      _style(next ? const Color(0xFF07020D) : grafosHudText, font).render(
        canvas,
        hidden ? '?' : GrafosLayoutConfig.vertexLabel(items[i]),
        Vector2(rect.center.dx + unit, rect.center.dy + unit),
        anchor: Anchor.center,
      );
      if (i < costs.length && !hidden) {
        _style(color, 6 * unit).render(
          canvas,
          '${costs[i]}',
          Vector2(rect.center.dx, rect.bottom + 7 * unit),
          anchor: Anchor.center,
        );
      }
      x += cell + 4 * unit;
    }

    // O que cada ponta da estrutura faz: a fila sai pelo começo e entra
    // pelo fim; a pilha entra e sai pelo topo; o heap tira o menor.
    if (items.isNotEmpty) {
      final step = cell + 4 * unit;
      final start = x - items.length * step;
      final nextX = start + kind.nextIndex(items.length) * step + cell / 2;
      final small = _style(color, 6 * unit);
      small.render(
        canvas,
        switch (kind) {
          SearchKind.bfs => 'SAI',
          SearchKind.dfs => 'TOPO',
          SearchKind.dijkstra => 'MENOR',
        },
        Vector2(nextX, top - 7 * unit),
        anchor: Anchor.center,
      );
      if (kind != SearchKind.dijkstra) {
        small.render(
          canvas,
          kind == SearchKind.bfs ? '<ENTRA' : '<ENTRA/SAI',
          Vector2(x + 2 * unit, top + cell / 2),
          anchor: Anchor.centerLeft,
        );
      }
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
    final adjacency = strip.adjacency;
    if (strip.hint.isEmpty && !hasCounter && adjacency.isEmpty) return;
    final adjacencyStyle = _style(grafosEdgeBfs, 8 * unit);

    final hintStyle = _style(grafosHudText, 9 * unit);
    final counter = !hasCounter
        ? ''
        : time == null
        ? '${strip.counterLabel} $hops / $budget'
        : '${strip.counterLabel} $hops / $budget   ${time.ceil()}s';
    final danger = hasCounter && (hops >= budget || (time ?? 99) < 3);
    final counterStyle = _style(
      danger ? grafosHudDanger : grafosEdgePath,
      13 * unit,
    );
    final width = [
      hintStyle.getLineMetrics(strip.hint).width,
      hasCounter ? counterStyle.getLineMetrics(counter).width : 0.0,
      adjacency.isEmpty ? 0.0 : adjacencyStyle.getLineMetrics(adjacency).width,
    ].reduce(math.max);
    final height =
        (adjacency.isEmpty ? 0 : 18 * unit) +
        (strip.hint.isEmpty ? 0 : 20 * unit) +
        (hasCounter ? 26 * unit : 0);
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
    if (adjacency.isNotEmpty) {
      adjacencyStyle.render(
        canvas,
        adjacency,
        Vector2(_screen.x / 2, y + 7 * unit),
        anchor: Anchor.center,
      );
      y += 18 * unit;
    }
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
