// Item de mini-missão em pixel art flutuando no campus para o jogador coletar.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../hub_game.dart';
import '../time/npc_schedule.dart';
import '../../shared/audio/ui_sounds.dart';

const double _kPickupRadius = 24;
const double _kSpriteSize = 18;

class QuestPickupComponent extends PositionComponent with HasGameReference<HubGame> {
  QuestPickupComponent() : super(priority: 15);

  static final Images _images = Images(prefix: '');

  String? _loadedPath;
  ui.Image? _image;
  double _phase = 0;
  bool _visible = false;
  Vector2? _indoorPosition;
  TextPainter? _labelPainter;

  Offset? get worldCenter => _visible ? Offset(position.x, position.y) : null;

  void setIndoorPosition(Vector2? pos) {
    _indoorPosition = pos?.clone();
    _visible = false;
  }

  @override
  void update(double dt) {
    super.update(dt);
    final active = game.quests.active;
    final placeName = (active != null && !game.quests.hasItem) ? active.pickupPlace : null;
    if (active == null || placeName == null) {
      _visible = false;
      return;
    }

    final data = game.mapData;
    if (data == null) {
      _visible = false;
      return;
    }

    if (!_visible || _loadedPath != active.itemIcon) {
      if (_indoorPosition != null && game.isIndoor) {
        position.setFrom(_indoorPosition!);
      } else {
        final place = placeNamed(placeName);
        if (place == null) {
          _visible = false;
          return;
        }
        final raw = Vector2(
          place.tileX * data.tileWidth * kMapScale,
          place.tileY * data.tileHeight * kMapScale,
        );
        position.setFrom(game.snapToReachable(raw));
      }
      _visible = true;
      _loadSprite(active.itemIcon);
      _labelPainter = TextPainter(
        text: TextSpan(
          text: active.itemName.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: 3.0,
            color: Color(0xFFFFD54F),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }

    _phase += dt * 4.0;

    if (!game.inputLocked) {
      final feet = game.playerFeet;
      final dist = (feet - Offset(position.x, position.y)).distance;
      if (dist <= _kPickupRadius) {
        UiSounds.instance.play(UiSound.confirm);
        game.collectQuestItem();
      }
    }
  }

  void _loadSprite(String path) {
    if (_loadedPath == path) return;
    _loadedPath = path;
    _image = null;
    _images.load(path).then((img) {
      if (_loadedPath == path) _image = img;
    });
  }

  @override
  void render(Canvas canvas) {
    if (!_visible) return;
    final pulse = (sin(_phase) + 1) / 2;
    final bob = sin(_phase) * 2.2;

    // Halo dourado pulsante no chão para destacar o item no campus.
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 2), width: 16 + pulse * 5, height: 7 + pulse * 2),
      Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.28 + pulse * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 2), width: 11, height: 4.5),
      Paint()..color = const Color(0x66000000),
    );

    final img = _image;
    if (img != null) {
      final dst = Rect.fromCenter(
        center: Offset(0, -_kSpriteSize / 2 - 2 + bob),
        width: _kSpriteSize,
        height: _kSpriteSize,
      );
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.none,
      );
    }

    final label = _labelPainter;
    if (label != null) {
      final box = Rect.fromCenter(
        center: Offset(0, -_kSpriteSize - 7 + bob),
        width: label.width + 5,
        height: label.height + 3,
      );
      canvas.drawRect(box, Paint()..color = const Color(0xD90A1736));
      canvas.drawRect(
        box,
        Paint()
          ..color = const Color(0xFFFFD54F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7,
      );
      label.paint(canvas, Offset(box.left + 2.5, box.top + 1.5));
    }
  }
}
