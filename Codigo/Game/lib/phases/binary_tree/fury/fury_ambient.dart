// Brasas no ar e luz pulsante atrás da árvore que crescem a cada ato.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import 'fury_config.dart';
import 'fury_fx.dart';

class FuryAmbient extends Component {
  FuryAmbient({
    required this.arenaWidth,
    required this.floorY,
    required this.heart,
  }) : super(priority: furyPriorityAmbient);

  final double arenaWidth;
  final double floorY;
  final Offset heart;

  final math.Random _random = math.Random();
  final EmberField _embers = EmberField();

  double intensity = 0;
  double _shown = 0;
  double _t = 0;
  double _clock = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    _shown += (intensity - _shown) * (1 - math.exp(-1.5 * dt));
    _embers.update(dt);
    _clock += dt;
    final every = 0.12 / (0.3 + _shown * 2);
    while (_clock > every) {
      _clock -= every;
      _embers.emit(
        x: _random.nextDouble() * arenaWidth,
        y: floorY + 20 - _random.nextDouble() * 500,
        speed: 25 + 30 * _shown,
        life: 3.5,
      );
    }
  }

  @override
  void render(Canvas canvas) {
    final pulse = 0.85 + 0.15 * math.sin(_t * 1.7);
    drawFuryGlow(
      canvas,
      heart,
      620,
      furyFireLight,
      (0.06 + 0.2 * _shown) * pulse,
      squash: 0.85,
    );
    _embers.render(canvas);
  }
}
