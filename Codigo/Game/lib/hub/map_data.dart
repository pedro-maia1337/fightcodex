import 'dart:convert';
import 'dart:ui' as ui;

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

  /// Retângulos de colisão desenhados no Tiled (`type="building"`), em pixels do mapa.
  final List<ui.Rect> colliders;

  /// Objeto `type="entrada"` do TMX interno (onde o jogador nasce e pode sair), em pixels do mapa.
  final ui.Rect? entrance;

  /// Objetos `type="task"` do TMX interno (não-físicos; onde o jogador coleta itens/tasks), em pixels do mapa.
  final List<ui.Rect> taskZones;

  /// Objetos `type="egg"` do TMX interno (não-físicos), em pixels do mapa.
  final List<ui.Rect> eggZones;

  /// Objetos `type="bank"` do TMX interno (não-físicos), em pixels do mapa.
  final List<ui.Rect> bankZones;

  /// Conjunto de tiles ocupados nas internas para impedir que o jogador saia pelo vazio além da porta.
  final Set<int> occupiedTiles;

  /// Tiles exclusivamente da camada de piso (`layer 1`) na interna.
  final Set<int> groundTiles;

  final Map<String, ui.Image> images = {};
  final List<String> failedImages = [];

  MapData({
    required this.tileWidth,
    required this.tileHeight,
    required this.tilesets,
    required this.layers,
    this.playable = PlayableArea.empty,
    this.colliders = const [],
    this.entrance,
    this.taskZones = const [],
    this.eggZones = const [],
    this.bankZones = const [],
    this.occupiedTiles = const {},
    this.groundTiles = const {},
  });

  static int _tileKey(int tx, int ty) => (tx + 32768) * 65536 + (ty + 32768);

  static (int, int) decodeTileKey(int key) => ((key ~/ 65536) - 32768, (key % 65536) - 32768);

  bool get isIndoor => occupiedTiles.isNotEmpty;

  /// Verifica se o retângulo dos pés (em pixels do mapa) está sobre o piso da interna ou na entrada.
  bool isIndoorFloor(ui.Rect mapFeet) {
    if (occupiedTiles.isEmpty) return true;
    final ent = entrance;
    if (ent != null && ent.inflate(8).overlaps(mapFeet)) return true;
    final tx = (mapFeet.center.dx / tileWidth).floor();
    final ty = (mapFeet.bottom / tileHeight).floor();
    return occupiedTiles.contains(_tileKey(tx, ty));
  }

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

  static Map<String, dynamic>? _cachedInternAtlas;

  /// Carrega diretamente um arquivo `.tmx` de interna (ex.: `assets/hub/Intern/Bib.tmx`).
  static Future<MapData> loadTmx(String tmxAssetPath, Images images) async {
    final xml = await rootBundle.loadString(tmxAssetPath);
    final atlasJson = _cachedInternAtlas ??=
        jsonDecode(await rootBundle.loadString('assets/hub/Intern/intern_atlas.json'))
            as Map<String, dynamic>;

    final remapBySource = <String, Map<String, dynamic>>{
      for (final entry in (atlasJson['remap'] as Map<String, dynamic>).entries)
        entry.key: entry.value as Map<String, dynamic>,
    };

    Map<String, String> parseAttrs(String raw) {
      final out = <String, String>{};
      final re = RegExp(r'(\w+)="([^"]*)"');
      for (final m in re.allMatches(raw)) {
        out[m.group(1)!] = m.group(2)!;
      }
      return out;
    }

    var tileWidth = 32;
    var tileHeight = 32;
    final mapMatch = RegExp(r'<map\b([^>]*)>').firstMatch(xml);
    if (mapMatch != null) {
      final attrs = parseAttrs(mapMatch.group(1)!);
      tileWidth = int.tryParse(attrs['tilewidth'] ?? '') ?? 32;
      tileHeight = int.tryParse(attrs['tileheight'] ?? '') ?? 32;
    }

    final tmxTilesets = <({int firstgid, String source})>[];
    for (final m in RegExp(r'<tileset\b([^>]*)/?>').allMatches(xml)) {
      final attrs = parseAttrs(m.group(1)!);
      final fg = int.tryParse(attrs['firstgid'] ?? '');
      final src = attrs['source'];
      if (fg != null && src != null) {
        tmxTilesets.add((firstgid: fg, source: src));
      }
    }
    tmxTilesets.sort((a, b) => b.firstgid.compareTo(a.firstgid));

    int? remapGid(int rawGid) {
      if (rawGid <= 0) return null;
      final cleanGid = rawGid & 0x0FFFFFFF;
      for (final ts in tmxTilesets) {
        if (cleanGid >= ts.firstgid) {
          final localId = cleanGid - ts.firstgid;
          final idx = remapBySource[ts.source]?['$localId'];
          if (idx is num) return idx.toInt() + 1;
          return null;
        }
      }
      return null;
    }

    final occupiedTiles = <int>{};
    final groundTiles = <int>{};
    final layers = <LayerDef>[];
    final layerRe = RegExp(r'<layer\b([^>]*)>([\s\S]*?)</layer>');
    final chunkRe = RegExp(r'<chunk\b([^>]*)>([\s\S]*?)</chunk>');
    var layerOrder = 1;

    for (final lm in layerRe.allMatches(xml)) {
      final lAttrs = parseAttrs(lm.group(1)!);
      final lBody = lm.group(2)!;
      final offsetx = double.tryParse(lAttrs['offsetx'] ?? '') ?? 0;
      final offsety = double.tryParse(lAttrs['offsety'] ?? '') ?? 0;
      final tiles = <TileEntry>[];

      for (final cm in chunkRe.allMatches(lBody)) {
        final cAttrs = parseAttrs(cm.group(1)!);
        final cx = int.tryParse(cAttrs['x'] ?? '') ?? 0;
        final cy = int.tryParse(cAttrs['y'] ?? '') ?? 0;
        final cw = int.tryParse(cAttrs['width'] ?? '') ?? 16;
        final parts = cm
            .group(2)!
            .split(RegExp(r'[,\s]+'))
            .where((s) => s.isNotEmpty)
            .toList();

        for (var i = 0; i < parts.length; i++) {
          final rawGid = int.tryParse(parts[i]) ?? 0;
          if (rawGid <= 0) continue;
          final tx = cx + (i % cw);
          final ty = cy + (i ~/ cw);
          final key = _tileKey(tx, ty);
          occupiedTiles.add(key);
          if (layerOrder == 1) groundTiles.add(key);
          final mapped = remapGid(rawGid);
          if (mapped != null) {
            tiles.add(TileEntry(tx, ty, mapped));
          }
        }
      }

      layers.add(
        LayerDef(
          id: '$layerOrder',
          name: lAttrs['name'] ?? 'Layer $layerOrder',
          offsetx: offsetx,
          offsety: offsety,
          tiles: tiles,
        ),
      );
      layerOrder++;
    }

    final colliders = <ui.Rect>[];
    final taskZones = <ui.Rect>[];
    final eggZones = <ui.Rect>[];
    final bankZones = <ui.Rect>[];
    ui.Rect? entrance;
    for (final om in RegExp(r'<object\b([^>]*)/?>').allMatches(xml)) {
      final oAttrs = parseAttrs(om.group(1)!);
      final x = double.tryParse(oAttrs['x'] ?? '');
      final y = double.tryParse(oAttrs['y'] ?? '');
      final w = double.tryParse(oAttrs['width'] ?? '');
      final h = double.tryParse(oAttrs['height'] ?? '');
      if (x == null || y == null || w == null || h == null || w <= 0 || h <= 0) {
        continue;
      }
      final rect = ui.Rect.fromLTWH(x, y, w, h);
      final type = (oAttrs['type'] ?? oAttrs['class'] ?? '').trim().toLowerCase();
      if (type == 'entrada') {
        entrance = rect;
      } else if (type == 'task') {
        taskZones.add(rect);
      } else if (type == 'egg') {
        eggZones.add(rect);
      } else if (type == 'bank') {
        bankZones.add(rect);
      } else if (type == 'building' || type.isEmpty) {
        colliders.add(rect);
      }
    }

    final atlasImage = atlasJson['image'] as String;
    final atlasTileset = TilesetDef(
      firstgid: 1,
      name: 'intern_atlas',
      tilewidth: atlasJson['tilewidth'] as int,
      tileheight: atlasJson['tileheight'] as int,
      columns: atlasJson['columns'] as int,
      image: atlasImage,
      imagewidth: atlasJson['imagewidth'] as int,
      imageheight: atlasJson['imageheight'] as int,
      tilecount: atlasJson['tilecount'] as int,
    );

    final data = MapData(
      tileWidth: tileWidth,
      tileHeight: tileHeight,
      tilesets: [atlasTileset],
      layers: layers,
      colliders: colliders,
      entrance: entrance,
      taskZones: taskZones,
      eggZones: eggZones,
      bankZones: bankZones,
      occupiedTiles: occupiedTiles,
      groundTiles: groundTiles,
    );

    try {
      data.images[atlasImage] = await images.load(atlasImage);
    } catch (e) {
      data.failedImages.add(atlasImage);
    }

    return data;
  }
}
