import 'dart:ui';

import 'package:flame/components.dart';

import 'hub_game.dart';
import 'map_data.dart';

const double kFogFade = 26;

const double kFogMaxOpacity = 0.6;

class PlayableFogComponent extends Component with HasGameReference<HubGame> {
  PlayableFogComponent({required this.area, required double tileSize})
      : _allow = _paths(area, allow: true, tileSize: tileSize),
        _block = _paths(area, allow: false, tileSize: tileSize);

  final PlayableArea area;
  final List<Path> _allow;
  final List<Path> _block;

  final Paint _black = Paint()..color = const Color(0xFF000000).withValues(alpha: kFogMaxOpacity);

  final Paint _hole = Paint()..blendMode = BlendMode.dstOut;

  final Paint _halo = Paint()
    ..blendMode = BlendMode.dstOut
    ..style = PaintingStyle.stroke
    ..strokeWidth = kFogFade * 2
    ..strokeJoin = StrokeJoin.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, kFogFade / 2);

  static List<Path> _paths(PlayableArea area, {required bool allow, required double tileSize}) {
    return [
      for (final poly in area.polygons)
        if (poly.allow == allow && poly.points.length >= 3)
          Path()
            ..addPolygon([for (final p in poly.points) Offset(p.dx * tileSize, p.dy * tileSize)], true),
    ];
  }

  @override
  void render(Canvas canvas) {
    if (_allow.isEmpty) return;

    final view = game.camera.visibleWorldRect.inflate(kFogFade * 4);
    canvas.saveLayer(view, Paint());
    canvas.drawRect(view, _black);
    for (final path in _allow) {
      canvas.drawPath(path, _hole);
      canvas.drawPath(path, _halo);
    }
    canvas.restore();

    for (final path in _block) {
      canvas.drawPath(path, _black);
    }
  }
}
