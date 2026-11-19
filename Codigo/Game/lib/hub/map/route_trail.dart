// Rota desenhada no chão do hub: pontinhos que correm rumo ao destino, e um
// anel pulsando onde ele fica.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../hub_game.dart';
import 'hub_navigator.dart';
import 'map_painter.dart' show kGoalColor, kRouteColor, kRouteOutline;

const double kTrailSpacing = 9;
const double kTrailSpeed = 14;

const double kTrailFadeIn = 14;

class RouteTrailComponent extends Component with HasGameReference<HubGame> {
  double _time = 0;

  final Paint _outline = Paint()..color = kRouteOutline;
  final Paint _dot = Paint()..color = kRouteColor;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;

  @override
  void update(double dt) => _time += dt;

  @override
  void render(Canvas canvas) {
    final navigator = game.hubMap.value?.navigator;
    if (navigator == null) return;
    final route = navigator.route;
    if (route.length < 2) return;
    final view = game.camera.visibleWorldRect.inflate(8);

    var s = (_time * kTrailSpeed) % kTrailSpacing;
    var walked = 0.0;
    for (var i = 1; i < route.length; i++) {
      final a = route[i - 1];
      final b = route[i];
      final length = (b - a).distance;
      while (s <= walked + length) {
        final p = Offset.lerp(a, b, length == 0 ? 0 : (s - walked) / length)!;
        if (view.contains(p)) {
          final fade = math.min(1.0, s / kTrailFadeIn);
          _outline.color = kRouteOutline.withValues(alpha: 0.55 * fade);
          _dot.color = kRouteColor.withValues(alpha: fade);
          canvas.drawCircle(p, 1.9, _outline);
          canvas.drawCircle(p, 1.2, _dot);
        }
        s += kTrailSpacing;
      }
      walked += length;
    }

    final goal = navigator.goal;
    if (goal == null || navigator.destination?.kind == DestinationKind.professor) return;
    final pulse = (_time * 1.1) % 1;
    _ring.color = kGoalColor.withValues(alpha: 1 - pulse);
    canvas.drawCircle(goal, 3 + 7 * pulse, _ring);
    canvas.drawCircle(goal, 2.4, _outline..color = kRouteOutline);
    canvas.drawCircle(goal, 1.6, _dot..color = kGoalColor);
  }
}
