// Escurece a arena durante o golpe.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../boss/root_strike_config.dart';

class ArenaDim extends Component {
  ArenaDim({required this.bounds, super.priority});

  final Rect bounds;

  double _amount = 0;
  double _target = 0;

  final Paint _paint = Paint();

  set target(double value) => _target = value.clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    final t = 1 - math.exp(-rootStrikeDimStiffness * dt);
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
    _paint.color = Color.fromRGBO(4, 0, 12, rootStrikeDimAmount * _amount);
    canvas.drawRect(bounds, _paint);
  }
}
