import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../menu/menu_layout.dart';
import 'sobre_assets.dart';

/// Layers 1-3 of the "Sobre" screen, laid out like the menu: the native
/// 1672 x 941 artwork scaled with [BoxFit.cover].
class SobreBackground extends StatefulWidget {
  const SobreBackground({super.key, required this.assets});

  final SobreAssetSet assets;

  @override
  State<SobreBackground> createState() => _SobreBackgroundState();
}

class _SobreBackgroundState extends State<SobreBackground>
    with SingleTickerProviderStateMixin {
  /// ~40% of the night navy, used to darken the menu layers.
  static const _nightTint = Color(0x660E1A33);

  final _elapsed = ValueNotifier<double>(0);
  late final Ticker _ticker;
  final _glyphs = _GlyphPool();
  ui.Image? _starImage;
  ui.Image? _glyphImage;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final seconds = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      _glyphs.update(seconds);
      _elapsed.value = seconds;
    })..start();
    _loadOptionalImages();
  }

  Future<void> _loadOptionalImages() async {
    final star = await _decode(widget.assets.star);
    final glyphs = await _decode(widget.assets.glyphs);
    if (!mounted) {
      star?.dispose();
      glyphs?.dispose();
      return;
    }
    setState(() {
      _starImage = star;
      _glyphImage = glyphs;
    });
  }

  static Future<ui.Image?> _decode(String? path) async {
    if (path == null) return null;
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      return (await codec.getNextFrame()).image;
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _elapsed.dispose();
    _starImage?.dispose();
    _glyphImage?.dispose();
    super.dispose();
  }

  Widget _layer(String path, {bool darken = false}) {
    return Positioned.fill(
      child: Image.asset(
        path,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.none,
        color: darken ? _nightTint : null,
        colorBlendMode: darken ? BlendMode.srcATop : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final background = widget.assets.background();
    final campus = widget.assets.campus();
    final glyphImage = _glyphImage;
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: MenuLayout.canvasSize.width,
          height: MenuLayout.canvasSize.height,
          child: Stack(
            children: [
              _layer(background.path, darken: background.darken),
              Positioned.fill(
                child: CustomPaint(
                  painter: _StarsPainter(_elapsed, _starImage),
                ),
              ),
              _layer(campus.path, darken: campus.darken),
              _layer(widget.assets.foreground()),
              if (glyphImage != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _GlyphsPainter(_elapsed, _glyphs, glyphImage),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Star {
  const _Star(this.position, this.phase, this.speed);
  final Offset position;
  final double phase;
  final double speed;
}

/// Twinkling stars at fixed pseudo-random spots in the upper half of the sky.
/// Uses `fx-estrela.png` when bundled, otherwise 2x2 px procedural pixels.
class _StarsPainter extends CustomPainter {
  _StarsPainter(this.elapsed, this.image) : super(repaint: elapsed);

  static const _count = 26;
  static const _color = Color(0xFFDDEBFF);
  static final List<_Star> _stars = () {
    final random = math.Random(1672);
    final canvas = MenuLayout.canvasSize;
    return List.generate(
      _count,
      (_) => _Star(
        Offset(
          random.nextDouble() * canvas.width,
          random.nextDouble() * canvas.height / 2,
        ),
        random.nextDouble() * math.pi * 2,
        0.6 + random.nextDouble() * 1.2,
      ),
    );
  }();

  final ValueListenable<double> elapsed;
  final ui.Image? image;
  final _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  void paint(Canvas canvas, Size size) {
    final t = elapsed.value;
    final image = this.image;
    for (final star in _stars) {
      final twinkle = 0.5 + 0.5 * math.sin(t * star.speed * 2 + star.phase);
      final alpha = 0.15 + 0.85 * twinkle;
      if (image == null) {
        _paint.color = _color.withValues(alpha: alpha);
        canvas.drawRect(star.position & const Size(2, 2), _paint);
      } else {
        _paint.color = Color.fromRGBO(255, 255, 255, alpha);
        canvas.drawImage(
          image,
          star.position - Offset(image.width / 2, image.height / 2),
          _paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_StarsPainter oldDelegate) => oldDelegate.image != image;
}

class _Glyph {
  bool alive = false;
  double born = 0;
  double drift = 0;
  double swayPhase = 0;
}

/// Fixed pool of glyphs rising from the book; slots are recycled, so the
/// effect never allocates after start-up.
class _GlyphPool {
  static const maxAlive = 6;
  static const spawnInterval = 1.2;
  static const lifetime = 4.0;

  /// Book position in the 1672 x 941 artwork.
  static const origin = Offset(540, 430);
  static const rise = 150.0;

  final slots = List.generate(maxAlive, (_) => _Glyph());
  final _random = math.Random(430);
  double _nextSpawn = 0;

  void update(double t) {
    for (final glyph in slots) {
      if (glyph.alive && t - glyph.born > lifetime) glyph.alive = false;
    }
    if (t < _nextSpawn) return;
    _nextSpawn = t + spawnInterval;
    for (final glyph in slots) {
      if (glyph.alive) continue;
      glyph
        ..alive = true
        ..born = t
        ..drift = (_random.nextDouble() - 0.5) * 80
        ..swayPhase = _random.nextDouble() * math.pi * 2;
      return;
    }
  }
}

/// Draws `fx-glifos-estruturas.png` as a horizontal 4-frame strip.
class _GlyphsPainter extends CustomPainter {
  _GlyphsPainter(this.elapsed, this.pool, this.image) : super(repaint: elapsed);

  static const _frames = 4;
  static const _frameDuration = 0.15;

  final ValueListenable<double> elapsed;
  final _GlyphPool pool;
  final ui.Image image;
  final _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  void paint(Canvas canvas, Size size) {
    final t = elapsed.value;
    final frameWidth = image.width / _frames;
    final frameHeight = image.height.toDouble();
    for (final glyph in pool.slots) {
      if (!glyph.alive) continue;
      final age = t - glyph.born;
      final progress = (age / _GlyphPool.lifetime).clamp(0.0, 1.0);
      final fadeIn = (age / 0.3).clamp(0.0, 1.0);
      final fadeOut = ((1 - progress) / 0.3).clamp(0.0, 1.0);
      final frame = (age / _frameDuration).floor() % _frames;
      final center =
          _GlyphPool.origin +
          Offset(
            glyph.drift * progress + math.sin(age * 2 + glyph.swayPhase) * 10,
            -_GlyphPool.rise * progress,
          );
      _paint.color = Color.fromRGBO(255, 255, 255, math.min(fadeIn, fadeOut));
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(frame * frameWidth, 0, frameWidth, frameHeight),
        Rect.fromCenter(center: center, width: frameWidth, height: frameHeight),
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(_GlyphsPainter oldDelegate) => oldDelegate.image != image;
}
