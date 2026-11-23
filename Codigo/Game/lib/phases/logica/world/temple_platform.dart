import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import '../../../shared/physics/player_platform.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';

enum TempleRoute { permanent, upper, lower }

/// Escala da arte das pontes no mundo (1 px da folha = 1 px do mundo).
const double bridgeArtScale = 1.0;

/// Largura das pontas da ponte (px da folha): elas ficam inteiras e o meio
/// é recortado do centro da arte, do tamanho que a plataforma pedir.
const double bridgeCapWidth = 40;

/// Um patamar do templo. Os refúgios (rota permanente) usam a pedra do
/// chão; as pontes usam a arte `platforms/bridge_upper.png` (rota alta,
/// runas ciano) e `bridge_lower.png` (rota baixa, runas âmbar).
class TemplePlatform extends PositionComponent implements PlayerPlatform {
  TemplePlatform({
    required double x,
    required double top,
    required double width,
    this.route = TempleRoute.permanent,
    this.suspended = false,
  }) : super(
         position: Vector2(x, top),
         size: Vector2(width, 60),
         priority: logicPriorityGround,
       );

  final TempleRoute route;
  final bool suspended;
  bool enabled = true;

  /// Um golpe vai cair aqui: pisca em vermelho.
  bool combatWarning = false;
  double _clock = 0;
  Sprite? _deck;
  Sprite? _support;
  Image? _bridge;
  final Paint _paint = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  BridgeArt get _art =>
      route == TempleRoute.lower ? bridgeLowerArt : bridgeUpperArt;

  @override
  bool get isSolid => enabled;

  @override
  double get platformTopY => position.y;

  double get centerX => position.x + size.x / 2;

  @override
  Future<void> onLoad() async {
    if (route == TempleRoute.permanent) {
      final image = await Flame.images.load(logicaGroundAssetPath);
      _deck = Sprite(image, srcSize: Vector2(image.width.toDouble(), 120));
      _support = Sprite(
        image,
        srcPosition: Vector2(480, 395),
        srcSize: Vector2(72, 92),
      );
    } else {
      _bridge = await Flame.images.load(_art.path);
    }
    await add(
      RectangleHitbox(
        size: Vector2(size.x, 28),
        isSolid: true,
        collisionType: CollisionType.passive,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  double get _alpha {
    final blink = 0.65 + 0.35 * math.sin(_clock * 16).abs();
    if (!enabled) return combatWarning ? 0.18 + 0.35 * blink : 0.18;
    return combatWarning ? blink : 1.0;
  }

  @override
  void render(Canvas canvas) {
    final alpha = _alpha;
    _paint
      ..color = Color.fromRGBO(255, 255, 255, alpha)
      ..colorFilter = combatWarning && enabled
          ? ColorFilter.mode(
              logicDanger.withValues(
                alpha: 0.25 + 0.25 * math.sin(_clock * 16).abs(),
              ),
              BlendMode.srcATop,
            )
          : null;
    if (_bridge != null) {
      _renderBridge(canvas, alpha);
    } else {
      _renderStone(canvas, alpha);
    }
  }

  void _renderBridge(Canvas canvas, double alpha) {
    final image = _bridge!;
    final art = _art;
    const s = bridgeArtScale;
    final deckRows = art.deckBottom + 2;
    final top = -art.deckTop * s;
    if (suspended && enabled) {
      final chain = Paint()
        ..color = const Color(0xFF665044).withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (final x in [18.0, size.x - 18]) {
        for (var y = -position.y - 40; y < 0; y += 9) {
          canvas.drawOval(Rect.fromLTWH(x, y, 3, 7), chain);
        }
      }
    }
    if (!suspended && enabled) {
      // Um apoio pendurado no meio (a arte tem dois; nas pontes curtas só
      // um cabe).
      final (a, b) = art.supports.first;
      final w = (b - a) * s;
      canvas.drawImageRect(
        image,
        Rect.fromLTRB(a, art.deckBottom - 2, b, art.height),
        Rect.fromLTWH(
          size.x / 2 - w / 2,
          top + (art.deckBottom - 2) * s,
          w,
          (art.height - art.deckBottom + 2) * s,
        ),
        _paint,
      );
    }
    final cap = math.min(bridgeCapWidth, size.x / 2 / s);
    final middle = math.max(0.0, size.x / s - cap * 2);
    final mid = art.width / 2;
    canvas
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, cap, deckRows),
        Rect.fromLTWH(0, top, cap * s, deckRows * s),
        _paint,
      )
      ..drawImageRect(
        image,
        Rect.fromLTWH(mid - middle / 2, 0, middle, deckRows),
        Rect.fromLTWH(cap * s, top, middle * s, deckRows * s),
        _paint,
      )
      ..drawImageRect(
        image,
        Rect.fromLTWH(art.width - cap, 0, cap, deckRows),
        Rect.fromLTWH(size.x - cap * s, top, cap * s, deckRows * s),
        _paint,
      );
  }

  void _renderStone(Canvas canvas, double alpha) {
    if (enabled) {
      for (var y = size.y - 4; y < logicArenaHeight * 3 - position.y; y += 46) {
        _support!.render(
          canvas,
          position: Vector2(size.x / 2 - 18, y),
          size: Vector2(36, 46),
          overridePaint: _paint,
        );
      }
    }
    canvas.save();
    final slab = Path()
      ..moveTo(0, 0)
      ..lineTo(size.x, 0)
      ..lineTo(size.x, size.y - 10)
      ..lineTo(size.x - 12, size.y)
      ..lineTo(12, size.y)
      ..lineTo(0, size.y - 10)
      ..close();
    canvas.clipPath(slab);
    final deck = _deck!;
    final tileWidth = deck.srcSize.x / 2;
    for (var x = 0.0; x < size.x; x += tileWidth) {
      deck.render(
        canvas,
        position: Vector2(x, 0),
        size: Vector2(tileWidth, size.y),
        overridePaint: _paint,
      );
    }
    canvas.restore();
    // Acabamentos laterais fecham o corte, sem esticar os blocos da textura.
    final edge = Paint()
      ..color = const Color(0xFF34283A).withValues(alpha: alpha)
      ..strokeWidth = 3;
    canvas
      ..drawLine(const Offset(1, 14), Offset(1, size.y - 10), edge)
      ..drawLine(Offset(size.x - 1, 14), Offset(size.x - 1, size.y - 10), edge);
    final rim = Paint()
      ..color = logicCyan.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(1, 2), Offset(size.x - 1, 2), rim);
  }
}
