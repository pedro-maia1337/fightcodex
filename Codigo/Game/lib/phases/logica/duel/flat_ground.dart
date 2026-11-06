import 'dart:ui';
import 'dart:math' as math;
import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import '../../../shared/physics/player_platform.dart';
import '../logica_fx_config.dart';

/// One permanent floor across the entire arena, without gaps or removal states.
class FlatGround extends PositionComponent implements PlayerPlatform {
  FlatGround({required this.groundWidth, required double top, this.texture, this.textureTileWidth})
    : super(position: Vector2(groundWidth / 2, top), priority: logicPriorityGround);
  final double groundWidth;
  final String? texture;
  final double? textureTileWidth;
  bool combatWarning = false;
  double _warningClock = 0;
  Sprite? _textureSprite;
  late final RectangleHitbox platformHitbox;
  Path? _bridgeMask;
  Path? _archEdges;
  final Paint _texturePaint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  @override
  bool get isSolid => true;
  @override
  double get platformTopY => position.y;
  @override
  Future<void> onLoad() async {
    if (texture != null) {
      _textureSprite = Sprite(await Flame.images.load(texture!));
    }
    platformHitbox = RectangleHitbox(
      size: Vector2(groundWidth, 220),
      position: Vector2(-groundWidth / 2, 0),
      // Falling feet may enter the slab completely between frames.
      // Solid hitboxes also detect containment, keeping landing callbacks alive.
      isSolid: true,
      collisionType: CollisionType.passive,
    );
    await add(platformHitbox);
  }

  Picture? _surface;

  @override
  void update(double dt) {
    super.update(dt);
    _warningClock += dt;
  }

  @override
  void render(Canvas canvas) {
    final sprite = _textureSprite;
    if (sprite != null) {
      _texturePaint.color = Color.fromRGBO(255, 255, 255,
          combatWarning ? 0.65 + 0.35 * math.sin(_warningClock * 16).abs() : 1);
      _bridgeMask ??= _makeBridgeMask();
      canvas.save();
      canvas.clipPath(_bridgeMask!);
      final tileWidth = textureTileWidth ?? groundWidth;
      for (var x = -groundWidth / 2; x < groundWidth / 2; x += tileWidth) {
        sprite.render(
          canvas, position: Vector2(x, 0),
          size: Vector2(tileWidth, tileWidth * sprite.srcSize.y / sprite.srcSize.x),
          overridePaint: _texturePaint,
        );
      }
      canvas.restore();
      canvas.drawPath(
        _archEdges!,
        Paint()
          ..color = const Color(0xFF1D142A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..isAntiAlias = false,
      );
      canvas.drawPath(
        _archEdges!,
        Paint()
          ..color = const Color(0xFF977354)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..isAntiAlias = false,
      );
      return;
    }
    // Cache the detailed stonework: it is static even while the camera moves.
    _surface ??= _drawSurface();
    canvas.drawPicture(_surface!);
  }

  /// Cuts open arches beneath the walkable deck so the temple remains visible
  /// through the bridge. The collider still covers the whole top surface.
  Path _makeBridgeMask() {
    const span = 440.0;
    const openingInset = 70.0;
    const archShoulder = 220.0;
    const archCrown = 95.0;
    const bottom = 900.0;
    final left = -groundWidth / 2;
    var bridge = Path()..addRect(Rect.fromLTWH(left, 0, groundWidth, bottom));
    final outlines = Path();
    for (var x = left; x < left + groundWidth; x += span) {
      final openingLeft = x + openingInset;
      final openingRight = math.min(x + span - openingInset, left + groundWidth);
      if (openingRight <= openingLeft) continue;
      final center = (openingLeft + openingRight) / 2;
      final arch = Path()
        ..moveTo(openingLeft, bottom)
        ..lineTo(openingLeft, archShoulder)
        ..cubicTo(openingLeft, 155, center - 90, archCrown, center, archCrown)
        ..cubicTo(center + 90, archCrown, openingRight, 155,
            openingRight, archShoulder)
        ..lineTo(openingRight, bottom)
        ..close();
      bridge = Path.combine(PathOperation.difference, bridge, arch);
      outlines
        ..moveTo(openingLeft, bottom)
        ..lineTo(openingLeft, archShoulder)
        ..cubicTo(openingLeft, 155, center - 90, archCrown, center, archCrown)
        ..cubicTo(center + 90, archCrown, openingRight, 155,
            openingRight, archShoulder)
        ..lineTo(openingRight, bottom);
    }
    _archEdges = outlines;
    return bridge;
  }

  Picture _drawSurface() {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final left = -groundWidth / 2;
    final right = groundWidth / 2;
    canvas.clipRect(Rect.fromLTWH(left, 0, groundWidth, 220));
    canvas.drawRect(
      Rect.fromLTWH(left, 0, groundWidth, 220),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 0),
          const Offset(0, 220),
          const [Color(0xFF533162), Color(0xFF291832), Color(0xFF100B1B)],
          const [0, 0.45, 1],
        ),
    );

    // Recessed honeycomb stone cells, with a lit bevel and dark bottom edge.
    const radius = 27.0;
    final stepY = math.sqrt(3) * radius;
    for (var column = 0; column * radius * 1.5 < groundWidth + 80; column++) {
      for (var row = 0; row < 5; row++) {
        final x = left - 20 + column * radius * 1.5;
        final y = 53 + row * stepY + (column.isOdd ? stepY / 2 : 0);
        final corners = List.generate(
          6,
          (i) => Offset(
            x + math.cos(i * math.pi / 3) * (radius - 2),
            y + math.sin(i * math.pi / 3) * (radius - 2),
          ),
        );
        final hex = Path()..addPolygon(corners, true);
        final shade = (column * 7 + row * 13) % 5;
        canvas.drawPath(
          hex,
          Paint()
            ..color = Color.fromARGB(
              255,
              43 + shade * 3,
              26 + shade * 2,
              58 + shade * 4,
            ),
        );
        canvas.drawPath(
          hex,
          Paint()
            ..color = const Color(0xFF1C1029)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
        canvas.drawLine(
          corners[3],
          corners[4],
          Paint()
            ..color = const Color(0xFF704784)
            ..strokeWidth = 1,
        );
        canvas.drawLine(
          corners[4],
          corners[5],
          Paint()
            ..color = const Color(0xFF704784)
            ..strokeWidth = 1,
        );
        // Small amethyst inset, occasional cyan resin in the grooves.
        if ((column + row * 3) % 9 == 0) {
          final gem = Path()
            ..addPolygon([
              Offset(x, y - 7),
              Offset(x + 5, y),
              Offset(x, y + 7),
              Offset(x - 5, y),
            ], true);
          canvas.drawPath(gem, Paint()..color = const Color(0xFF8155A3));
          canvas.drawLine(
            Offset(x, y - 5),
            Offset(x - 3, y),
            Paint()
              ..color = const Color(0xFFC39BE7)
              ..strokeWidth = 1.5,
          );
        }
        if ((column * 11 + row * 7) % 17 == 0 && row < 2) {
          final vein = Path()
            ..moveTo(x - 13, y - 8)
            ..lineTo(x - 4, y - 8)
            ..lineTo(x + 2, y + 2)
            ..lineTo(x + 12, y + 2);
          canvas.drawPath(
            vein,
            Paint()
              ..color = const Color(0x3361DAD9)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 6,
          );
          canvas.drawPath(
            vein,
            Paint()
              ..color = const Color(0xFF60AEBB)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      }
    }

    // Broad, flat capstones. The contact edge stays at local y = 0.
    canvas.drawRect(
      Rect.fromLTWH(left, 0, groundWidth, 25),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 0),
          const Offset(0, 25),
          const [Color(0xFFBA91D5), Color(0xFF76528F), Color(0xFF3C254B)],
          const [0, 0.3, 1],
        ),
    );
    for (var i = 0; left + i * 96 < right; i++) {
      final x = left + i * 96;
      final facet = Path()
        ..moveTo(x + 3, 5)
        ..lineTo(x + 91, 5)
        ..lineTo(x + 82, 13)
        ..lineTo(x + 11, 13)
        ..close();
      canvas.drawPath(facet, Paint()..color = const Color(0x447E5E9B));
      final seam = Path()
        ..moveTo(x, 1)
        ..lineTo(x + 5, 10)
        ..lineTo(x + 5, 24);
      canvas.drawPath(
        seam,
        Paint()
          ..color = const Color(0xFF34213F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.drawLine(
        Offset(x + 8, 2),
        Offset(x + 87, 2),
        Paint()
          ..color = const Color(0xFFD4B4E9)
          ..strokeWidth = 2,
      );
      // Fine chipped stone texture; fixed positions avoid flickering.
      for (var chip = 0; chip < 5; chip++) {
        final cx = x + 16 + ((i * 19 + chip * 17) % 67);
        final cy = 6.0 + ((i + chip * 3) % 10);
        canvas.drawRect(
          Rect.fromLTWH(cx, cy, 3, 1),
          Paint()..color = const Color(0xFF573767),
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(left, 24, groundWidth, 5),
      Paint()..color = const Color(0xAA180E23),
    );
    // Fade the foundation into the cavern rather than a hard bottom border.
    canvas.drawRect(
      Rect.fromLTWH(left, 95, groundWidth, 125),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 95),
          const Offset(0, 220),
          const [Color(0x00100B1B), Color(0xF0100B1B)],
        ),
    );
    return recorder.endRecording();
  }

  @override
  void onRemove() {
    _surface?.dispose();
    _surface = null;
    super.onRemove();
  }
}
