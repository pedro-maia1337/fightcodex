import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'indoor/hub_buildings.dart';
import 'map_data.dart';

const int kCollisionCell = 2;

const int kCollisionAlpha = 128;
const int _kBuildingDetectAlpha = 16;

class CollisionMap {
  CollisionMap._(this._chunks, this._buildingChunks, this._buildingBounds);

  final Map<int, Uint8List> _chunks;
  final Map<int, Uint8List> _buildingChunks;
  final Map<int, ui.Rect> _buildingBounds;

  static const int _chunk = 64;

  static int _chunkCoord(int c) => (c / _chunk).floor();

  static int _chunkKey(int chx, int chy) => (chx + 32768) * 65536 + (chy + 32768);

  static void _mark(Map<int, Uint8List> chunks, int cx, int cy, [int value = 1]) {
    final chx = _chunkCoord(cx);
    final chy = _chunkCoord(cy);
    final chunk = chunks.putIfAbsent(_chunkKey(chx, chy), () => Uint8List(_chunk * _chunk));
    chunk[(cy - chy * _chunk) * _chunk + (cx - chx * _chunk)] = value;
  }

  static void _markRect(Map<int, Uint8List> chunks, ui.Rect rect, int value) {
    final minCx = (rect.left / kCollisionCell).floor();
    final maxCx = ((rect.right - 1) / kCollisionCell).floor();
    final minCy = (rect.top / kCollisionCell).floor();
    final maxCy = ((rect.bottom - 1) / kCollisionCell).floor();
    for (var cy = minCy; cy <= maxCy; cy++) {
      for (var cx = minCx; cx <= maxCx; cx++) {
        _mark(chunks, cx, cy, value);
      }
    }
  }

  static Future<CollisionMap> build(MapData data) async {
    final chunks = <int, Uint8List>{};
    final buildingChunks = <int, Uint8List>{};
    final buildingBounds = <int, ui.Rect>{};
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

            double minBx = double.infinity;
            double minBy = double.infinity;
            double maxBx = double.negativeInfinity;
            double maxBy = double.negativeInfinity;

            final isEspo = building?.id == 'espo';
            final step = dstW * dstH > 4096 ? kCollisionCell : 1;
            for (var dv = 0; dv < dstH; dv += step) {
              final sy = srcY + dv * srcH ~/ dstH;
              for (var du = 0; du < dstW; du += step) {
                final sx = srcX + du * srcW ~/ dstW;
                final alpha = px.alphaAt(sx, sy);
                if (alpha < _kBuildingDetectAlpha) continue;
                final wx = worldX + du;
                final wy = worldY + dv;
                final cx = (wx / kCollisionCell).floor();
                final cy = (wy / kCollisionCell).floor();
                if (alpha >= kCollisionAlpha) {
                  _mark(chunks, cx, cy);
                }
                if (buildingId > 0 && !isEspo) {
                  _mark(buildingChunks, cx, cy, buildingId);
                  if (wx < minBx) minBx = wx;
                  if (wy < minBy) minBy = wy;
                  if (wx + step > maxBx) maxBx = wx + step;
                  if (wy + step > maxBy) maxBy = wy + step;
                }
              }
            }

            if (buildingId > 0) {
              if (isEspo) {
                // O Complexo Esportivo é uma imagem isométrica não-quadrangular;
                // restringe o acesso apenas à entrada conectada à rua (junto ao muro building).
                const espoStreetRect = ui.Rect.fromLTRB(5248, 2338, 5312, 2592);
                _markRect(buildingChunks, espoStreetRect, buildingId);
                buildingBounds[buildingId] = espoStreetRect;
              } else if (minBx <= maxBx && minBy <= maxBy) {
                final rect = ui.Rect.fromLTRB(minBx, minBy, maxBx, maxBy);
                final prev = buildingBounds[buildingId];
                buildingBounds[buildingId] = prev == null ? rect : prev.expandToInclude(rect);
              }
            }
          }
        }
      }
    }

    for (final rect in data.colliders) {
      _markRect(chunks, rect, 1);

      if (!data.isIndoor && buildingBounds.isNotEmpty) {
        // Associa colliders próprios do prédio (ex.: fachada frontal do DCE ou portão do Complexo)
        // ao buildingChunks do prédio correspondente para permitir entrada 360 graus.
        var bestId = 0;
        var bestDist = double.infinity;
        for (final entry in buildingBounds.entries) {
          if (kHubBuildings[entry.key - 1].id == 'espo') continue;
          final bRect = entry.value;
          if (!bRect.inflate(28).overlaps(rect)) continue;
          if (rect.width > bRect.width + 240 || rect.height > bRect.height + 240) {
            continue;
          }
          final d = _rectDistance(rect, bRect);
          final dCenter = (rect.center - bRect.center).distance;
          final score = d * 1000 + dCenter;
          if (score < bestDist) {
            bestDist = score;
            bestId = entry.key;
          }
        }
        if (bestId > 0) {
          _markRect(buildingChunks, rect, bestId);
          buildingBounds[bestId] = buildingBounds[bestId]!.expandToInclude(rect);
        }
      }
    }
    return CollisionMap._(chunks, buildingChunks, buildingBounds);
  }

  static double _rectDistance(ui.Rect a, ui.Rect b) {
    final dx = math.max(0.0, math.max(a.left - b.right, b.left - a.right));
    final dy = math.max(0.0, math.max(a.top - b.bottom, b.top - a.bottom));
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Retorna o [HubBuilding] cujo sprite ou perímetro 360° colide com o retângulo informado, ou null.
  HubBuilding? buildingTouchingRect(double left, double top, double right, double bottom) {
    final queryRect = ui.Rect.fromLTRB(left, top, right, bottom);
    final minCx = (left / kCollisionCell).floor();
    final maxCx = (right / kCollisionCell).floor();
    final minCy = (top / kCollisionCell).floor();
    final maxCy = (bottom / kCollisionCell).floor();
    Map<int, int>? counts;
    for (var chy = _chunkCoord(minCy); chy <= _chunkCoord(maxCy); chy++) {
      for (var chx = _chunkCoord(minCx); chx <= _chunkCoord(maxCx); chx++) {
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

    if (counts != null && counts.isNotEmpty) {
      var bestId = 0;
      var bestCount = -1;
      var bestCenterDist = double.infinity;
      final qCenter = queryRect.center;
      for (final entry in counts.entries) {
        final bBounds = _buildingBounds[entry.key];
        final centerDist = bBounds == null
            ? double.infinity
            : (qCenter - bBounds.center).distance;
        if (entry.value > bestCount ||
            (entry.value == bestCount && centerDist < bestCenterDist)) {
          bestCount = entry.value;
          bestCenterDist = centerDist;
          bestId = entry.key;
        }
      }
      if (bestId > 0) return kHubBuildings[bestId - 1];
    }

    // Fallback 360 graus pelo perímetro do prédio (cobre cantos diagonais ou recortes no sprite).
    var bestFallbackId = 0;
    var bestFallbackScore = double.infinity;
    final qCenter = queryRect.center;
    for (final entry in _buildingBounds.entries) {
      final bRect = entry.value;
      if (!bRect.overlaps(queryRect)) continue;
      final dEdge = _rectDistance(queryRect, bRect);
      final dCenter = (qCenter - bRect.center).distance;
      final score = dEdge * 1000 + dCenter;
      if (score < bestFallbackScore) {
        bestFallbackScore = score;
        bestFallbackId = entry.key;
      }
    }
    return bestFallbackId > 0 ? kHubBuildings[bestFallbackId - 1] : null;
  }

  bool blocksRect(double left, double top, double right, double bottom) {
    final minCx = (left / kCollisionCell).floor();
    final maxCx = (right / kCollisionCell).floor();
    final minCy = (top / kCollisionCell).floor();
    final maxCy = (bottom / kCollisionCell).floor();
    for (var chy = _chunkCoord(minCy); chy <= _chunkCoord(maxCy); chy++) {
      for (var chx = _chunkCoord(minCx); chx <= _chunkCoord(maxCx); chx++) {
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
