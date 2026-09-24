import 'dart:typed_data';
import 'dart:ui' as ui;

import 'map_data.dart';

const int kCollisionCell = 2;

const int kCollisionAlpha = 128;

class CollisionMap {
  CollisionMap._(this._chunks);

  final Map<int, Uint8List> _chunks;

  static const int _chunk = 64;

  static int _chunkKey(int chx, int chy) => (chx + 32768) * 65536 + (chy + 32768);

  static void _mark(Map<int, Uint8List> chunks, int cx, int cy) {
    final chx = cx >> 6;
    final chy = cy >> 6;
    final chunk = chunks.putIfAbsent(_chunkKey(chx, chy), () => Uint8List(_chunk * _chunk));
    chunk[(cy - chy * _chunk) * _chunk + (cx - chx * _chunk)] = 1;
  }

  bool _isSolid(int cx, int cy) {
    final chx = cx >> 6;
    final chy = cy >> 6;
    final chunk = _chunks[_chunkKey(chx, chy)];
    return chunk != null && chunk[(cy - chy * _chunk) * _chunk + (cx - chx * _chunk)] != 0;
  }

  static Future<CollisionMap> build(MapData data) async {
    final chunks = <int, Uint8List>{};
    final pixels = <String, _Pixels>{};

    for (final layer in data.layers) {
      if (layer.id == '1') continue;
      for (final bucket in layer.buckets.values) {
        for (final tile in bucket) {
          final ts = data.findTileset(tile.gid);
          final img = ts == null ? null : data.images[ts.image];
          if (ts == null || img == null) continue;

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
            }
          }
        }
      }
    }
    return CollisionMap._(chunks);
  }

  bool blocksRect(double left, double top, double right, double bottom) {
    final minCx = (left / kCollisionCell).floor();
    final maxCx = (right / kCollisionCell).floor();
    final minCy = (top / kCollisionCell).floor();
    final maxCy = (bottom / kCollisionCell).floor();
    for (var cx = minCx; cx <= maxCx; cx++) {
      for (var cy = minCy; cy <= maxCy; cy++) {
        if (_isSolid(cx, cy)) return true;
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
