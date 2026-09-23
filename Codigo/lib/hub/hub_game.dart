import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart' show EdgeInsets, Colors;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'map_data.dart';

const double kZoom = 2.5;
const double kPlayerSpeed = 140;
const double kPlayerW = 32;
const double kPlayerH = 32;
const int kStartTileX = 0;
const int kStartTileY = 0;
const int kRenderRadiusTiles = 45;

class HubGame extends FlameGame with KeyboardEvents {
  HubGame({this.onNextPhase});

  final void Function()? onNextPhase;
  late final PlayerComponent player;
  late final JoystickComponent joystick;
  final Set<LogicalKeyboardKey> keysPressed = {};

  MapData? mapData;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    images.prefix = 'assets/hub/';

    final data = await MapData.load('assets/hub/map_data.json', images);
    mapData = data;

    if (data.failedImages.isNotEmpty) {
      print('AVISO: nao carregou ${data.failedImages.length} imagem(ns): ${data.failedImages}');
    }

    player = PlayerComponent()
      ..position = Vector2(
        (kStartTileX * data.tileWidth).toDouble(),
        (kStartTileY * data.tileHeight).toDouble(),
      );

    final groundLayer = data.layers.firstWhere((l) => l.id == '1');
    world.add(TileLayerComponent(layer: groundLayer, mapData: data)..priority = 0);

    world.add(player..priority = 1);

    var p = 2;
    for (final layer in data.layers.where((l) => l.id != '1')) {
      world.add(TileLayerComponent(layer: layer, mapData: data)..priority = p++);
    }

    camera.viewfinder.zoom = kZoom;
    camera.follow(player);

    joystick = JoystickComponent(
      knob: CircleComponent(radius: 18, paint: Paint()..color = Colors.white.withOpacity(0.85)),
      background: CircleComponent(radius: 48, paint: Paint()..color = Colors.white.withOpacity(0.35)),
      margin: const EdgeInsets.only(left: 32, bottom: 32),
    );
    camera.viewport.add(joystick);
  }

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyE && onNextPhase != null) {
      this.keysPressed.clear();
      onNextPhase!();
      return KeyEventResult.handled;
    }
    this.keysPressed
      ..clear()
      ..addAll(keysPressed);
    return KeyEventResult.handled;
  }
}

class PlayerComponent extends PositionComponent with HasGameReference<HubGame> {
  Image? sprite;

  PlayerComponent() : super(size: Vector2(kPlayerW, kPlayerH), anchor: Anchor.topLeft);

  @override
  Future<void> onLoad() async {
    try {
      sprite = await game.images.load('assetsPuc/person.png');
    } catch (_) {
      sprite = null;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);

    final dir = Vector2.zero();

    if (game.joystick.direction != JoystickDirection.idle) {
      dir.setFrom(game.joystick.relativeDelta);
    }

    final keys = game.keysPressed;
    if (keys.contains(LogicalKeyboardKey.arrowLeft) || keys.contains(LogicalKeyboardKey.keyA)) dir.x -= 1;
    if (keys.contains(LogicalKeyboardKey.arrowRight) || keys.contains(LogicalKeyboardKey.keyD)) dir.x += 1;
    if (keys.contains(LogicalKeyboardKey.arrowUp) || keys.contains(LogicalKeyboardKey.keyW)) dir.y -= 1;
    if (keys.contains(LogicalKeyboardKey.arrowDown) || keys.contains(LogicalKeyboardKey.keyS)) dir.y += 1;

    if (dir.length2 > 1) dir.normalize();

    position += dir * kPlayerSpeed * dt;
  }

  @override
  void render(Canvas canvas) {
    if (sprite != null) {
      canvas.drawImageRect(
        sprite!,
        Rect.fromLTWH(0, 0, sprite!.width.toDouble(), sprite!.height.toDouble()),
        Rect.fromLTWH(0, 0, kPlayerW, kPlayerH),
        Paint(),
      );
    } else {
      canvas.drawRect(const Rect.fromLTWH(0, 0, kPlayerW, kPlayerH), Paint()..color = Colors.amber);
    }
  }
}

class TileLayerComponent extends PositionComponent with HasGameReference<HubGame> {
  final LayerDef layer;
  final MapData mapData;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  TileLayerComponent({required this.layer, required this.mapData});

  @override
  void render(Canvas canvas) {
    final tw = mapData.tileWidth;
    final th = mapData.tileHeight;

    final playerTileX = (game.player.position.x / tw).floor();
    final playerTileY = (game.player.position.y / th).floor();

    const bs = LayerDef.bucketSize;
    final minBx = ((playerTileX - kRenderRadiusTiles) / bs).floor();
    final maxBx = ((playerTileX + kRenderRadiusTiles) / bs).floor();
    final minBy = ((playerTileY - kRenderRadiusTiles) / bs).floor();
    final maxBy = ((playerTileY + kRenderRadiusTiles) / bs).floor();

    for (var bx = minBx; bx <= maxBx; bx++) {
      for (var by = minBy; by <= maxBy; by++) {
        final bucket = layer.buckets['$bx,$by'];
        if (bucket == null) continue;
        for (final tile in bucket) {
          _drawTile(canvas, tile);
        }
      }
    }
  }

  void _drawTile(Canvas canvas, TileEntry tile) {
    final ts = mapData.findTileset(tile.gid);
    if (ts == null) return;
    final img = mapData.images[ts.image];
    if (img == null) return;

    final localId = tile.gid - ts.firstgid;
    final col = localId % ts.columns;
    final row = localId ~/ ts.columns;
    final sx = (col * ts.tilewidth).toDouble();
    final sy = (row * ts.tileheight).toDouble();

    final worldX = tile.x * mapData.tileWidth + layer.offsetx;
    final worldY = (tile.y * mapData.tileHeight) + mapData.tileHeight - ts.tileheight + layer.offsety;

    canvas.drawImageRect(
      img,
      Rect.fromLTWH(sx, sy, ts.tilewidth.toDouble(), ts.tileheight.toDouble()),
      Rect.fromLTWH(worldX, worldY, ts.tilewidth.toDouble(), ts.tileheight.toDouble()),
      _paint,
    );
  }
}
