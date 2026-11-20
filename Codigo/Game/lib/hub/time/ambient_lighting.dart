// Filtro de cor sobre o mapa que acompanha o horário do campus.

import 'dart:ui';

import 'package:flame/components.dart';

import '../hub_game.dart';

class AmbientLightingComponent extends Component with HasGameReference<HubGame> {
  AmbientLightingComponent() : super(priority: 999);

  final Paint _paint = Paint();

  @override
  void render(Canvas canvas) {
    final color = game.time.ambient;
    if (color.a <= 0.005) return;
    _paint.color = color;
    canvas.drawRect(game.camera.visibleWorldRect.inflate(64), _paint);
  }
}
