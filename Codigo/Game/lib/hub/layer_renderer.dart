// Desenho de uma camada do mapa sem a grade entre os tiles.
//
// Desenhar cada tile de 32px separado, com câmera e zoom fracionários, deixa
// as bordas meio transparentes (o fundo aparece entre eles) e puxa pixels do
// tile vizinho no atlas. Aqui os tiles 32x32 de cada bloco de 16x16 são
// colados uma vez numa imagem só, pixel por pixel, e o jogo desenha o bloco
// inteiro. As imagens de prédio continuam soltas, por cima, na ordem do Tiled.

import 'dart:ui' as ui;

import 'map_data.dart';

/// Blocos guardados além dos visíveis antes de serem descartados.
const int kChunkKeepMargin = 2;

class LayerRenderer {
  LayerRenderer(this.data, this.layer) {
    final images = <TileEntry>[];
    final small = <TileEntry>[];
    for (final bucket in layer.buckets.values) {
      for (final tile in bucket) {
        final ts = data.findTileset(tile.gid);
        if (ts == null) continue;
        (ts.isSingleImage ? images : small).add(tile);
      }
    }
    int tiledOrder(TileEntry a, TileEntry b) => a.y != b.y ? a.y.compareTo(b.y) : a.x.compareTo(b.x);
    images.sort(tiledOrder);
    _images = images;

    // Tile pequeno que o Tiled desenha depois de um prédio e em cima dele
    // não pode ir para o bloco, que fica embaixo dos prédios.
    for (final tile in small) {
      final rect = data.tileRect(layer, tile)!;
      final inFront = images.any((img) => tiledOrder(img, tile) < 0 && data.tileRect(layer, img)!.overlaps(rect));
      if (inFront) {
        _front.add(tile);
      } else {
        _chunkTiles.putIfAbsent(_key((tile.x / _bs).floor(), (tile.y / _bs).floor()), () => []).add(tile);
      }
    }
    _front.sort(tiledOrder);
  }

  final MapData data;
  final LayerDef layer;

  static const int _bs = LayerDef.bucketSize;

  late final List<TileEntry> _images;
  final List<TileEntry> _front = [];
  final Map<int, List<TileEntry>> _chunkTiles = {};
  final Map<int, ui.Image> _chunks = {};

  final ui.Paint _chunkPaint = ui.Paint()
    ..filterQuality = ui.FilterQuality.medium
    ..isAntiAlias = false;
  final ui.Paint _imagePaint = ui.Paint()..filterQuality = ui.FilterQuality.medium;
  final ui.Paint _bakePaint = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  static int _key(int bx, int by) => (bx + 32768) * 65536 + (by + 32768);

  double get _chunkW => (_bs * data.tileWidth).toDouble();
  double get _chunkH => (_bs * data.tileHeight).toDouble();

  /// Desenha o que cai em [view], em pixels do mapa.
  void render(ui.Canvas canvas, ui.Rect view) {
    final minBx = ((view.left - layer.offsetx) / _chunkW).floor();
    final maxBx = ((view.right - layer.offsetx) / _chunkW).floor();
    final minBy = ((view.top - layer.offsety) / _chunkH).floor();
    final maxBy = ((view.bottom - layer.offsety) / _chunkH).floor();

    for (var by = minBy; by <= maxBy; by++) {
      for (var bx = minBx; bx <= maxBx; bx++) {
        final key = _key(bx, by);
        final tiles = _chunkTiles[key];
        if (tiles == null) continue;
        final image = _chunks[key] ??= _bake(bx, by, tiles);
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          ui.Rect.fromLTWH(bx * _chunkW + layer.offsetx, by * _chunkH + layer.offsety, _chunkW, _chunkH),
          _chunkPaint,
        );
      }
    }
    _evict(minBx - kChunkKeepMargin, maxBx + kChunkKeepMargin, minBy - kChunkKeepMargin, maxBy + kChunkKeepMargin);

    for (final tile in _images) {
      if (data.tileRect(layer, tile)!.overlaps(view)) data.drawTile(canvas, layer, tile, _imagePaint);
    }
    for (final tile in _front) {
      if (data.tileRect(layer, tile)!.overlaps(view)) data.drawTile(canvas, layer, tile, _imagePaint);
    }
  }

  ui.Image _bake(int bx, int by, List<TileEntry> tiles) {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    // Tira a origem do bloco e o deslocamento da camada: cada tile cai em
    // pixel inteiro e é copiado 1:1, sem filtro.
    canvas.translate(-(bx * _chunkW + layer.offsetx), -(by * _chunkH + layer.offsety));
    for (final tile in tiles) {
      data.drawTile(canvas, layer, tile, _bakePaint);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_chunkW.toInt(), _chunkH.toInt());
    picture.dispose();
    return image;
  }

  void _evict(int minBx, int maxBx, int minBy, int maxBy) {
    _chunks.removeWhere((key, image) {
      final bx = key ~/ 65536 - 32768;
      final by = key % 65536 - 32768;
      final keep = bx >= minBx && bx <= maxBx && by >= minBy && by <= maxBy;
      if (!keep) image.dispose();
      return !keep;
    });
  }

  void dispose() {
    for (final image in _chunks.values) {
      image.dispose();
    }
    _chunks.clear();
  }
}
