import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

class SceneParallaxLayer extends Component {
  final CameraComponent camera;
  final Sprite sprite;
  final double parallaxFactor;
  final Vector2 size;
  final Vector2 position;

  final Vector2 referencePosition;

  /// Opacidade da camada (1 = opaca); o valor vem da fase.
  final double opacity;

  late final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false
    ..color = Color.fromRGBO(255, 255, 255, opacity);

  SceneParallaxLayer({
    required this.camera,
    required this.sprite,
    required this.parallaxFactor,
    required this.size,
    required this.position,
    required this.referencePosition,
    required int priority,
    this.opacity = 1,
  }) : super(priority: priority);

  static Future<SceneParallaxLayer> load({
    required CameraComponent camera,
    required String assetPath,
    required double parallaxFactor,
    required Vector2 size,
    required Vector2 position,
    required Vector2 referencePosition,
    required int priority,
  }) async {
    final image = await Flame.images.load(assetPath);
    return SceneParallaxLayer(
      camera: camera,
      sprite: Sprite(image),
      parallaxFactor: parallaxFactor,
      size: size,
      position: position,
      referencePosition: referencePosition,
      priority: priority,
    );
  }

  @override
  void render(Canvas canvas) {
    final delta = camera.viewfinder.position - referencePosition;
    final shift = delta * (1 - parallaxFactor);
    sprite.render(
      canvas,
      position: position + shift,
      size: size,
      overridePaint: _paint,
    );
  }
}
