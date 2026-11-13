/// The cave's air: haze between the backdrop planes, the lava's light
/// rising from below, the painted lanterns glowing, and embers and ash
/// drifting at three depths.
///
/// All of it is decoration drawn over or between existing layers. Nothing
/// here has a hitbox, reads input or writes a slot; the only gameplay
/// state it reads is which wagon stands in which slot.
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import '../../../shared/fx/fx_config.dart';
import '../../../shared/fx/parallax_backdrop.dart';
import '../track/linear_track.dart';
import '../wagon/vagao.dart';
import 'linked_list_fx_config.dart';
import 'texture_smoothing.dart';

// ---------------------------------------------------------------------------
// Haze between far and mid
// ---------------------------------------------------------------------------

/// A violet haze between `layer-far` and `layer-mid`, densest at the
/// bottom: the far cave is seen *through* air, which is what pushes it
/// back. A few soft wisps drift across it so the band is not a flat
/// gradient.
class DepthHaze extends Component {
  DepthHaze({required this.camera, required this.topY, required this.bottomY})
    : super(priority: fxPriorityDepthHaze);

  final CameraComponent camera;

  /// World y where the haze starts (transparent) and where it is densest.
  final double topY;
  final double bottomY;

  double _time = 0;
  Paint? _bandPaint;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final visible = camera.visibleWorldRect;
    final band = Rect.fromLTRB(
      visible.left - 2,
      topY,
      visible.right + 2,
      math.max(bottomY, visible.bottom + 2),
    );
    // The gradient only depends on y, so the shader survives camera moves.
    _bandPaint ??= Paint()
      ..shader = Gradient.linear(
        Offset(0, topY),
        Offset(0, bottomY),
        [
          depthHazeColor.withValues(alpha: 0),
          depthHazeColor.withValues(alpha: depthHazeOpacity * 0.45),
          depthHazeColor.withValues(alpha: depthHazeOpacity),
        ],
        const [0, 0.55, 1],
      );
    canvas.drawRect(band, _bandPaint!);

    // Wisps: wide soft ellipses scrolling at a depth between the two
    // layers, wrapped across the view.
    final width = visible.width + 2 * depthHazeWispWidth;
    final camX = camera.viewfinder.position.x;
    for (var i = 0; i < depthHazeWispCount; i++) {
      final seed = i * 0.6180339;
      final baseX =
          (seed % 1) * width + _time * depthHazeWispSpeed * (0.6 + seed % 0.4);
      final x =
          visible.left -
          depthHazeWispWidth +
          _wrap(baseX - depthHazeParallax * camX, width);
      final y = bottomY - (0.15 + (seed * 3.7) % 0.45) * (bottomY - topY);
      final alpha =
          depthHazeWispOpacity * (0.7 + 0.3 * math.sin(_time * 0.35 + i * 1.9));
      canvas
        ..save()
        ..translate(x, y)
        ..scale(1, 0.28);
      canvas.drawCircle(
        Offset.zero,
        depthHazeWispWidth / 2,
        Paint()
          ..shader = Gradient.radial(Offset.zero, depthHazeWispWidth / 2, [
            depthHazeColor.withValues(alpha: alpha),
            depthHazeColor.withValues(alpha: 0),
          ]),
      );
      canvas.restore();
    }
  }
}

double _wrap(double value, double period) {
  final r = value % period;
  return r < 0 ? r + period : r;
}

// ---------------------------------------------------------------------------
// Lava light on the backdrop
// ---------------------------------------------------------------------------

/// Warm light rising off the lava onto everything behind the track: an
/// additive gradient from the lava surface up, breathing slowly.
class LavaUplight extends Component {
  LavaUplight({required this.camera, required this.surfaceY})
    : super(priority: fxPriorityLavaUplight);

  final CameraComponent camera;

  /// World y of the lava surface — where the light is strongest.
  final double surfaceY;

  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final visible = camera.visibleWorldRect;
    final top = surfaceY - lavaUplightHeight;
    final rect = Rect.fromLTRB(
      visible.left - 2,
      top,
      visible.right + 2,
      math.max(surfaceY, visible.bottom + 2),
    );
    final breathe =
        1 +
        lavaUplightFlicker *
            (0.6 * math.sin(_time * 1.3) + 0.4 * math.sin(_time * 3.1 + 1));
    final alpha = (lavaUplightOpacity * breathe).clamp(0.0, 1.0);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = Gradient.linear(
          Offset(0, top),
          Offset(0, surfaceY),
          [
            lavaLightColor.withValues(alpha: 0),
            lavaLightColor.withValues(alpha: alpha * 0.35),
            lavaLightColor.withValues(alpha: alpha),
          ],
          const [0, 0.6, 1],
        ),
    );
  }
}

// ---------------------------------------------------------------------------
// Lava light on the wagons
// ---------------------------------------------------------------------------

/// How much lava light a wagon standing at world [groundY] receives, 0..1:
/// none at [wagonLavaLightZeroY], full at [wagonLavaLightFullY], eased so
/// the lowest carts (slots 2 and 6) stand clearly apart.
double wagonLavaLightAt(double groundY) {
  final k =
      ((groundY - wagonLavaLightZeroY) /
              (wagonLavaLightFullY - wagonLavaLightZeroY))
          .clamp(0.0, 1.0);
  return math.pow(k, wagonLavaLightExponent).toDouble();
}

/// Lights the underside of every wagon by its height above the lava, and
/// keeps doing so as wagons are spawned and cleared — the same observer
/// shape as `WagonLanternLightObserver`.
class WagonLavaLightObserver extends Component {
  WagonLavaLightObserver({required this.track});

  final LinearTrack track;
  final Map<int, Vagao> _litWagons = {};

  @override
  void update(double dt) {
    super.update(dt);
    for (final slot in track.slots) {
      final vagao = slot.vagao;
      if (vagao == null || vagao.isRemoved) {
        _litWagons.remove(slot.index);
        continue;
      }
      if (identical(_litWagons[slot.index], vagao) || !vagao.isLoaded) {
        continue;
      }
      _litWagons[slot.index] = vagao;
      final intensity = wagonLavaLightAt(slot.y);
      if (intensity > 0) {
        vagao.addArtOverlay(
          WagonLavaLight(intensity: intensity, phase: slot.index * 1.7),
        );
      }
    }
  }
}

/// Additive warm gradient over the bottom of the wagon art, masked to the
/// art's own pixels: drawn into a layer as the sprite, then the gradient
/// kept only where the sprite is (`srcIn`), then the layer added onto the
/// frame (`plus`). The cart's underside lights up; the air around it does
/// not.
///
/// Must be a child of the wagon's art [SpriteComponent] (see
/// [Vagao.addArtOverlay]): it reads the sprite currently shown, so state
/// swaps carry the light with them.
class WagonLavaLight extends Component {
  WagonLavaLight({required this.intensity, this.phase = 0})
    : super(priority: 10);

  final double intensity;
  final double phase;
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final art = parent;
    if (art is! SpriteComponent) {
      return;
    }
    final sprite = art.sprite;
    if (sprite == null) {
      return;
    }
    final rect = Offset.zero & art.size.toSize();
    final flicker =
        1 +
        wagonLavaLightFlicker *
            (0.6 * math.sin(_time * 2.3 + phase) +
                0.4 * math.sin(_time * 5.9 + phase * 2));
    final alpha = (wagonLavaLightMaxOpacity * intensity * flicker).clamp(
      0.0,
      1.0,
    );

    canvas.saveLayer(rect, Paint()..blendMode = BlendMode.plus);
    sprite.paint.filterQuality = linkedListTextureQuality;
    sprite.render(canvas, size: art.size);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.srcIn
        ..shader = Gradient.linear(
          Offset(0, rect.bottom),
          Offset(0, rect.bottom - rect.height * wagonLavaLightCoverage),
          [
            lavaLightColor.withValues(alpha: alpha),
            lavaLightColor.withValues(alpha: 0),
          ],
        ),
    );
    canvas.restore();
  }
}

// ---------------------------------------------------------------------------
// Glows on the painted lanterns
// ---------------------------------------------------------------------------

/// A flickering additive glow pinned to each [PaintedLantern] of [layer],
/// recomputed every frame from the layer's own scroll, so the light stays
/// on the lantern as the layer moves (mirrored tiles included).
class PaintedLanternGlows extends Component {
  PaintedLanternGlows({
    required this.layer,
    required this.lanterns,
    required this.opacity,
    required super.priority,
  });

  final ParallaxLayer layer;
  final List<PaintedLantern> lanterns;
  final double opacity;

  Sprite? _glow;
  double _time = 0;
  final Paint _paint = Paint()
    ..blendMode = BlendMode.plus
    ..filterQuality = FilterQuality.low;

  @override
  Future<void> onLoad() async {
    _glow = Sprite(await Flame.images.load(fxGlowWarmSoftAssetPath));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final glow = _glow;
    if (glow == null) {
      return;
    }
    for (final tile in layer.visibleTiles) {
      for (final (i, lantern) in lanterns.indexed) {
        // Fire, not a pulse: two incommensurate waves plus a fast shiver.
        final p = i * 2.39 + tile * 0.7;
        final flicker =
            0.55 * math.sin(_time * 2.1 + p) +
            0.3 * math.sin(_time * 5.3 + p * 1.7) +
            0.15 * math.sin(_time * 13.7 + p * 0.3);
        final alpha = (opacity * (1 + paintedLanternFlicker * flicker)).clamp(
          0.0,
          1.0,
        );
        final size = lantern.diameter * (1 + 0.04 * flicker);
        // Measured on the delivered art; the shipped PNG is larger.
        final centre = layer.worldPointOf(
          Vector2(lantern.x, lantern.y) * backdropSupersample,
          tile: tile,
        );
        _paint.color = Color.fromRGBO(255, 255, 255, alpha);
        glow.render(
          canvas,
          position: centre - Vector2.all(size / 2),
          size: Vector2.all(size),
          overridePaint: _paint,
        );
      }
    }
  }
}

// ---------------------------------------------------------------------------
// Embers and ash
// ---------------------------------------------------------------------------

class _Mote {
  _Mote(this.ember, math.Random rng, MoteDepth depth)
    : x = rng.nextDouble(),
      y = rng.nextDouble(),
      radius =
          depth.minRadius +
          rng.nextDouble() * (depth.maxRadius - depth.minRadius),
      speed = 0.6 + rng.nextDouble() * 0.8,
      phase = rng.nextDouble() * math.pi * 2,
      wobble = 6 + rng.nextDouble() * 14;

  final bool ember;

  /// Normalised start position (0..1) in the wrap domain.
  final double x;
  final double y;
  final double radius;
  final double speed;
  final double phase;
  final double wobble;
}

/// Embers rising off the lava and ash settling, at one [MoteDepth].
///
/// Positions are a pure function of time and camera, from a seeded random
/// layout — no per-frame state — so two runs, or two snapshots taken at the
/// same frame, show the same particles.
class DriftingMotes extends Component {
  DriftingMotes({
    required this.camera,
    required this.depth,
    required this.topY,
    required this.bottomY,
    int seed = 0,
  }) : super(priority: depth.priority) {
    final rng = math.Random(seed);
    _motes = [
      for (var i = 0; i < depth.emberCount; i++) _Mote(true, rng, depth),
      for (var i = 0; i < depth.ashCount; i++) _Mote(false, rng, depth),
    ];
    _emberPaint = Paint()..blendMode = BlendMode.plus;
    _ashPaint = Paint();
    if (depth.blur > 0) {
      final sigma = depth.blur * (depth.minRadius + depth.maxRadius) / 2;
      _emberPaint.maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);
      _ashPaint.maskFilter = MaskFilter.blur(BlurStyle.normal, sigma);
    }
  }

  final CameraComponent camera;
  final MoteDepth depth;

  /// World band the particles live in: embers rise from [bottomY] to
  /// [topY] and start over; ash falls the other way.
  final double topY;
  final double bottomY;

  late final List<_Mote> _motes;
  late final Paint _emberPaint;
  late final Paint _ashPaint;
  double _time = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final visible = camera.visibleWorldRect;
    const margin = 40.0;
    final width = visible.width + 2 * margin;
    final height = bottomY - topY;
    final camX = camera.viewfinder.position.x;
    for (final mote in _motes) {
      final travel =
          _time * depth.speed * mote.speed * (mote.ember ? 1 : -1 / 3);
      final y = bottomY - _wrap(mote.y * height + travel, height);
      final sway =
          mote.wobble * math.sin(_time * 0.9 * mote.speed + mote.phase);
      final x =
          visible.left -
          margin +
          _wrap(mote.x * width + sway - depth.parallaxFactor * camX, width);
      if (mote.ember) {
        // Embers cool as they rise: brightest just off the lava, gone by
        // the top of the band, with a quick flicker.
        final life = ((y - topY) / height).clamp(0.0, 1.0);
        final flicker =
            0.75 + 0.25 * math.sin(_time * 9 * mote.speed + mote.phase);
        final alpha = depth.opacity * life * flicker;
        _emberPaint.color = moteEmberColor.withValues(alpha: alpha * 0.35);
        canvas.drawCircle(Offset(x, y), mote.radius * 2.4, _emberPaint);
        _emberPaint.color = moteEmberCoreColor.withValues(alpha: alpha);
        canvas.drawCircle(Offset(x, y), mote.radius, _emberPaint);
      } else {
        _ashPaint.color = moteAshColor.withValues(alpha: depth.opacity * 0.55);
        canvas.drawCircle(Offset(x, y), mote.radius * 0.8, _ashPaint);
      }
    }
  }
}
