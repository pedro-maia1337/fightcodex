import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

class SceneParallaxLayer extends Component {
  final CameraComponent camera;
  final Sprite sprite;
  final double parallaxFactor;
  final double verticalParallaxFactor;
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
    double? verticalParallaxFactor,
    required this.size,
    required this.position,
    required this.referencePosition,
    required int priority,
    this.opacity = 1,
  }) : verticalParallaxFactor = verticalParallaxFactor ?? parallaxFactor,
       super(priority: priority);

  Vector2 get renderPosition {
    final delta = camera.viewfinder.position - referencePosition;
    return position + Vector2(
      delta.x * (1 - parallaxFactor),
      delta.y * (1 - verticalParallaxFactor),
    );
  }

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
    sprite.render(
      canvas,
      position: renderPosition,
      size: size,
      overridePaint: _paint,
    );
  }
}
