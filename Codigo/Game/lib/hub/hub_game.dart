import 'dart:math' show cos, pi, sin;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/sprite.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/material.dart' show EdgeInsets, Colors;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import '../shared/audio/ui_sounds.dart';
import '../shared/database/npc_repository.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/held_keys.dart';
import 'collision_map.dart';
import 'dialog/npc_dialog.dart';
import 'map_data.dart';
import 'npc_component.dart';
import 'playable_fog.dart';

const double kZoom = 2.5;

const double kMapScale = 0.3;
const double kPlayerSpeed = 80;
const double kPlayerW = 16;
const double kPlayerH = 16;
const double kFootW = 7;
const double kFootH = 4;
const double kStartTileX = 15;
const double kStartTileY = -9;
const int kPlayerPriority = 100;

const double kRenderRadiusWorld = 720;

const int kMapMinTileX = -121;
const int kMapMaxTileX = 277;
const int kMapMinTileY = -99;
const int kMapMaxTileY = 142;

class HubGame extends FlameGame with KeyboardEvents implements HeldKeysOwner {
  HubGame({this.onNextPhase, this.onDialogAction});

  final void Function()? onNextPhase;

  final void Function(DialogAction action)? onDialogAction;
  late final PlayerComponent player;
  late final JoystickComponent joystick;
  final Set<LogicalKeyboardKey> keysPressed = {};
  final List<NpcComponent> npcs = [];

  final ValueNotifier<NpcDialogController?> dialog = ValueNotifier(null);

  NpcComponent? _touching;

  MapData? mapData;
  CollisionMap? collision;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    images.prefix = 'assets/hub/';

    final npcsFuture = const NpcRepository().findAll();
    final data = await MapData.load('assets/hub/map_data.json', images);
    mapData = data;
    collision = await CollisionMap.build(data);

    if (data.failedImages.isNotEmpty) {
      print('AVISO: nao carregou ${data.failedImages.length} imagem(ns): ${data.failedImages}');
    }

    player = PlayerComponent()
      ..position = Vector2(
        kStartTileX * data.tileWidth * kMapScale - kPlayerW / 2,
        kStartTileY * data.tileHeight * kMapScale - kPlayerH,
      );

    final groundLayer = data.layers.firstWhere((l) => l.id == '1');
    world.add(TileLayerComponent(layer: groundLayer, mapData: data)..priority = 0);

    world.add(player..priority = kPlayerPriority);

    for (final npc in await npcsFuture) {
      final component = NpcComponent(npc);
      npcs.add(component);
      world.add(component);
    }

    var p = 2;
    for (final layer in data.layers.where((l) => l.id != '1')) {
      world.add(TileLayerComponent(layer: layer, mapData: data)..priority = p++);
    }

    world.add(
      PlayableFogComponent(area: data.playable, tileSize: data.tileWidth * kMapScale)..priority = 1000,
    );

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
  void update(double dt) {
    super.update(dt);
    dialog.value?.tick(dt);
    _checkNpcContact();
  }

  bool npcBlocks(Rect feet) => npcs.any((n) => n.isMounted && n.footRect.overlaps(feet));

  bool groundFree(Rect feet) {
    final data = mapData;
    if (data != null && data.playable.isDefined) {
      final inside = data.playable.isWalkable(
        feet.center.dx / kMapScale / data.tileWidth,
        feet.bottom / kMapScale / data.tileHeight,
      );
      if (!inside) return false;
    }
    final c = collision;
    if (c == null) return true;
    return !c.blocksRect(
      feet.left / kMapScale,
      feet.top / kMapScale,
      feet.right / kMapScale,
      feet.bottom / kMapScale,
    );
  }

  void _checkNpcContact() {
    if (!isLoaded) return;
    final feet = player.footRectAt(player.position);
    NpcComponent? touching;
    for (final npc in npcs) {
      if (npc.isMounted && npc.touchRect.overlaps(feet)) {
        touching = npc;
        break;
      }
    }
    if (touching != null && touching != _touching && dialog.value == null) {
      _openDialog(touching);
    }
    _touching = touching;
  }

  void _openDialog(NpcComponent npc) {
    final script = kNpcDialogs[npc.npc.nome];
    if (script == null) return;
    UiSounds.instance.play(UiSound.open);
    dialog.value = NpcDialogController(
      script,
      onChoose: (option) {
        dialog.value = null;
        onDialogAction?.call(option.action);
      },
    );
  }

  void closeDialog() {
    if (dialog.value == null) return;
    UiSounds.instance.play(UiSound.close);
    dialog.value = null;
  }

  static final Map<LogicalKeyboardKey, int> _optionKeys = {
    LogicalKeyboardKey.digit1: 0,
    LogicalKeyboardKey.digit2: 1,
    LogicalKeyboardKey.digit3: 2,
    LogicalKeyboardKey.digit4: 3,
    LogicalKeyboardKey.numpad1: 0,
    LogicalKeyboardKey.numpad2: 1,
    LogicalKeyboardKey.numpad3: 2,
    LogicalKeyboardKey.numpad4: 3,
  };

  KeyEventResult _dialogKey(NpcDialogController dialog, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down) closeDialog();
    } else if (settings.matches(GameAction.moveUp, key)) {
      dialog.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key)) {
      dialog.moveSelection(1);
    } else if (down &&
        (settings.matches(GameAction.interact, key) ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      dialog.confirm();
    } else if (down && _optionKeys.containsKey(key)) {
      dialog.confirm(_optionKeys[key]);
    }
    return KeyEventResult.handled;
  }

  @override
  void releaseHeldKeys() => keysPressed.clear();

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    final open = dialog.value;
    if (open != null) {
      this.keysPressed
        ..clear()
        ..addAll(keysPressed);
      return _dialogKey(open, event);
    }
    // O Esc sobe para a tela, que abre as configurações.
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent &&
        GameSettings.instance.matches(GameAction.interact, event.logicalKey) &&
        onNextPhase != null) {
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

enum Facing { up, upRight, right, downRight, down, downLeft, left, upLeft }

const String _kPlayerSheetDir = 'assetsPuc/player/walk/';
const double kPlayerFrameSize = 92;
const int kPlayerFrameCount = 8;
const double kPlayerStepTime = 0.09;
const double kPlayerDrawSize = 28;

const Map<Facing, String> _kFacingFiles = {
  Facing.up: 'up.png',
  Facing.upRight: 'up-right.png',
  Facing.right: 'right.png',
  Facing.downRight: 'down-right.png',
  Facing.down: 'down.png',
  Facing.downLeft: 'down-left.png',
  Facing.left: 'left.png',
  Facing.upLeft: 'up-left.png',
};

class PlayerComponent extends PositionComponent with HasGameReference<HubGame> {
  final Map<Facing, SpriteAnimationTicker> _animations = {};
  Facing _facing = Facing.down;
  bool _moving = false;
  bool _spawned = false;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  PlayerComponent() : super(size: Vector2(kPlayerW, kPlayerH), anchor: Anchor.topLeft);

  @override
  Future<void> onLoad() async {
    for (final entry in _kFacingFiles.entries) {
      try {
        final image = await game.images.load('$_kPlayerSheetDir${entry.value}');
        _animations[entry.key] = SpriteAnimation.fromFrameData(
          image,
          SpriteAnimationData.sequenced(
            amount: kPlayerFrameCount,
            stepTime: kPlayerStepTime,
            textureSize: Vector2.all(kPlayerFrameSize),
          ),
        ).createTicker();
      } catch (_) {}
    }
  }

  static Facing _facingFor(Vector2 dir, Facing current) {
    if (dir.x.abs() < 0.01 && dir.y.abs() < 0.01) return current;
    final x = dir.x.abs() < 0.3 ? 0 : dir.x.sign.toInt();
    final y = dir.y.abs() < 0.3 ? 0 : dir.y.sign.toInt();
    return switch ((x, y)) {
      (0, -1) => Facing.up,
      (1, -1) => Facing.upRight,
      (1, 0) => Facing.right,
      (1, 1) => Facing.downRight,
      (0, 1) => Facing.down,
      (-1, 1) => Facing.downLeft,
      (-1, 0) => Facing.left,
      (-1, -1) => Facing.upLeft,
      _ => current,
    };
  }

  @override
  void update(double dt) {
    super.update(dt);

    final dir = Vector2.zero();

    if (game.dialog.value == null) {
      if (game.joystick.direction != JoystickDirection.idle) {
        dir.setFrom(game.joystick.relativeDelta);
      }

      final keys = game.keysPressed;
      final bindings = GameSettings.instance;
      if (bindings.isPressed(GameAction.moveLeft, keys)) dir.x -= 1;
      if (bindings.isPressed(GameAction.moveRight, keys)) dir.x += 1;
      if (bindings.isPressed(GameAction.moveUp, keys)) dir.y -= 1;
      if (bindings.isPressed(GameAction.moveDown, keys)) dir.y += 1;
    }

    if (dir.length2 > 1) dir.normalize();

    _moving = dir.length2 > 0.0001;
    _facing = _facingFor(dir, _facing);

    final anim = _animations[_facing];
    if (anim != null) {
      if (_moving) {
        anim.update(dt);
      } else {
        anim.reset();
      }
    }

    if (!_spawned) {
      _spawned = true;
      snapToFree();
    }
    _move(dir * kPlayerSpeed * dt);
  }

  /// Aplica o deslocamento respeitando o limite jogavel 
  void _move(Vector2 step) {
    if (!isFree(position)) {
      position.setFrom(_clampToMap(position + step));
      return;
    }
    for (final d in [step, Vector2(step.x, 0), Vector2(0, step.y)]) {
      final next = _clampToMap(position + d);
      if (isFree(next)) {
        position.setFrom(next);
        return;
      }
    }
  }

  bool get _hasArea => game.mapData?.playable.isDefined ?? false;

  Vector2 _clampToMap(Vector2 p) {
    if (_hasArea) return p;
    final tw = game.mapData?.tileWidth ?? 32;
    final th = game.mapData?.tileHeight ?? 32;
    return Vector2(
      p.x.clamp(kMapMinTileX * tw * kMapScale, (kMapMaxTileX + 1) * tw * kMapScale - kPlayerW),
      p.y.clamp(kMapMinTileY * th * kMapScale, (kMapMaxTileY + 1) * th * kMapScale - kPlayerH),
    );
  }

  Rect footRectAt(Vector2 p) => Rect.fromLTWH(
        p.x + (kPlayerW - kFootW) / 2,
        p.y + kPlayerH - kFootH,
        kFootW,
        kFootH,
      );

  bool isFree(Vector2 p) {
    final feet = footRectAt(p);
    return !game.npcBlocks(feet) && game.groundFree(feet);
  }

  void snapToFree() {
    if (isFree(position)) return;
    final origin = position.clone();
    for (var r = 2.0; r <= 200; r += 2) {
      for (var i = 0; i < 16; i++) {
        final a = i * 2 * pi / 16;
        final p = origin + Vector2(cos(a), sin(a)) * r;
        if (isFree(p)) {
          position.setFrom(p);
          return;
        }
      }
    }
  }

  @override
  void render(Canvas canvas) {
    final sprite = _animations[_facing]?.getSprite();
    if (sprite != null) {
      sprite.render(
        canvas,
        position: Vector2(-(kPlayerDrawSize - kPlayerW) / 2, kPlayerH - kPlayerDrawSize + 4),
        size: Vector2.all(kPlayerDrawSize),
        overridePaint: _paint,
      );
    } else {
      canvas.drawRect(const Rect.fromLTWH(0, 0, kPlayerW, kPlayerH), Paint()..color = Colors.amber);
    }
  }
}

class TileLayerComponent extends PositionComponent with HasGameReference<HubGame> {
  final LayerDef layer;
  final MapData mapData;
  final Paint _paint = Paint()..filterQuality = FilterQuality.medium;

  TileLayerComponent({required this.layer, required this.mapData})
      : super(scale: Vector2.all(kMapScale));

  @override
  void render(Canvas canvas) {
    final tw = mapData.tileWidth;
    final th = mapData.tileHeight;

    final int minTx, maxTx, minTy, maxTy;
    if (layer.id == '1') {
      final view = game.camera.visibleWorldRect;
      minTx = (view.left / kMapScale / tw).floor() - 1;
      maxTx = (view.right / kMapScale / tw).ceil() + 1;
      minTy = (view.top / kMapScale / th).floor() - 1;
      maxTy = (view.bottom / kMapScale / th).ceil() + 1;
    } else {
      final playerTileX = (game.player.position.x / kMapScale / tw).floor();
      final playerTileY = (game.player.position.y / kMapScale / th).floor();
      final radius = (kRenderRadiusWorld / (tw * kMapScale)).ceil();
      minTx = playerTileX - radius;
      maxTx = playerTileX + radius;
      minTy = playerTileY - radius;
      maxTy = playerTileY + radius;
    }

    const bs = LayerDef.bucketSize;
    final minBx = (minTx / bs).floor();
    final maxBx = (maxTx / bs).floor();
    final minBy = (minTy / bs).floor();
    final maxBy = (maxTy / bs).floor();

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

    final srcW = ts.isSingleImage ? img.width.toDouble() : ts.tilewidth.toDouble();
    final srcH = ts.isSingleImage ? img.height.toDouble() : ts.tileheight.toDouble();

    final worldX = tile.x * mapData.tileWidth + layer.offsetx;
    final worldY = (tile.y * mapData.tileHeight) + mapData.tileHeight - ts.tileheight + layer.offsety;

    canvas.drawImageRect(
      img,
      Rect.fromLTWH(sx, sy, srcW, srcH),
      Rect.fromLTWH(worldX, worldY, ts.tilewidth.toDouble(), ts.tileheight.toDouble()),
      _paint,
    );
  }
}
