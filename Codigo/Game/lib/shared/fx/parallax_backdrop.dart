import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import 'fx_config.dart';

/// Solid colour painted behind every backdrop layer (Módulo 12, item 1:
/// "uma cor sólida de preenchimento atrás de tudo, sampleada do tom de céu
/// de layer-far.png, para cobrir a faixa sem pintura que sobra no topo").
///
/// Fills the camera's whole visible world rect rather than a fixed
/// canvas-sized box, so it also covers anything the camera's shake or the
/// horizontal pan momentarily exposes outside the 1672x941 canvas — there
/// is never a bare/black edge to see.
///
/// A plain [Component] (not a [PositionComponent]): the world's canvas is
/// already in world coordinates, so [visibleWorldRect] can be drawn
/// verbatim without any local transform.
class SkyFill extends Component {
  final CameraComponent camera;
  final Paint _paint;

  SkyFill({required this.camera, required Color color})
      : _paint = Paint()..color = color,
        super(priority: fxPrioritySkyFill);

  @override
  void render(Canvas canvas) {
    // inflate: guards against a sub-pixel seam at the rect's own edges when
    // the camera sits on a fractional world coordinate.
    canvas.drawRect(camera.visibleWorldRect.inflate(2), _paint);
  }
}

/// One horizontally-wrapping backdrop layer that scrolls at a fraction of
/// the camera's own movement (Módulo 12, item 1 + item 5: "acionando o
/// parallax do item 1 em resposta ao movimento de câmera (não só ao do
/// player)").
///
/// The layer is driven by [CameraComponent.viewfinder]'s position, not by
/// the player's — so it keeps reacting correctly while the camera is still
/// easing towards the player, while it is clamped at a track boundary, and
/// while it is being shaken.
///
/// ## How the parallax offset is derived
///
/// A component sitting at a fixed world coordinate scrolls, relative to the
/// screen, at exactly the camera's speed — i.e. parallax factor 1. To make
/// this layer appear to scroll at [parallaxFactor] instead, its content is
/// drawn shifted by the *difference*:
///
///     shift = (1 - parallaxFactor) * (cameraX - referenceX)
///
/// At `cameraX == referenceX` the shift is zero, so the layer lines up with
/// the world exactly as authored; a `parallaxFactor` of 1 gives a shift of
/// zero everywhere (moves with the world) and 0 gives a shift equal to the
/// camera's whole displacement (pinned to the screen).
///
/// ## Wrapping
///
/// Both source images are authored to tile horizontally without a seam, so
/// the layer just draws however many whole copies the visible rect spans,
/// indexed from the shifted origin. Each tile is drawn with a half-pixel
/// [Sprite.render] `bleed`, which stretches the destination rect outwards
/// by 0.5px on every side: adjacent tiles then overlap slightly instead of
/// meeting exactly, which is what kills the 1px transparent seam that
/// fractional camera zoom would otherwise produce between copies. The
/// stretch is 1px over a 1376px tile (0.07%) and is not perceptible.
///
/// ## Vertical placement
///
/// Both layers are aligned by their **base** to [baselineY] (the canvas's
/// bottom edge), at their native pixel height — never stretched to fill.
/// layer-far (639px) therefore tops out 129px lower than layer-mid (768px),
/// and [SkyFill] is what covers that band.
class ParallaxLayer extends Component {
  final CameraComponent camera;
  final Sprite sprite;
  final double parallaxFactor;

  /// World y of the layer's *bottom* edge.
  final double baselineY;

  /// Camera x at which this layer's shift is zero.
  final double referenceX;

  /// Height (world px) of a vertical fade painted over this layer's own top
  /// edge, from [skyFillColor] fully opaque at the edge down to
  /// fully transparent [topFadeHeight] px below it.
  ///
  /// Without it, a base-aligned layer that is shorter than the visible rect
  /// ends on a dead-straight horizontal line — clearly visible in the build
  /// as a band change right where layer-far's 639px top edge sits. Fading
  /// into the *same* colour [SkyFill] paints behind everything dissolves
  /// that line into the fill instead, so the cave ceiling reads as
  /// disappearing into haze. It does not replace the solid fill; it only
  /// blends into it.
  final double topFadeHeight;

  /// The solid colour [SkyFill] paints; the top fade blends into it.
  final Color skyFillColor;

  /// World px per image px. Layers drawn at different scales are the main
  /// depth cue: the farther the layer, the smaller its detail.
  final double scale;

  /// World x where, at `cameraX == referenceX`, tile 0's left edge sits.
  /// Lets a panorama that is wider than the screen but not authored to
  /// tile be centred on the arena instead of starting at x 0.
  final double originX;

  /// Draws every odd tile mirrored, so an image whose left and right edges
  /// do not match still repeats without a seam (each edge meets itself).
  final bool mirrorTiles;

  /// Optional heat shimmer over the layer's lower band (see [HeatWarp]).
  /// Null draws every tile exactly as before.
  final HeatWarp? heatWarp;

  final Paint _paint;
  double _time = 0;

  ParallaxLayer({
    required this.camera,
    required this.sprite,
    required this.parallaxFactor,
    required this.baselineY,
    required this.referenceX,
    required this.topFadeHeight,
    required this.skyFillColor,
    required int priority,
    this.scale = 1,
    this.originX = 0,
    this.mirrorTiles = false,
    this.heatWarp,
  })  : _paint = Paint()
          // Pixel art at native size: never let the sampler blend
          // neighbouring texels, which would soften the art and reintroduce
          // tile seams. A rescaled layer would shimmer with nearest-neighbour
          // instead (uneven doubled pixels while it scrolls), so it filters.
          ..filterQuality = scale == 1 ? FilterQuality.none : FilterQuality.low
          ..isAntiAlias = false,
        super(priority: priority);

  /// Filtro de amostragem da camada. A fase pode trocar o padrão (ver
  /// `TextureSmoothing` na lista encadeada).
  FilterQuality get filterQuality => _paint.filterQuality;
  set filterQuality(FilterQuality value) => _paint.filterQuality = value;

  /// Rendered size of one tile in world px.
  Vector2 get tileSize => sprite.srcSize * scale;

  /// Loads [assetPath] through Flame's shared image cache and builds a
  /// layer from it at the image's native size.
  static Future<ParallaxLayer> load({
    required CameraComponent camera,
    required String assetPath,
    required double parallaxFactor,
    required double baselineY,
    required double referenceX,
    required double topFadeHeight,
    required Color skyFillColor,
    required int priority,
    double scale = 1,
    double? centreX,
    bool mirrorTiles = false,
    HeatWarp? heatWarp,
  }) async {
    final image = await Flame.images.load(assetPath);
    return ParallaxLayer(
      scale: scale,
      // [centreX]: the world x the middle of tile 0 lands on at
      // `cameraX == referenceX`.
      originX: centreX == null ? 0 : centreX - image.width * scale / 2,
      mirrorTiles: mirrorTiles,
      heatWarp: heatWarp,
      camera: camera,
      sprite: Sprite(image),
      parallaxFactor: parallaxFactor,
      baselineY: baselineY,
      referenceX: referenceX,
      topFadeHeight: topFadeHeight,
      skyFillColor: skyFillColor,
      priority: priority,
    );
  }

  /// World x of tile 0's left edge at the current camera position.
  double get _shift =>
      originX +
      (1 - parallaxFactor) * (camera.viewfinder.position.x - referenceX);

  /// Indices of the tiles that intersect the camera's visible rect.
  Iterable<int> get visibleTiles sync* {
    final tileWidth = sprite.srcSize.x * scale;
    if (tileWidth <= 0) {
      return;
    }
    final visible = camera.visibleWorldRect;
    final shift = _shift;
    final first = ((visible.left - shift) / tileWidth).floor();
    final last = ((visible.right - shift) / tileWidth).ceil();
    for (var i = first; i <= last; i++) {
      yield i;
    }
  }

  /// World position, at the current camera, of [imagePoint] (image px) as
  /// drawn in tile [tile] — mirrored tiles included. Lets something be
  /// pinned to a detail painted in the layer (a glow on a painted lantern)
  /// and scroll with it.
  Vector2 worldPointOf(Vector2 imagePoint, {int tile = 0}) {
    final x = mirrorTiles && tile.isOdd
        ? sprite.srcSize.x - imagePoint.x
        : imagePoint.x;
    return Vector2(
      _shift + (tile + x / sprite.srcSize.x) * sprite.srcSize.x * scale,
      baselineY - (sprite.srcSize.y - imagePoint.y) * scale,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
  }

  @override
  void render(Canvas canvas) {
    final visible = camera.visibleWorldRect;
    final tileWidth = sprite.srcSize.x * scale;
    final tileHeight = sprite.srcSize.y * scale;
    if (tileWidth <= 0) {
      return;
    }

    final shift = _shift;
    final top = baselineY - tileHeight;

    final size = Vector2(tileWidth, tileHeight);
    for (final i in visibleTiles) {
      final left = shift + i * tileWidth;
      if (mirrorTiles && i.isOdd) {
        canvas
          ..save()
          ..translate(left + tileWidth, 0)
          ..scale(-1, 1);
        _renderTile(canvas, 0, top, size, mirrored: true);
        canvas.restore();
        continue;
      }
      _renderTile(canvas, left, top, size);
    }

    _renderTopFade(canvas, visible, top);
  }

  void _renderTile(
    Canvas canvas,
    double left,
    double top,
    Vector2 size, {
    bool mirrored = false,
  }) {
    final warp = heatWarp;
    final bottom = top + size.y;
    final warpTop = warp == null ? bottom : warp.bottomY - warp.height;
    if (warp == null || warpTop >= bottom) {
      sprite.render(
        canvas,
        position: Vector2(left, top),
        size: size,
        overridePaint: _paint,
        bleed: 0.5,
      );
      return;
    }

    // Above the band: one draw, as without the warp. Inside it: horizontal
    // strips, each pushed sideways by its own phase of the wave. A mirrored
    // tile negates the push so neighbouring tiles move the same way and
    // their seam stays closed.
    final image = sprite.image;
    final src = sprite.src;
    final srcPerWorld = src.height / size.y;
    final split = warpTop.clamp(top, bottom);
    if (split > top) {
      canvas.drawImageRect(
        image,
        Rect.fromLTRB(
            src.left, src.top, src.right, src.top + (split - top) * srcPerWorld),
        Rect.fromLTRB(left - 0.5, top - 0.5, left + size.x + 0.5, split + 0.5),
        _paint,
      );
    }
    final sign = mirrored ? -1.0 : 1.0;
    for (var y = split; y < bottom; y += warp.stripHeight) {
      final y1 = math.min(y + warp.stripHeight, bottom);
      final dx = sign * warp.offsetAt(y, _time);
      canvas.drawImageRect(
        image,
        Rect.fromLTRB(src.left, src.top + (y - top) * srcPerWorld, src.right,
            src.top + (y1 - top) * srcPerWorld),
        Rect.fromLTRB(left + dx - 0.5, y, left + size.x + dx + 0.5, y1 + 0.5),
        _paint,
      );
    }
  }

  /// Dissolves this layer's hard top edge into [SkyFill]'s colour — see
  /// [topFadeHeight]. Drawn as part of *this* layer's render, so it lands
  /// after the layer's own tiles and before the next (nearer) layer's,
  /// which is what keeps a nearer layer from being fogged by a farther
  /// one's fade.
  void _renderTopFade(Canvas canvas, Rect visible, double top) {
    if (topFadeHeight <= 0 || top >= visible.bottom) {
      return;
    }
    // Starts slightly *above* the layer's own top edge: the tiles are drawn
    // with `bleed: 0.5`, so they paint a half-pixel higher than `top`, and a
    // fade starting exactly at `top` leaves that sliver uncovered — which
    // showed up in the build as a 1px dark line wherever the source image's
    // first row happens to be dark rock. Everything above `top` is already
    // the identical [skyFillColor] from [SkyFill], so overshooting
    // into it costs nothing.
    final fadeTop = top - 2;
    final fadeRect = Rect.fromLTRB(
      visible.left - 2,
      fadeTop,
      visible.right + 2,
      top + topFadeHeight,
    );
    if (!fadeRect.overlaps(visible)) {
      return;
    }
    canvas.drawRect(
      fadeRect,
      Paint()
        ..shader = Gradient.linear(
          Offset(fadeRect.left, fadeRect.top),
          Offset(fadeRect.left, fadeRect.bottom),
          <Color>[
            skyFillColor,
            skyFillColor.withAlpha(0),
          ],
        ),
    );
  }
}

/// Heat shimmer for a [ParallaxLayer]: the band above a hot surface is drawn
/// in thin horizontal strips, each shifted sideways by a travelling sine.
///
/// Done on the layer's own draw rather than as a fragment shader over the
/// frame: Flutter's canvas cannot sample what is already behind a draw
/// (backdrop shaders are Impeller-only), and the strips give the same
/// read on every backend.
class HeatWarp {
  const HeatWarp({
    required this.bottomY,
    required this.height,
    required this.amplitude,
    this.wavelength = 26,
    this.speed = 2.6,
    this.stripHeight = 2,
  });

  /// World y where the shimmer is strongest (the hot surface).
  final double bottomY;

  /// World px above [bottomY] over which it fades to nothing.
  final double height;

  /// Peak sideways push, world px.
  final double amplitude;

  /// Vertical distance between two crests, world px.
  final double wavelength;

  /// Radians per second the wave travels at.
  final double speed;

  /// Height of each redrawn strip, world px.
  final double stripHeight;

  /// Sideways push of the row at world [y] at time [t].
  double offsetAt(double y, double t) {
    final strength = (1 - (bottomY - y) / height).clamp(0.0, 1.0);
    if (strength == 0) {
      return 0;
    }
    // Two waves at unrelated rates, so the ripple never reads as a
    // single regular sine scrolling upwards.
    final wave = 0.65 * math.sin(y / wavelength * 2 * math.pi + t * speed) +
        0.35 * math.sin(y / (wavelength * 0.43) * 2 * math.pi - t * speed * 1.7);
    return amplitude * strength * strength * wave;
  }
}

/// Subtle edge darkening, drawn in **viewport** (screen) space so it stays
/// pinned to the screen's borders regardless of where the camera is.
///
/// Added at [fxPriorityVignette] (negative) so it renders *before* — and
/// therefore underneath — the existing `DebugHelpOverlay`, which keeps its
/// default `priority: 0`. The debug HUD is out of scope for this module and
/// must stay exactly as legible as it was.
///
/// The gradient is fully transparent out to [vignetteInnerStop] of the
/// screen's half-diagonal, so the entire central gameplay band is drawn at
/// unmodified brightness — only the corners darken, to at most
/// [vignetteCornerOpacity].
class Vignette extends Component {
  final CameraComponent camera;

  Vignette({required this.camera}) : super(priority: fxPriorityVignette);

  Rect? _cachedRect;
  Paint? _cachedPaint;

  @override
  void render(Canvas canvas) {
    final size = camera.viewport.size;
    if (size.x <= 0 || size.y <= 0) {
      return;
    }
    final rect = Rect.fromLTWH(0, 0, size.x, size.y);

    // Building a gradient shader is not free, and the viewport only
    // changes size on a window resize — cache it between frames.
    if (_cachedRect != rect || _cachedPaint == null) {
      _cachedRect = rect;
      final hw = rect.width / 2;
      final hh = rect.height / 2;
      _cachedPaint = Paint()
        ..shader = Gradient.radial(
          rect.center,
          // Half-diagonal, so the gradient's outer stop lands exactly on
          // the screen corners and `vignetteInnerStop` is a fraction of
          // that same distance.
          math.sqrt(hw * hw + hh * hh),
          <Color>[
            const Color(0x00000000),
            const Color(0x00000000),
            // Target corner opacity baked into the gradient itself —
            // `Paint.color` is documented as unused once a shader is set.
            const Color.fromRGBO(0, 0, 0, vignetteCornerOpacity),
          ],
          const <double>[0, vignetteInnerStop, 1],
        );
    }

    canvas.drawRect(rect, _cachedPaint!);
  }
}
