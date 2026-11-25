// Item de mini-missão em pixel art flutuando no campus ou nas internas para o jogador coletar.

import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/cache.dart' show Images;
import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../shared/audio/ui_sounds.dart';
import '../hub_game.dart';
import '../indoor/hub_buildings.dart';
import '../time/npc_schedule.dart';
import 'hub_quests.dart';

const double _kPickupRadius = 24;
const double _kSpriteSize = 18;

class IndoorTaskSpot {
  const IndoorTaskSpot({
    required this.quest,
    required this.position,
    required this.mapZone,
  });

  final HubQuest quest;
  final Vector2 position;
  final ui.Rect mapZone;
}

class QuestPickupComponent extends PositionComponent with HasGameReference<HubGame> {
  QuestPickupComponent() : super(priority: 15);

  static final Images _images = Images(prefix: '');

  String? _loadedPath;
  ui.Image? _image;
  final Map<String, ui.Image> _indoorImages = {};
  final Map<String, TextPainter> _indoorLabels = {};
  double _phase = 0;
  bool _visible = false;
  List<IndoorTaskSpot> _indoorTasks = const [];
  TextPainter? _labelPainter;

  Offset? get worldCenter {
    if (!_visible) return null;
    if (game.isIndoor) {
      if (_indoorTasks.isEmpty) return null;
      final first = _indoorTasks.first.position;
      return Offset(first.x, first.y);
    }
    return Offset(position.x, position.y);
  }

  void setIndoorTasks(List<IndoorTaskSpot> tasks) {
    _indoorTasks = List.unmodifiable(tasks);
    for (final spot in _indoorTasks) {
      _preloadIndoorAsset(spot.quest.itemIcon, spot.quest.itemName);
    }
    position.setZero();
    priority = kPlayerPriority + 10;
    _visible = _indoorTasks.isNotEmpty && !game.quests.hasItem;
  }

  void setIndoorPosition(Vector2? pos) {
    if (pos == null) {
      _indoorTasks = const [];
      _visible = false;
    }
  }

  void _preloadIndoorAsset(String iconPath, String itemName) {
    if (!_indoorImages.containsKey(iconPath)) {
      _images.load(iconPath).then((img) {
        _indoorImages[iconPath] = img;
      });
    }
    final upper = itemName.toUpperCase();
    _indoorLabels.putIfAbsent(
      upper,
      () => TextPainter(
        text: TextSpan(
          text: upper,
          style: const TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: 3.0,
            color: Color(0xFFFFD54F),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _phase += dt * 4.0;

    if (game.isIndoor) {
      if (priority != kPlayerPriority + 10) {
        priority = kPlayerPriority + 10;
      }
      position.setZero();
      _visible = !game.quests.hasItem && _indoorTasks.isNotEmpty;
      // Nas internas (.tmx), a coleta é feita clicando no botão ao se aproximar da task.
      return;
    }

    if (priority != 15) {
      priority = 15;
    }

    final active = game.quests.active;
    final placeName = (active != null && !game.quests.hasItem) ? active.pickupPlace : null;
    if (active == null || placeName == null) {
      _visible = false;
      return;
    }

    // Se o local de coleta possui interna (.tmx), o item fica lá dentro no objeto `type="task"`,
    // e não flutuando na rua do Hub externo.
    final isIndoorBuilding = kHubBuildings.any(
      (b) => b.label.toUpperCase() == placeName.toUpperCase(),
    );
    if (isIndoorBuilding) {
      _visible = false;
      return;
    }

    final data = game.mapData;
    if (data == null) {
      _visible = false;
      return;
    }

    if (!_visible || _loadedPath != active.itemIcon) {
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
    if (game.isIndoor) {
      for (final spot in _indoorTasks) {
        canvas.save();
        canvas.translate(spot.position.x, spot.position.y);
        _renderPickupAtOrigin(
          canvas,
          image: _indoorImages[spot.quest.itemIcon],
          label: _indoorLabels[spot.quest.itemName.toUpperCase()],
        );
        canvas.restore();
      }
      return;
    }
    _renderPickupAtOrigin(canvas, image: _image, label: _labelPainter);
  }

  static final TextPainter _exclamationPainter = TextPainter(
    text: const TextSpan(
      text: '!',
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: 5.5,
        color: Color(0xFFFFD54F),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  void _renderPickupAtOrigin(
    Canvas canvas, {
    required ui.Image? image,
    required TextPainter? label,
  }) {
    final pulse = (sin(_phase) + 1) / 2;
    final bob = sin(_phase) * 2.0;

    // Halo dourado pulsante na base do ponto da task.
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(0, 3),
        width: 18 + pulse * 5,
        height: 8 + pulse * 2.5,
      ),
      Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.38 + pulse * 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 3), width: 12, height: 5),
      Paint()..color = const Color(0x77000000),
    );

    if (!game.isIndoor && image != null) {
      final dst = Rect.fromCenter(
        center: Offset(0, -_kSpriteSize / 2 - 1 + bob * 0.5),
        width: _kSpriteSize,
        height: _kSpriteSize,
      );
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.none,
      );
    }

    // Marcador de exclamação ('!') centralizado no ponto do item para ficar sempre visível sobre mesas/bancadas.
    final exBottom = (!game.isIndoor && image != null ? -_kSpriteSize - 3.0 : -1.5) + bob;
    const exW = 11.0;
    const exH = 10.6;
    final exRect = Rect.fromLTWH(-exW / 2, exBottom - exH, exW, exH);
    final bgPaint = Paint()..color = const Color(0xF20A1736);
    final borderPaint = Paint()
      ..color = const Color(0xFFFFD54F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawRect(exRect, bgPaint);
    canvas.drawRect(exRect, borderPaint);

    final tail = Path()
      ..moveTo(-2.4, exBottom)
      ..lineTo(2.4, exBottom)
      ..lineTo(0, exBottom + 2.8)
      ..close();
    canvas.drawPath(tail, bgPaint);

    _exclamationPainter.paint(
      canvas,
      Offset(
        -exW / 2 + (exW - _exclamationPainter.width) / 2 + 0.3,
        exRect.top + (exH - _exclamationPainter.height) / 2 + 0.3,
      ),
    );

    if (label != null) {
      final box = Rect.fromCenter(
        center: Offset(0, exRect.top - 4.5),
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
