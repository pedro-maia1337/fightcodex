// Enquadra boss, jogador e impacto numa tomada ampla durante o golpe.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/player/player.dart';
import '../config/tree_layout_config.dart';
import '../fx/strike_route_data.dart';
import 'binary_tree_boss.dart';
import 'root_strike_config.dart';

class StrikeCameraFraming {
  StrikeCameraFraming({
    required this.boss,
    required this.player,
    required this.layout,
    required this.cameraDirector,
  });

  final BinaryTreeBoss boss;
  final Player player;
  final TreeLayoutConfig layout;
  final CameraDirector cameraDirector;

  void frame(StrikeRouteData route) {
    final base = cameraDirector.baseVisibleWorldSize;
    if (base == null) {
      return;
    }
    final top = boss.headY - rootStrikeFrameMarginTop;
    final bottom =
        math.max(player.position.y, route.impact.y) +
        rootStrikeFrameMarginBottom;
    final xs = [boss.position.x, player.position.x, route.impact.x];
    final left = xs.reduce(math.min) - rootStrikeFrameMarginSide;
    final right = xs.reduce(math.max) + rootStrikeFrameMarginSide;

    final usableHeight = base.y * (1 - 2 * cinematicLetterboxFraction);
    final widest = [
      rootStrikeMinZoom,
      base.x / layout.canvas.width,
      base.y / math.min(layout.canvas.height, rootStrikeMaxVisibleHeight),
    ].reduce(math.max);
    final zoom = math
        .min(usableHeight / (bottom - top), base.x / (right - left))
        .clamp(widest, 1.0);
    cameraDirector.frame(
      focus: Vector2((left + right) / 2, (top + bottom) / 2),
      zoom: zoom,
    );
  }
}
