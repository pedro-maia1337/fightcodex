import 'dart:ui';

import '../../../shared/fx/scene_parallax_layer.dart';
import '../logica_fx_config.dart';

/// Prolonga o fuste antes da base; os pilares não terminam nos vãos das pontes.
class TempleArchesLayer extends SceneParallaxLayer {
  TempleArchesLayer({
    required super.camera,
    required super.sprite,
    required super.parallaxFactor,
    required super.verticalParallaxFactor,
    required super.size,
    required super.position,
    required super.referencePosition,
    required super.priority,
  });

  final Paint _stonePaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  @override
  void render(Canvas canvas) {
    final at = renderPosition;
    final scale = size.x / sprite.image.width;
    void slice(double sourceY, double sourceHeight, double y, double height) {
      canvas.drawImageRect(
        sprite.image,
        Rect.fromLTWH(0, sourceY, sprite.image.width.toDouble(), sourceHeight),
        Rect.fromLTWH(at.x, y, size.x, height),
        _stonePaint,
      );
    }

    slice(0, 570, at.y, 570 * scale);
    // A faixa reta mantém a escala da pedra. A base aparece só no pé do pilar.
    final baseY = logicArenaHeight * 3 - 125 * scale;
    final step = 40 * scale;
    for (var y = at.y + 570 * scale; y < baseY; y += step) {
      final height = (baseY - y).clamp(0.0, step);
      slice(520, height / scale, y, height + 0.5);
    }
    slice(590, 125, baseY, 125 * scale);
  }
}
