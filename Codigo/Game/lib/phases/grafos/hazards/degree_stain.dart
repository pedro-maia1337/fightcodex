// Mancha de Grau: o Cartógrafo marca a ilha com mais arestas e, depois do
// aviso, despeja uma chuva de tinta nela. Quando a chuva cai, o diretor
// manda uma onda de tinta por cada aresta da ilha (`GroundWave`).

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../boss/cartographer_acts.dart';
import '../grafos_fx_config.dart';
import '../world/graph_island.dart';

enum StainPhase { warning, raining, done }

/// Segue a ilha (ela pode estar orbitando). Durante [StainPhase.raining]
/// quem estiver em cima dela leva dano (o diretor checa com [covers]).
class DegreeStain extends PositionComponent {
  DegreeStain({required this.island, required this.degree})
    : super(priority: grafosPriorityHazards, anchor: Anchor.center);

  final GraphIsland island;
  final int degree;

  StainPhase _phase = StainPhase.warning;
  StainPhase get phase => _phase;
  double _timer = degreeStainWarning;
  double _clock = 0;

  /// Chamado quando a chuva começa (som, tremor).
  void Function()? onRain;

  bool get isRaining => _phase == StainPhase.raining;

  final math.Random _random = math.Random(7);
  final List<_Drop> _drops = [];
  final Paint _paint = Paint();

  double get _halfWidth => island.size.x / 2;

  /// O ponto [at] (corpo do player) está sobre a ilha marcada.
  bool covers(Vector2 at) {
    final ground = island.position;
    return (at.x - ground.x).abs() <= _halfWidth + 6 &&
        at.y <= ground.y + 4 &&
        at.y >= ground.y - 150;
  }

  /// Termina na hora (fim de rodada, derrota).
  void dismiss() {
    _phase = StainPhase.done;
    removeFromParent();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    position.setFrom(island.position);
    _timer -= dt;
    switch (_phase) {
      case StainPhase.warning:
        if (_timer <= 0) {
          _phase = StainPhase.raining;
          _timer = degreeStainRain;
          onRain?.call();
        }
      case StainPhase.raining:
        for (var i = 0; i < 3; i++) {
          _drops.add(
            _Drop(
              x: (_random.nextDouble() * 2 - 1) * _halfWidth,
              y: -150 - _random.nextDouble() * 20,
              speed: 520 + _random.nextDouble() * 200,
            ),
          );
        }
        if (_timer <= 0) {
          _phase = StainPhase.done;
          removeFromParent();
        }
      case StainPhase.done:
        break;
    }
    for (final d in _drops) {
      d.y += d.speed * dt;
    }
    _drops.removeWhere((d) => d.y > 0);
  }

  @override
  void render(Canvas canvas) {
    final w = _halfWidth;
    final warning = _phase == StainPhase.warning;
    final progress = warning
        ? 1 - (_timer / degreeStainWarning).clamp(0.0, 1.0)
        : 1.0;

    // A nuvem de tinta se forma acima da ilha.
    final cloudAlpha = 0.25 + 0.6 * progress;
    _paint.color = grafosInk.withValues(alpha: cloudAlpha);
    for (var i = -2; i <= 2; i++) {
      final bob = math.sin(_clock * 3 + i) * 3;
      canvas.drawCircle(
        Offset(i * w * 0.35, -160 + bob),
        18 + 8 * progress - i.abs() * 3,
        _paint,
      );
    }
    _paint.color = grafosInkGlow.withValues(alpha: 0.25 * progress);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, -160), width: w * 2, height: 34),
      _paint,
    );

    // Poça crescendo no chão e o aviso piscando.
    final blink = warning ? 0.5 + 0.5 * math.sin(_clock * 14) : 1.0;
    _paint.color = grafosVertexTarget.withValues(alpha: 0.35 * blink);
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 2),
        width: w * 2 * (0.4 + 0.6 * progress),
        height: 12,
      ),
      _paint,
    );

    _paint.color = grafosInk.withValues(alpha: 0.9);
    for (final d in _drops) {
      canvas.drawRect(Rect.fromLTWH(d.x - 2, d.y, 4, 12), _paint);
    }
  }
}

class _Drop {
  _Drop({required this.x, required this.y, required this.speed});

  final double x;
  double y;
  final double speed;
}
