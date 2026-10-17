// Escurece a arena durante o golpe.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';


class ArenaDim extends Component {
  ArenaDim({
    required this.bounds,
    super.priority,
    this.maxAmount = 0.42,
    this.stiffness = 4,
  });

  /// Peak darkness and easing speed; defaults are the binary_tree values.
  final double maxAmount;
  final double stiffness;

  final Rect bounds;

  double _amount = 0;
  double _target = 0;

  final Paint _paint = Paint();

  set target(double value) => _target = value.clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    final t = 1 - math.exp(-stiffness * dt);
    _amount += (_target - _amount) * t;
    if ((_amount - _target).abs() < 0.002) {
      _amount = _target;
    }
  }

  @override
  void render(Canvas canvas) {
    if (_amount <= 0) {
      return;
    }
    _paint.color = Color.fromRGBO(4, 0, 12, maxAmount * _amount);
    canvas.drawRect(bounds, _paint);
  }
}
