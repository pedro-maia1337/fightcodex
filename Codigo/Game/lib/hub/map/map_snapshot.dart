// Foto do hub vista de cima, desenhada uma vez no carregamento. O mapa e o
// minimapa só recortam e escalam esta imagem, em vez de redesenhar milhares
// de tiles a cada frame.

import 'dart:ui';

import '../hub_game.dart' show kMapScale;
import '../map_data.dart';

const double kSnapshotPixelsPerTile = 8;

const Color kSnapshotBackground = Color(0xFF0A1736);

const Color kSnapshotOutside = Color(0x99050B18);

class HubMapSnapshot {
  HubMapSnapshot._(this.image, this.worldBounds);

  final Image image;

  final Rect worldBounds;

  static Future<HubMapSnapshot> render(MapData data, Rect worldBounds) async {
    final tw = data.tileWidth.toDouble();
    final th = data.tileHeight.toDouble();
    final area = Rect.fromLTRB(
      worldBounds.left / kMapScale,
      worldBounds.top / kMapScale,
      worldBounds.right / kMapScale,
      worldBounds.bottom / kMapScale,
    );
    final scale = kSnapshotPixelsPerTile / tw;
    final width = (area.width * scale).ceil();
    final height = (area.height * scale).ceil();

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), Paint()..color = kSnapshotBackground);
    canvas.scale(scale);
    canvas.translate(-area.left, -area.top);

    // Sem antialias as bordas dos tiles encostam sem deixar fresta.
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = false;
    final layers = [
      ...data.layers.where((l) => l.id == '1'),
      ...data.layers.where((l) => l.id != '1'),
    ];
    for (final layer in layers) {
      for (final tile in _tilesIn(layer, area, tw, th)) {
        final rect = data.tileRect(layer, tile);
        if (rect != null && rect.overlaps(area)) data.drawTile(canvas, layer, tile, paint);
      }
    }

    final allowed = Path();
    for (final poly in data.playable.polygons) {
      if (!poly.allow || poly.points.length < 3) continue;
      allowed.addPolygon([for (final p in poly.points) Offset(p.dx * tw, p.dy * th)], true);
    }
    if (data.playable.isDefined) {
      final outside = Path.combine(PathOperation.difference, Path()..addRect(area), allowed);
      canvas.drawPath(outside, Paint()..color = kSnapshotOutside);
      canvas.drawPath(
        allowed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale
          ..color = const Color(0x66FFFFFF),
      );
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return HubMapSnapshot._(image, worldBounds);
  }

  static Iterable<TileEntry> _tilesIn(LayerDef layer, Rect area, double tw, double th) sync* {
    if (layer.id != '1') {
      for (final bucket in layer.buckets.values) {
        yield* bucket;
      }
      return;
    }
    const bs = LayerDef.bucketSize;
    final minBx = (area.left / tw / bs).floor() - 1;
    final maxBx = (area.right / tw / bs).floor() + 1;
    final minBy = (area.top / th / bs).floor() - 1;
    final maxBy = (area.bottom / th / bs).floor() + 1;
    for (var bx = minBx; bx <= maxBx; bx++) {
      for (var by = minBy; by <= maxBy; by++) {
        final bucket = layer.buckets['$bx,$by'];
        if (bucket != null) yield* bucket;
      }
    }
  }
}
