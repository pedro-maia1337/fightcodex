// A onda de choque do soco no chão.

import 'dart:ui';

import 'package:flame/components.dart';

import 'root_strike_config.dart';
import 'strike_priorities.dart';

class SlamZone extends PositionComponent {
  SlamZone({required Vector2 at})
    : super(position: at, priority: rootStrikePrioritySlam);

  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;

  bool _waving = false;
  double _t = 0;

  static bool reaches(Vector2 slam, Vector2 foot) =>
      (foot.x - slam.x).abs() <= rootSlamRadiusX &&
      foot.y >= slam.y - rootSlamReachUp &&
      foot.y <= slam.y + rootSlamReachDown;

  void burst() {
    _waving = true;
    _t = 0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (_waving && _t >= rootSlamWaveDuration) {
      _waving = false;
    }
  }

  @override
  void render(Canvas canvas) {
    if (!_waving) {
      return;
    }
    final k = (_t / rootSlamWaveDuration).clamp(0.0, 1.0);
    final ease = 1 - (1 - k) * (1 - k);
    final width = rootSlamRadiusX * 2 * (0.3 + 1.0 * ease);
    final height = 34 * (0.4 + 0.8 * ease);

    _fill.color = rootStrikeVioletHot.withValues(alpha: 0.5 * (1 - k) * (1 - k));
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: width * 0.8, height: height),
      _fill,
    );
    for (final (scale, alpha) in [(1.0, 0.95), (0.7, 0.55)]) {
      _stroke
        ..strokeWidth = 4 * (1 - k) + 1
        ..color = rootStrikeVioletHot.withValues(alpha: alpha * (1 - k));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: width * scale,
          height: height * scale,
        ),
        _stroke,
      );
    }
  }
}
