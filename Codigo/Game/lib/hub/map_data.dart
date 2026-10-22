import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flame/cache.dart' show Images;
import 'package:flutter/services.dart' show rootBundle;

class TilesetDef {
  final int firstgid;
  final String name;
  final int tilewidth;
  final int tileheight;
  final int columns;
  final String image;

  final int imagewidth;
  final int imageheight;
  final int tilecount;

  bool get isSingleImage => tilecount == 1 && columns == 1;

  TilesetDef({
    required this.firstgid,
    required this.name,
    required this.tilewidth,
    required this.tileheight,
    required this.columns,
    required this.image,
    required this.imagewidth,
    required this.imageheight,
    required this.tilecount,
  });

  factory TilesetDef.fromJson(Map<String, dynamic> j) => TilesetDef(
        firstgid: j['firstgid'] as int,
        name: j['name'] as String,
        tilewidth: j['tilewidth'] as int,
        tileheight: j['tileheight'] as int,
        columns: j['columns'] as int,
        image: j['image'] as String,
        imagewidth: j['imagewidth'] as int,
        imageheight: j['imageheight'] as int,
        tilecount: j['tilecount'] as int,
      );
}

class TileEntry {
  final int x;
  final int y;
  final int gid;
  const TileEntry(this.x, this.y, this.gid);
}

class LayerDef {
  static const int bucketSize = 16;

  final String id;
  final String name;
  final double offsetx;
  final double offsety;
  final Map<String, List<TileEntry>> buckets = {};

  LayerDef({
    required this.id,
    required this.name,
    required this.offsetx,
    required this.offsety,
    required List<TileEntry> tiles,
  }) {
    for (final t in tiles) {
      final bx = (t.x / bucketSize).floor();
      final by = (t.y / bucketSize).floor();
      buckets.putIfAbsent('$bx,$by', () => []).add(t);
    }
  }

  factory LayerDef.fromJson(Map<String, dynamic> j) {
    final rawTiles = j['tiles'] as List;
    final tiles = rawTiles
        .map((t) => TileEntry((t[0] as num).toInt(), (t[1] as num).toInt(), (t[2] as num).toInt()))
        .toList();
    return LayerDef(
      id: j['id'] as String,
      name: j['name'] as String,
      offsetx: (j['offsetx'] as num).toDouble(),
      offsety: (j['offsety'] as num).toDouble(),
      tiles: tiles,
    );
  }
}

/// Poligono do limite jogavel
class PlayablePolygon {
  final bool allow;
  final List<ui.Offset> points;

  const PlayablePolygon({required this.allow, required this.points});

  factory PlayablePolygon.fromJson(Map<String, dynamic> j) => PlayablePolygon(
        allow: j['mode'] != 'block',
        points: (j['points'] as List)
            .map((p) => ui.Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()))
            .toList(),
      );

  bool contains(double x, double y) {
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final a = points[i];
      final b = points[j];
      if ((a.dy > y) != (b.dy > y) && x < (b.dx - a.dx) * (y - a.dy) / (b.dy - a.dy) + a.dx) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// Onde o jogador pode andar
class PlayableArea {
  final List<PlayablePolygon> polygons;

  const PlayableArea(this.polygons);

  static const empty = PlayableArea([]);

  bool get isDefined => polygons.any((p) => p.allow && p.points.length >= 3);

  /// Retângulo que envolve os polígonos liberados, em tiles.
  ui.Rect get bounds {
    var left = double.infinity, top = double.infinity;
    var right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final poly in polygons) {
      if (!poly.allow || poly.points.length < 3) continue;
      for (final p in poly.points) {
        if (p.dx < left) left = p.dx;
        if (p.dx > right) right = p.dx;
        if (p.dy < top) top = p.dy;
        if (p.dy > bottom) bottom = p.dy;
      }
    }
    return isDefined ? ui.Rect.fromLTRB(left, top, right, bottom) : ui.Rect.zero;
  }

  /// [x], [y] em unidades de tile.
  bool isWalkable(double x, double y) {
    if (polygons.any((p) => !p.allow && p.points.length >= 3 && p.contains(x, y))) return false;
    return polygons.any((p) => p.allow && p.points.length >= 3 && p.contains(x, y));
  }
}

class MapData {
  final int tileWidth;
  final int tileHeight;
  final List<TilesetDef> tilesets;
  final List<LayerDef> layers;
  final PlayableArea playable;

  /// Retângulos de colisão desenhados no Tiled, em pixels do mapa.
  final List<ui.Rect> colliders;
  final Map<String, ui.Image> images = {};
  final List<String> failedImages = [];

  MapData({
    required this.tileWidth,
    required this.tileHeight,
    required this.tilesets,
    required this.layers,
    this.playable = PlayableArea.empty,
    this.colliders = const [],
  });

  TilesetDef? findTileset(int gid) {
    for (final t in tilesets) {
      if (gid >= t.firstgid) return t;
    }
    return null;
  }

  /// Onde o tile fica, em pixels do mapa (antes do kMapScale).
  ui.Rect? tileRect(LayerDef layer, TileEntry tile) {
    final ts = findTileset(tile.gid);
    if (ts == null) return null;
    return ui.Rect.fromLTWH(
      tile.x * tileWidth + layer.offsetx,
      tile.y * tileHeight + tileHeight - ts.tileheight + layer.offsety,
      ts.tilewidth.toDouble(),
      ts.tileheight.toDouble(),
    );
  }

  /// Desenha um tile em pixels do mapa.
  void drawTile(ui.Canvas canvas, LayerDef layer, TileEntry tile, ui.Paint paint) {
    final ts = findTileset(tile.gid);
    if (ts == null) return;
    final img = images[ts.image];
    if (img == null) return;

    final localId = tile.gid - ts.firstgid;
    final col = localId % ts.columns;
    final row = localId ~/ ts.columns;
    final sx = (col * ts.tilewidth).toDouble();
    final sy = (row * ts.tileheight).toDouble();

    final srcW = ts.isSingleImage ? img.width.toDouble() : ts.tilewidth.toDouble();
    final srcH = ts.isSingleImage ? img.height.toDouble() : ts.tileheight.toDouble();

    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(sx, sy, srcW, srcH),
      tileRect(layer, tile)!,
      paint,
    );
  }

  static Future<MapData> load(String jsonAssetPath, Images images) async {
    final raw = await rootBundle.loadString(jsonAssetPath);
    final j = jsonDecode(raw) as Map<String, dynamic>;

    final tilesets = (j['tilesets'] as List)
        .map((e) => TilesetDef.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => b.firstgid.compareTo(a.firstgid));

    final layers = (j['layers'] as List)
        .map((e) => LayerDef.fromJson(e as Map<String, dynamic>))
        .toList();

    final playableJson = j['playable'] as Map<String, dynamic>?;
    final playable = PlayableArea(
      ((playableJson?['polygons'] as List?) ?? const [])
          .map((e) => PlayablePolygon.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

    final colliders = ((j['colliders'] as List?) ?? const [])
        .map((r) => ui.Rect.fromLTWH(
              (r[0] as num).toDouble(),
              (r[1] as num).toDouble(),
              (r[2] as num).toDouble(),
              (r[3] as num).toDouble(),
            ))
        .toList();

    final mapJson = j['map'] as Map<String, dynamic>;
    final data = MapData(
      tileWidth: mapJson['tilewidth'] as int,
      tileHeight: mapJson['tileheight'] as int,
      tilesets: tilesets,
      layers: layers,
      playable: playable,
      colliders: colliders,
    );

    final paths = tilesets.map((t) => t.image).toSet();
    for (final p in paths) {
      try {
        data.images[p] = await images.load(p);
      } catch (e) {
        data.failedImages.add(p);
      }
    }
    return data;
  }
}
