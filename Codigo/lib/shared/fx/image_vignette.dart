import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

class ImageVignette extends Component {
  final CameraComponent camera;
  final Sprite sprite;

  final double baseDarken;

  final Paint _spritePaint;

  ImageVignette({
    required this.camera,
    required this.sprite,
    this.baseDarken = 0,
    double opacity = 1,
    super.priority,
  }) : _spritePaint = Paint()..color = Color.fromRGBO(255, 255, 255, opacity);

  static Future<ImageVignette> load({
    required CameraComponent camera,
    required String assetPath,
    double baseDarken = 0,
    double opacity = 1,
    int priority = 0,
  }) async {
    final image = await Flame.images.load(assetPath);
    return ImageVignette(
      camera: camera,
      sprite: Sprite(image),
      baseDarken: baseDarken,
      opacity: opacity,
      priority: priority,
    );
  }

  @override
  void render(Canvas canvas) {
    final size = camera.viewport.size;
    if (size.x <= 0 || size.y <= 0) {
      return;
    }

    if (baseDarken > 0) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.x, size.y),
        Paint()..color = Color.fromRGBO(0, 0, 0, baseDarken),
      );
    }

    sprite.render(
      canvas,
      position: Vector2.zero(),
      size: size,
      overridePaint: _spritePaint,
    );
  }
}
