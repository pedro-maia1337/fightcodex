import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';

import '../linked_list_assets.dart';
import '../track/linear_track.dart';
import '../wagon/chain_segment.dart';
import '../wagon/vagao.dart';
import 'ambient_light.dart';

/// `rail-beam.png` (tools/linked_list/process_new_assets.py): a riveted
/// girder cut to 4 whole periods between its hanger clips, so it tiles.
const String railBeamAssetPath =
    '${linkedListAssetRoot}wagons/spritesheets/rail-beam.png';

/// 247 native px tall -> ~74px of beam.
const double railBeamRenderScale = 0.3;

/// Behind the wagons (0) and chains, in front of the dock (-4) so the beam
/// visibly runs into the locomotive.
const int fxPriorityOverheadRail = -3;

/// The rail the wagons hang from (Módulo 16).
///
/// The regenerated wagon frames carry two suspension chains that rise
/// ≈37px above the cart and then stop in mid-air — a loose end the
/// Módulo 13 doc already listed. A beam across the top of the arena, with
/// a hanger chain continuing each suspension chain up to it, closes that
/// and makes the track read as a track: the nodes hang from one structure.
///
/// Purely decorative and read-only with respect to the list: each hanger
/// follows its slot's wagon (shown while the wagon is solid, rattling
/// while it trembles, gone once it falls) and nothing here writes a slot.
class OverheadRail extends PositionComponent {
  OverheadRail({
    required this.track,
    required this.fromX,
    required this.toX,
    required this.bottomY,
  }) : super(priority: fxPriorityOverheadRail);

  final LinearTrack track;
  final double fromX;
  final double toX;
  final double bottomY;

  final Map<int, List<_Hanger>> _hangers = {};
  double _time = 0;

  @override
  Future<void> onLoad() async {
    final beam = await Flame.images.load(railBeamAssetPath);
    final tileW = beam.width * railBeamRenderScale;
    final tileH = beam.height * railBeamRenderScale;
    for (var x = fromX; x < toX; x += tileW) {
      final tile = SpriteComponent(
        sprite: Sprite(beam),
        position: Vector2(x, bottomY - tileH),
        size: Vector2(tileW, tileH),
      )..paint.filterQuality = FilterQuality.none;
      applyAmbientCoolTint(tile);
      await add(tile);
    }

    final sheet = await ChainLinkSheet.load();
    final link = sheet.getSprite(ChainLinkKind.intact.row, ChainLinkKind.intact.column);
    final suspensionTop = vagaoSuspensionTopHeight;
    for (final slot in track.slots) {
      final hangers = <_Hanger>[];
      for (final nativeOffset in vagaoSuspensionNativeOffsetsX) {
        final x = slot.x + nativeOffset * vagaoDisplayScale;
        final hanger = _Hanger(
          link: link,
          top: Vector2(x, bottomY - 6),
          bottom: Vector2(x, slot.y - suspensionTop + 4),
        );
        hangers.add(hanger);
        await add(hanger);
      }
      _hangers[slot.index] = hangers;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    if (!isLoaded) {
      return;
    }
    for (final slot in track.slots) {
      final vagao = slot.vagao;
      final visible = vagao != null && vagao.isSolid;
      final trembling = vagao?.state == VagaoState.tremor;
      // The cart swinging/dipping after the player lands on it: each
      // hanger pivots on the beam so its foot stays on the cart.
      final landing =
          vagao != null && visible ? vagao.landingOffset : Vector2.zero();
      for (final (i, hanger) in (_hangers[slot.index] ?? const <_Hanger>[]).indexed) {
        hanger.visible = visible;
        // O pé da corrente vai exatamente até o vagão deslocado: ângulo e
        // comprimento do pivô no trilho até lá (vale para o balanço do
        // pouso e para o pêndulo do puxão do RemoverNo).
        final footY = hanger.length + landing.y;
        hanger.sway = (trembling ? math.sin(_time * 36 + i * 2.1) * 0.06 : 0) -
            math.atan2(landing.x, footY);
        hanger.stretch =
            math.sqrt(landing.x * landing.x + footY * footY) / hanger.length;
      }
    }
  }
}

/// A vertical run of chain links from the beam down to a wagon's own
/// suspension chain.
class _Hanger extends PositionComponent {
  _Hanger({required Sprite link, required Vector2 top, required Vector2 bottom})
    : length = bottom.y - top.y,
      super(position: top) {
    final pitch = chainLinkWorldPitch;
    final count = math.max(1, (length / pitch).ceil());
    for (var i = 0; i < count; i++) {
      final piece = SpriteComponent(
        sprite: link,
        anchor: Anchor.center,
        position: Vector2(0, (i + 0.5) * length / count),
        angle: math.pi / 2,
        scale: Vector2.all(chainLinkRenderScale),
      );
      applyChainTint(piece);
      _links.add(piece);
    }
  }

  /// Beam-to-cart distance at rest, world px.
  final double length;

  final List<SpriteComponent> _links = [];
  bool visible = true;
  double sway = 0;
  double stretch = 1;

  @override
  Future<void> onLoad() async {
    await addAll(_links);
  }

  @override
  void update(double dt) {
    super.update(dt);
    angle = sway;
    scale.y = stretch;
    for (final piece in _links) {
      piece.opacity = visible ? 1 : 0;
    }
  }
}
