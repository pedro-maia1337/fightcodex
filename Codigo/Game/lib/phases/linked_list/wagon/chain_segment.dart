import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../fx/ambient_light.dart';
import '../track/slot.dart';
import 'vagao.dart';
import '../linked_list_assets.dart';

/// Spritesheet of individual, repeatable chain-link tiles.
///
/// **Módulo 16:** `chains-v2.png` (tools/linked_list/process_new_assets.py)
/// — a 4x2 grid of square cells, each element centred in its cell. Row 0 is
/// plain iron: flat link, edge-on link, cracked link, broken halves. Row 1
/// is the same four glowing cyan — the "energised `next` pointer" look,
/// used by the pulse that runs head -> tail along the list.
const String chainLinkSheetAssetPath =
    '${linkedListAssetRoot}wagons/spritesheets/chains-v2.png';
const double chainLinkCellSize = 416;

/// One tile in the sheet, keyed by (row, column).
enum ChainLinkKind {
  intact(0, 0),
  edgeOn(0, 1),
  cracking(0, 2),
  broken(0, 3),
  glowIntact(1, 0),
  glowEdgeOn(1, 1);

  final int row;
  final int column;
  const ChainLinkKind(this.row, this.column);
}

/// Centre-to-centre distance (native px) between consecutive flat links:
/// each flat-link tile carries a half of its neighbours (the edge-on stubs
/// at x 15..79 and 335..401 of the cell), whose centres sit 321px apart —
/// so placing tiles 321px apart overlaps the stubs exactly.
const double _chainLinkNativePitch = 321;

/// Render scale applied to every link tile: a link 192 native px tall
/// draws ~14px thick, in proportion with the 84px wagons. It was 0.09
/// (~17px) when the wagons were 108px, and read as too heavy once they
/// shrank; 20% down follows the wagon (the Módulo 15 links were ~7px and
/// disappeared into the background).
const double chainLinkRenderScale = 0.072;

double get chainLinkWorldPitch => _chainLinkNativePitch * chainLinkRenderScale;

/// The `next` pulse: a cyan glow that runs from the head (slot 0 side) to
/// the tail along every segment, once every [chainPulsePeriod] seconds,
/// taking [chainPulseTravel] to cross the whole list. It shows the
/// direction the pointers point — the one thing a static chain cannot.
const double chainPulsePeriod = 3.2;
const double chainPulseTravel = 1.4;

/// Half-width of the glowing stretch, in segments (1 = a whole segment).
const double chainPulseHalfWidth = 0.18;

/// How much a segment sags below the straight line between its two
/// anchors, as a fraction of the segment's horizontal span — the "curva
/// de catenária simples" from the module prompt (Tarefa 2b/c). See
/// [_CatenaryCurve] for the actual curve math.
const double _chainSagRatio = 0.16;

/// Loads (once) and caches the [SpriteSheet] backing every [ChainSegment]
/// — sharing one loaded sheet instead of each segment re-decoding the
/// same image.
class ChainLinkSheet {
  static SpriteSheet? _sheet;

  static Future<SpriteSheet> load() async {
    final cached = _sheet;
    if (cached != null) {
      return cached;
    }
    final image = await Flame.images.load(chainLinkSheetAssetPath);
    final sheet = SpriteSheet(image: image, srcSize: Vector2.all(chainLinkCellSize));
    _sheet = sheet;
    return sheet;
  }
}

/// `dart:math` has no hyperbolic functions.
double _cosh(double x) => (math.exp(x) + math.exp(-x)) / 2;

/// A symmetric catenary-like droop added on top of the straight-line
/// interpolation between two (possibly unequal-height) points. Not the
/// exact unequal-support catenary equation — a standard, much simpler
/// game-dev approximation: solve the horizontal-span-only catenary sag
/// `a*(cosh(L/2a) - 1)` for the parameter `a` that hits a target sag
/// (fraction of the horizontal span), then add that shape's vertical
/// offset on top of the plain lerp between the two endpoints. Visually
/// indistinguishable from a true catenary at this scale, and avoids
/// solving the transcendental unequal-height case.
class _CatenaryCurve {
  final Vector2 from;
  final Vector2 to;
  final double _a;
  final double _horizontalSpan;

  _CatenaryCurve._(this.from, this.to, this._a, this._horizontalSpan);

  factory _CatenaryCurve(Vector2 from, Vector2 to, double sagRatio) {
    final horizontalSpan = (to.x - from.x).abs();
    if (horizontalSpan < 1e-3) {
      // No horizontal run (shouldn't happen for this track's slots, but
      // guarded so the curve degenerates to a straight line instead of
      // dividing by ~0 below).
      return _CatenaryCurve._(from, to, 1, horizontalSpan);
    }
    final targetSag = sagRatio * horizontalSpan;
    final a = _solveCatenaryParameter(horizontalSpan, targetSag);
    return _CatenaryCurve._(from, to, a, horizontalSpan);
  }

  /// Solves `a*(cosh(L/(2a)) - 1) = sag` for `a` via bisection. The LHS is
  /// monotonically decreasing in `a` (from +infinity as `a -> 0` to 0 as
  /// `a -> infinity`), so a unique root always exists for `sag > 0`.
  static double _solveCatenaryParameter(double span, double sag) {
    if (sag < 1e-6) {
      // Effectively a straight line — any huge `a` flattens the sag to
      // ~0, so returning a large constant is equivalent without a solve.
      return span * 1000;
    }
    var lo = span * 1e-4;
    var hi = span * 1000;
    double f(double a) => a * (_cosh(span / (2 * a)) - 1) - sag;

    for (var i = 0; i < 60; i++) {
      final mid = (lo + hi) / 2;
      if (f(mid) > 0) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// Point on the curve at `t` in `[0, 1]` (0 = [from], 1 = [to]).
  Vector2 pointAt(double t) {
    final baseX = from.x + t * (to.x - from.x);
    final baseY = from.y + t * (to.y - from.y);
    if (_horizontalSpan < 1e-3) {
      return Vector2(baseX, baseY);
    }
    final sagOffset = _a * _cosh(_horizontalSpan / (2 * _a)) -
        _a * _cosh((t - 0.5) * _horizontalSpan / _a);
    return Vector2(baseX, baseY + sagOffset);
  }

  /// Tangent angle (radians) at `t`, via central finite difference —
  /// simpler and just as accurate at this resolution as differentiating
  /// the closed form by hand.
  double tangentAngleAt(double t) {
    const eps = 0.001;
    final t0 = (t - eps).clamp(0.0, 1.0);
    final t1 = (t + eps).clamp(0.0, 1.0);
    final delta = pointAt(t1) - pointAt(t0);
    return math.atan2(delta.y, delta.x);
  }
}

/// How the links along a segment should currently be drawn — derived 1:1
/// from the far-side [Vagao]'s current asset (module prompt, Tarefa 2d).
enum _SegmentMode { intact, tremor, crackingCenter, breakingCenter, ruptured }

/// Módulo 13: rebuilt over the regenerated 15-frame wagon set. The
/// contract is unchanged — the chain mirrors the far-side wagon's current
/// art — and so is the meaning of each mode; the regenerated art simply
/// spells the same progression out over more frames:
///  * idle                    -> intact
///  * the 4 tremor frames     -> tremor
///  * break1/break2           -> crackingCenter  (elo começando a se soltar)
///  * link_detached1/2        -> breakingCenter  (elo já solto/pendurado)
///  * falling* / impact*      -> ruptured        (o vagão se foi)
final Map<String, _SegmentMode> _modeForVagaoAsset = {
  vagaoIdleFrame.assetPath: _SegmentMode.intact,
  for (final frame in vagaoTremorFrames) frame.assetPath: _SegmentMode.tremor,
  vagaoFallingFrames[0].assetPath: _SegmentMode.crackingCenter,
  vagaoFallingFrames[1].assetPath: _SegmentMode.crackingCenter,
  vagaoFallingFrames[2].assetPath: _SegmentMode.breakingCenter,
  vagaoFallingFrames[3].assetPath: _SegmentMode.breakingCenter,
  for (final frame in vagaoFallingFrames.skip(4))
    frame.assetPath: _SegmentMode.ruptured,
};
/// Purely decorative chain segment between two adjacent track points
/// (boss<->slot0, or slot[i]<->slot[i+1]), rendered as a row of
/// individual, individually-rotated link tiles distributed along a
/// catenary-like curve — see module prompt for the full rationale behind
/// replacing the old single-stretched-image `ChainLink`.
///
/// Reacts to (never drives) the wagon occupying [farSlot], mirroring the
/// exact same synchronization contract the old component had:
/// - Invisible until [farSlot] is occupied for the first time.
/// - While occupied, mirrors [Vagao.currentAssetPath] via
///   [_modeForVagaoAsset] every frame.
/// - Once ruptured (the wagon starts actually falling) and the boss then
///   clears the slot, `farSlot.vagao` becomes null — this component just
///   stops polling and keeps showing the frozen ruptured layout (a full
///   near-side run of intact links ending in a [ChainLinkKind.brokenTip]
///   terminator), with no special-cased "removed" branch.
/// - A new [Vagao] later occupying the same slot is a different instance
///   (reference inequality) and resets the segment back to fully intact.
///
/// Never touches `farSlot.vagao`, colliders, or physics.
class ChainSegment extends PositionComponent {
  final Vector2 fromAnchor; // near-boss side, fixed anchor.
  final Vector2 toAnchor; // far-from-boss side, the side that "hangs" here.
  final double segmentDistance; // from slots_config.json, not re-derived.
  final Slot farSlot;

  late final _CatenaryCurve _curve;
  final List<SpriteComponent> _links = [];
  int _middleIndex = 0;

  SpriteSheet? _sheet;
  Vagao? _lastVagao;
  String? _lastVagaoAsset;
  _SegmentMode _mode = _SegmentMode.intact;
  final List<double> _restAngles = [];

  /// Position of this segment along the list, from the head (0) — the
  /// `next` pulse reaches segment `i` after `i / segmentCount` of its run.
  final int listIndex;
  final int segmentCount;
  double _time = 0;

  ChainSegment({
    required this.fromAnchor,
    required this.toAnchor,
    required this.segmentDistance,
    required this.farSlot,
    this.listIndex = 0,
    this.segmentCount = 1,
    super.priority,
  }) : super(position: Vector2.zero(), anchor: Anchor.topLeft);
  // This component itself stays at the world origin, unrotated — every
  // link is placed directly in world coordinates, since they each need
  // an independent position/rotation along the curve, not a shared one.

  @override
  Future<void> onLoad() async {
    _sheet = await ChainLinkSheet.load();
    _curve = _CatenaryCurve(fromAnchor, toAnchor, _chainSagRatio);

    final placements = _computeLinkPlacements();
    _middleIndex = placements.length ~/ 2;

    for (final placement in placements) {
      final link = SpriteComponent(
        sprite: _sheet!.getSprite(ChainLinkKind.intact.row, ChainLinkKind.intact.column),
        anchor: Anchor.center,
        position: placement.position,
        angle: placement.angle,
        scale: Vector2.all(chainLinkRenderScale),
      );
      // Módulo 13, item 2: same cool wash as the wagons the chain hangs
      // between — without it the links would be the one piece of the
      // wagon/chain art family still reading as pasted on.
      applyChainTint(link);
      link.opacity = 0;
      _links.add(link);
      _restAngles.add(placement.angle);
      await add(link);
    }
  }

  /// Samples the curve finely to get its real arc length, then places
  /// links at even arc-length intervals (not evenly in `t`, which would
  /// bunch them up on steeper stretches of a sagging curve).
  List<_LinkPlacement> _computeLinkPlacements() {
    const sampleCount = 64;
    final samples = <Vector2>[];
    final cumulativeLength = <double>[0];
    for (var i = 0; i <= sampleCount; i++) {
      final t = i / sampleCount;
      samples.add(_curve.pointAt(t));
      if (i > 0) {
        cumulativeLength.add(
          cumulativeLength.last + (samples[i] - samples[i - 1]).length,
        );
      }
    }
    final totalLength = cumulativeLength.last;
    final linkCount = math.max(1, (totalLength / chainLinkWorldPitch).round());

    final placements = <_LinkPlacement>[];
    for (var i = 0; i < linkCount; i++) {
      final targetLength = (i + 0.5) * totalLength / linkCount;
      final t = _tAtArcLength(targetLength, cumulativeLength, sampleCount);
      placements.add(
        _LinkPlacement(position: _curve.pointAt(t), angle: _curve.tangentAngleAt(t)),
      );
    }
    return placements;
  }

  double _tAtArcLength(
    double targetLength,
    List<double> cumulativeLength,
    int sampleCount,
  ) {
    for (var i = 1; i <= sampleCount; i++) {
      if (cumulativeLength[i] >= targetLength) {
        final segStart = cumulativeLength[i - 1];
        final segEnd = cumulativeLength[i];
        final segFrac = segEnd > segStart
            ? (targetLength - segStart) / (segEnd - segStart)
            : 0.0;
        return ((i - 1) + segFrac) / sampleCount;
      }
    }
    return 1.0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    if (_sheet == null) {
      return;
    }

    final vagao = farSlot.vagao;
    if (vagao != null) {
      if (!identical(vagao, _lastVagao)) {
        _lastVagao = vagao;
        _lastVagaoAsset = null; // force a state re-apply below.
      }
      final asset = vagao.currentAssetPath;
      if (asset != _lastVagaoAsset) {
        _lastVagaoAsset = asset;
        _mode = _modeForVagaoAsset[asset] ?? _SegmentMode.intact;
      }
    }
    // A slot that was never occupied stays invisible; one whose wagon was
    // just removed keeps showing the frozen ruptured layout.
    if (_lastVagao == null) {
      return;
    }
    _render();
  }

  /// Where the head->tail pulse is right now, in segment units, or null
  /// between runs.
  double? get _pulsePosition {
    final t = _time % chainPulsePeriod;
    if (t > chainPulseTravel) {
      return null;
    }
    return t / chainPulseTravel * segmentCount;
  }

  void _render() {
    final sheet = _sheet!;
    Sprite sprite(ChainLinkKind kind) => sheet.getSprite(kind.row, kind.column);
    final pulse = _pulsePosition;
    final count = _links.length;

    for (var i = 0; i < count; i++) {
      final link = _links[i];
      link.opacity = 1;
      link.angle = _restAngles[i];

      var kind = ChainLinkKind.intact;
      switch (_mode) {
        case _SegmentMode.intact:
          break;
        case _SegmentMode.tremor:
          // The links rattle in place instead of swapping art.
          link.angle += math.sin(_time * 38 + i * 1.3) * 0.12;
        case _SegmentMode.crackingCenter:
          if (i == _middleIndex) kind = ChainLinkKind.cracking;
        case _SegmentMode.breakingCenter:
          if (i == _middleIndex) kind = ChainLinkKind.broken;
        case _SegmentMode.ruptured:
          if (i == _middleIndex) {
            kind = ChainLinkKind.broken;
          } else if (i > _middleIndex) {
            // The far side fell with the wagon.
            link.opacity = 0;
          }
      }

      if (kind == ChainLinkKind.intact &&
          pulse != null &&
          _mode != _SegmentMode.ruptured) {
        final along = listIndex + (i + 0.5) / count;
        if ((along - pulse).abs() <= chainPulseHalfWidth) {
          kind = ChainLinkKind.glowIntact;
        }
      }
      link.sprite = sprite(kind);
    }
  }
}

class _LinkPlacement {
  final Vector2 position;
  final double angle;

  const _LinkPlacement({required this.position, required this.angle});
}
