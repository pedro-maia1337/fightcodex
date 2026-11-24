import 'dart:typed_data';
import 'dart:ui' as ui;

import 'indoor/hub_buildings.dart';
import 'map_data.dart';

const int kCollisionCell = 2;

const int kCollisionAlpha = 128;

class CollisionMap {
  CollisionMap._(this._chunks, this._buildingChunks);

  final Map<int, Uint8List> _chunks;
  final Map<int, Uint8List> _buildingChunks;

  static const int _chunk = 64;

  static int _chunkKey(int chx, int chy) => (chx + 32768) * 65536 + (chy + 32768);

  static void _mark(Map<int, Uint8List> chunks, int cx, int cy, [int value = 1]) {
    final chx = cx >> 6;
    final chy = cy >> 6;
    final chunk = chunks.putIfAbsent(_chunkKey(chx, chy), () => Uint8List(_chunk * _chunk));
    chunk[(cy - chy * _chunk) * _chunk + (cx - chx * _chunk)] = value;
  }

  static Future<CollisionMap> build(MapData data) async {
    final chunks = <int, Uint8List>{};
    final buildingChunks = <int, Uint8List>{};
    final pixels = <String, _Pixels>{};

    if (!data.isIndoor) {
      for (final layer in data.layers) {
        if (layer.id == '1') continue;
        for (final bucket in layer.buckets.values) {
          for (final tile in bucket) {
            final ts = data.findTileset(tile.gid);
            final img = ts == null ? null : data.images[ts.image];
            if (ts == null || img == null) continue;

            final building = kHubBuildingsByTileset[ts.name];
            final buildingId = building == null ? 0 : kHubBuildings.indexOf(building) + 1;

            final px = pixels[ts.image] ??= await _Pixels.read(img);

            final local = tile.gid - ts.firstgid;
            final int srcX, srcY, srcW, srcH;
            if (ts.isSingleImage) {
              srcX = 0;
              srcY = 0;
              srcW = img.width;
              srcH = img.height;
            } else {
              srcX = (local % ts.columns) * ts.tilewidth;
              srcY = (local ~/ ts.columns) * ts.tileheight;
              srcW = ts.tilewidth;
              srcH = ts.tileheight;
            }

            final dstW = ts.tilewidth;
            final dstH = ts.tileheight;
            final worldX = tile.x * data.tileWidth + layer.offsetx;
            final worldY = tile.y * data.tileHeight + data.tileHeight - dstH + layer.offsety;

            final step = dstW * dstH > 4096 ? kCollisionCell : 1;
            for (var dv = 0; dv < dstH; dv += step) {
              final sy = srcY + dv * srcH ~/ dstH;
              for (var du = 0; du < dstW; du += step) {
                final sx = srcX + du * srcW ~/ dstW;
                if (px.alphaAt(sx, sy) < kCollisionAlpha) continue;
                final cx = ((worldX + du) / kCollisionCell).floor();
                final cy = ((worldY + dv) / kCollisionCell).floor();
                _mark(chunks, cx, cy);
                if (buildingId > 0) {
                  _mark(buildingChunks, cx, cy, buildingId);
                }
              }
            }
          }
        }
      }
    }

    for (final rect in data.colliders) {
      final minCx = (rect.left / kCollisionCell).floor();
      final maxCx = ((rect.right - 1) / kCollisionCell).floor();
      final minCy = (rect.top / kCollisionCell).floor();
      final maxCy = ((rect.bottom - 1) / kCollisionCell).floor();
      for (var cy = minCy; cy <= maxCy; cy++) {
        for (var cx = minCx; cx <= maxCx; cx++) {
          _mark(chunks, cx, cy);
        }
      }
    }
    return CollisionMap._(chunks, buildingChunks);
  }

  /// Retorna o [HubBuilding] cujo sprite colide com o retângulo informado, ou null.
  HubBuilding? buildingTouchingRect(double left, double top, double right, double bottom) {
    final minCx = (left / kCollisionCell).floor();
    final maxCx = (right / kCollisionCell).floor();
    final minCy = (top / kCollisionCell).floor();
    final maxCy = (bottom / kCollisionCell).floor();
    Map<int, int>? counts;
    for (var chy = minCy >> 6; chy <= maxCy >> 6; chy++) {
      for (var chx = minCx >> 6; chx <= maxCx >> 6; chx++) {
        final chunk = _buildingChunks[_chunkKey(chx, chy)];
        if (chunk == null) continue;
        final x0 = (minCx - chx * _chunk).clamp(0, _chunk - 1);
        final x1 = (maxCx - chx * _chunk).clamp(0, _chunk - 1);
        final y0 = (minCy - chy * _chunk).clamp(0, _chunk - 1);
        final y1 = (maxCy - chy * _chunk).clamp(0, _chunk - 1);
        for (var y = y0; y <= y1; y++) {
          final row = y * _chunk;
          for (var x = x0; x <= x1; x++) {
            final id = chunk[row + x];
            if (id > 0 && id <= kHubBuildings.length) {
              counts ??= <int, int>{};
              counts[id] = (counts[id] ?? 0) + 1;
            }
          }
        }
      }
    }
    if (counts == null) return null;
    var bestId = 0;
    var bestCount = -1;
    for (final entry in counts.entries) {
      if (entry.value > bestCount) {
        bestCount = entry.value;
        bestId = entry.key;
      }
    }
    return bestId > 0 ? kHubBuildings[bestId - 1] : null;
  }

  bool blocksRect(double left, double top, double right, double bottom) {
    final minCx = (left / kCollisionCell).floor();
    final maxCx = (right / kCollisionCell).floor();
    final minCy = (top / kCollisionCell).floor();
    final maxCy = (bottom / kCollisionCell).floor();
    // Busca cada chunk uma vez só: o grafo de navegação chama isto centenas
    // de milhares de vezes no carregamento.
    for (var chy = minCy >> 6; chy <= maxCy >> 6; chy++) {
      for (var chx = minCx >> 6; chx <= maxCx >> 6; chx++) {
        final chunk = _chunks[_chunkKey(chx, chy)];
        if (chunk == null) continue;
        final x0 = (minCx - chx * _chunk).clamp(0, _chunk - 1);
        final x1 = (maxCx - chx * _chunk).clamp(0, _chunk - 1);
        final y0 = (minCy - chy * _chunk).clamp(0, _chunk - 1);
        final y1 = (maxCy - chy * _chunk).clamp(0, _chunk - 1);
        for (var y = y0; y <= y1; y++) {
          final row = y * _chunk;
          for (var x = x0; x <= x1; x++) {
            if (chunk[row + x] != 0) return true;
          }
        }
      }
    }
    return false;
  }
}

class _Pixels {
  _Pixels(this._bytes, this._width);

  final Uint8List _bytes;
  final int _width;

  static Future<_Pixels> read(ui.Image img) async {
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    return _Pixels(bd!.buffer.asUint8List(), img.width);
  }

  int alphaAt(int x, int y) => _bytes[(y * _width + x) * 4 + 3];
}
