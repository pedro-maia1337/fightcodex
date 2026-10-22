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
/// Gravity on the loose halves of a broken chain, world px/s².
const double chainRopeGravity = 1500;

/// Share of velocity a loose link keeps per second (air drag), so a
/// dangling half swings a few times and settles instead of forever.
const double chainRopeDamping = 0.35;

/// Constraint passes per frame: enough for the links to read as rigid.
const int chainRopeIterations = 12;

/// Seconds a half that lost both its anchors takes to fade out as it falls.
const double chainRopeFadeTime = 0.6;

/// How far from a wagon's centre (where the chain's end point sits) the
/// chain leaves the cart's side — the link it hangs from once broken.
const double chainSideOffset = 38;

/// Purely decorative chain segment between two adjacent track points
/// (slot[i]<->slot[i+1], or a wall anchor<->the tail), rendered as a row of
/// individual, individually-rotated link tiles distributed along a
/// catenary-like curve — see module prompt for the full rationale behind
/// replacing the old single-stretched-image `ChainLink`.
///
/// Reacts to (never drives) the wagons at **both** ends:
/// - With both ends present it hangs as the static catenary, and mirrors
///   the art of whichever end wagon is shaking loose via
///   [_modeForVagaoAsset] (rattle, cracking middle link, broken link).
/// - When an end wagon falls, the chain **parts at its middle link**: the
///   half on the side that is still there dangles from the cart's side and
///   swings down under gravity; the half on the falling side is dragged
///   down with the cart's art and, once the cart is gone, falls free and
///   fades. A simple Verlet rope does the motion — links keep their
///   spacing, nothing stretches.
/// - Before, only the end called `farSlot` was watched: the segment on the
///   other side of a fallen wagon stayed attached to the empty slot, and
///   the broken half stayed frozen in its catenary shape, so the two met
///   in mid-air over the hole.
/// - A new wagon in the missing slot re-links the segment (back to the
///   static catenary).
///
/// An end with no slot ([nearSlot] null) is fixed scenery (the wall anchor
/// at the tail) and is always present.
///
/// Never touches either slot's wagon, colliders, or physics.
class ChainSegment extends PositionComponent {
  final Vector2 fromAnchor;
  final Vector2 toAnchor;
  final double segmentDistance; // from slots_config.json, not re-derived.

  /// The slot at [fromAnchor]'s end, or null for a fixed anchor.
  final Slot? nearSlot;

  /// The slot at [toAnchor]'s end.
  final Slot farSlot;

  late final _CatenaryCurve _curve;
  final List<SpriteComponent> _links = [];
  final List<Vector2> _restPositions = [];
  int _middleIndex = 0;

  SpriteSheet? _sheet;
  _SegmentMode _mode = _SegmentMode.intact;
  final List<double> _restAngles = [];

  /// The loose halves while the chain is parted, or null while it is whole.
  List<_RopeHalf>? _halves;

  /// Wagons the current halves were built against, so a different wagon
  /// arriving at either end is noticed.
  Vagao? _nearAtPart;
  Vagao? _farAtPart;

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
    this.nearSlot,
    this.listIndex = 0,
    this.segmentCount = 1,
    super.priority,
  }) : super(position: Vector2.zero(), anchor: Anchor.topLeft);
  // This component itself stays at the world origin, unrotated — every
  // link is placed directly in world coordinates, since they each need
  // an independent position/rotation along the curve, not a shared one.

  /// Whether the chain is currently parted (test/debug hook).
  bool get isParted => _halves != null;

  /// World positions of the links that are drawn (test/debug hook).
  List<Vector2> get visibleLinkPositions => [
        for (final link in _links)
          if (link.opacity > 0) link.position.clone(),
      ];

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
      _restPositions.add(placement.position.clone());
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

  // --- Ends ---------------------------------------------------------------------

  /// A wagon that still holds its end of the chain: present, not falling.
  static bool _holds(Vagao? vagao) =>
      vagao != null &&
      !vagao.isRemoved &&
      vagao.state != VagaoState.falling &&
      vagao.state != VagaoState.removed;

  /// How far [vagao]'s drawn art is from rest (jolt, sway, plunge...).
  /// Zero until the wagon has loaded its art: one created this frame (an
  /// insertion, a respawn) has nothing drawn to follow yet.
  static Vector2 _artOffset(Vagao vagao) => vagao.isLoaded
      ? vagao.debugVisualPosition - vagao.visualRestingOffset
      : Vector2.zero();

  /// The furthest-along break shown by either end wagon's art: one end
  /// trembling while the other already snapped is a snapped chain.
  _SegmentMode get _endMode {
    var mode = _SegmentMode.intact;
    for (final vagao in [farSlot.vagao, nearSlot?.vagao]) {
      if (vagao == null || vagao.isRemoved) continue;
      final m = _modeForVagaoAsset[vagao.currentAssetPath];
      if (m != null && m.index > mode.index) mode = m;
    }
    return mode;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;

    if (_sheet == null || _links.isEmpty) {
      return;
    }

    final near = nearSlot?.vagao;
    final far = farSlot.vagao;
    final nearExists = nearSlot == null || (near != null && !near.isRemoved);
    final farExists = far != null && !far.isRemoved;

    // Whole while both ends are there and neither cart's art has snapped
    // yet — a cart still showing its cracking/breaking frames keeps the
    // chain on, so it parts on the frame the art says it does.
    _mode = _endMode;
    final whole = nearExists && farExists && _mode != _SegmentMode.ruptured;

    if (whole) {
      if (_halves != null) {
        _halves = null; // a new wagon re-linked the chain.
      }
      _renderWhole();
      return;
    }

    if (!nearExists && !farExists && _halves == null) {
      // Neither end ever there (or both long gone): nothing to draw.
      for (final link in _links) {
        link.opacity = 0;
      }
      return;
    }

    // Parted. Build the halves once, from where the links are now, and
    // rebuild if a different wagon turned up at either end meanwhile.
    if (_halves == null ||
        (near != null && !identical(near, _nearAtPart) && _holds(near)) ||
        (far != null && !identical(far, _farAtPart) && _holds(far))) {
      _part(near, far);
    }
    _simulate(dt.clamp(0.0, 1 / 30), near, far);
    _renderHalves();
  }

  /// Splits the chain at its middle link into two ropes, each pinned to
  /// its end (wagon side link, or the fixed anchor) for as long as that
  /// end has something to hang from.
  void _part(Vagao? near, Vagao? far) {
    _nearAtPart = near;
    _farAtPart = far;
    final count = _links.length;
    // From each end towards the break.
    final nearIdx = [for (var i = 0; i <= _middleIndex; i++) i];
    final farIdx = [for (var i = count - 1; i > _middleIndex; i--) i];
    // A link already faded out (a half that fell away earlier) comes back
    // from its rest place, not from wherever it ended up.
    Vector2 start(int i) => _links[i].opacity > 0
        ? _links[i].position.clone()
        : _restPositions[i].clone();
    _halves = [
      if (nearIdx.isNotEmpty)
        _RopeHalf(
          indices: nearIdx,
          positions: [for (final i in nearIdx) start(i)],
          pinCount: _pinCount(nearIdx, fromAnchor),
          end: _End.near,
        ),
      if (farIdx.isNotEmpty)
        _RopeHalf(
          indices: farIdx,
          positions: [for (final i in farIdx) start(i)],
          pinCount: _pinCount(farIdx, toAnchor),
          end: _End.far,
        ),
    ];
  }

  /// How many links, from the end, sit behind the cart (or at the wall
  /// anchor) and move rigidly with it: everything up to the first link
  /// outside [chainSideOffset]. A fixed anchor pins just its first link.
  int _pinCount(List<int> indices, Vector2 endPoint) {
    var n = 1;
    while (n < indices.length &&
        (_restPositions[indices[n - 1]].x - endPoint.x).abs() < chainSideOffset) {
      n++;
    }
    return n;
  }

  /// Where an end's pinned links are now, as an offset from rest, or null
  /// when nothing holds that end any more.
  Vector2? _endOffset(_End end, Vagao? near, Vagao? far) {
    if (end == _End.near) {
      if (nearSlot == null) return Vector2.zero(); // fixed anchor
      final v = identical(near, _nearAtPart) ? near : null;
      return v == null || v.isRemoved ? null : _artOffset(v);
    }
    final v = identical(far, _farAtPart) ? far : null;
    return v == null || v.isRemoved ? null : _artOffset(v);
  }

  void _simulate(double dt, Vagao? near, Vagao? far) {
    final pitch = chainLinkWorldPitch;
    final keep = math.pow(chainRopeDamping, dt).toDouble();
    for (final half in _halves!) {
      final offset = _endOffset(half.end, near, far);
      final pinned = offset == null ? 0 : half.pinCount;
      if (offset == null) {
        half.freeTime += dt;
      }
      // Pinned links ride the cart (or stay at the anchor).
      for (var k = 0; k < pinned; k++) {
        final rest = _restPositions[half.indices[k]];
        half.positions[k].setFrom(rest + offset!);
        half.previous[k].setFrom(half.positions[k]);
      }
      // Verlet integration for the rest.
      for (var k = pinned; k < half.positions.length; k++) {
        final p = half.positions[k];
        final velocity = (p - half.previous[k])..scale(keep);
        half.previous[k].setFrom(p);
        p
          ..add(velocity)
          ..y += chainRopeGravity * dt * dt;
      }
      // Keep consecutive links one pitch apart; pinned ones never move.
      for (var it = 0; it < chainRopeIterations; it++) {
        for (var k = 0; k + 1 < half.positions.length; k++) {
          final a = half.positions[k];
          final b = half.positions[k + 1];
          final delta = b - a;
          final distance = delta.length;
          if (distance < 1e-6) continue;
          final error = (distance - pitch) / distance;
          final aFixed = k < pinned;
          final bFixed = k + 1 < pinned;
          if (aFixed && bFixed) continue;
          if (aFixed) {
            b.sub(delta * error);
          } else if (bFixed) {
            a.add(delta * error);
          } else {
            a.add(delta * (error / 2));
            b.sub(delta * (error / 2));
          }
        }
      }
    }
  }

  // --- Drawing ------------------------------------------------------------------

  /// Where the head->tail pulse is right now, in segment units, or null
  /// between runs.
  double? get _pulsePosition {
    final t = _time % chainPulsePeriod;
    if (t > chainPulseTravel) {
      return null;
    }
    return t / chainPulseTravel * segmentCount;
  }

  Sprite _sprite(ChainLinkKind kind) => _sheet!.getSprite(kind.row, kind.column);

  void _renderWhole() {
    final pulse = _pulsePosition;
    final count = _links.length;

    for (var i = 0; i < count; i++) {
      final link = _links[i];
      link
        ..opacity = 1
        ..position.setFrom(_restPositions[i])
        ..angle = _restAngles[i];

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
          break;
      }

      if (kind == ChainLinkKind.intact && pulse != null) {
        final along = listIndex + (i + 0.5) / count;
        if ((along - pulse).abs() <= chainPulseHalfWidth) {
          kind = ChainLinkKind.glowIntact;
        }
      }
      link.sprite = _sprite(kind);
    }
  }

  void _renderHalves() {
    for (final half in _halves!) {
      final fade = (1 - half.freeTime / chainRopeFadeTime).clamp(0.0, 1.0);
      final n = half.positions.length;
      for (var k = 0; k < n; k++) {
        final link = _links[half.indices[k]];
        final here = half.positions[k];
        // Along the rope, from the end towards the break.
        final towards = k + 1 < n
            ? half.positions[k + 1] - here
            : here - half.positions[k - 1 < 0 ? 0 : k - 1];
        link
          ..opacity = fade
          ..position.setFrom(here)
          ..angle = towards.length2 < 1e-9
              ? _restAngles[half.indices[k]]
              : math.atan2(towards.y, towards.x);
        // The last link is the one that snapped.
        link.sprite = _sprite(
          k == n - 1 ? ChainLinkKind.broken : ChainLinkKind.intact,
        );
      }
    }
  }
}

enum _End { near, far }

/// One loose half of a parted chain: its links (by index, ordered from the
/// end it hangs from towards the break) and their Verlet state.
class _RopeHalf {
  _RopeHalf({
    required this.indices,
    required this.positions,
    required this.pinCount,
    required this.end,
  }) : previous = [for (final p in positions) p.clone()];

  final List<int> indices;
  final List<Vector2> positions;
  final List<Vector2> previous;
  final int pinCount;
  final _End end;

  /// Seconds since nothing holds this half (it fades out falling).
  double freeTime = 0;
}

class _LinkPlacement {
  final Vector2 position;
  final double angle;

  const _LinkPlacement({required this.position, required this.angle});
}
