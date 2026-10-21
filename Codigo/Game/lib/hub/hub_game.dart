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
import '../shared/database/quiz_repository.dart';
import '../shared/settings/game_settings.dart';
import '../shared/settings/held_keys.dart';
import 'collision_map.dart';
import 'dialog/npc_dialog.dart';
import 'lesson/lesson_controller.dart';
import 'lesson/lessons.dart';
import 'map/hub_map.dart';
import 'map/hub_navigator.dart';
import 'map/route_trail.dart';
import 'map_data.dart';
import 'npc_component.dart';
import 'playable_fog.dart';
import 'quiz/quiz_controller.dart';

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

  /// Aula aberta com um professor.
  final ValueNotifier<LessonController?> lesson = ValueNotifier(null);

  /// Prova aberta com um professor.
  final ValueNotifier<QuizController?> quiz = ValueNotifier(null);

  bool _quizLoading = false;

  final ValueNotifier<HubMap?> hubMap = ValueNotifier(null);

  final ValueNotifier<HubMapController?> mapView = ValueNotifier(null);

  /// Mural de conquistas aberto.
  final ValueNotifier<bool> achievementsOpen = ValueNotifier(false);

  /// Tempo de jogo em segundos. O mapa e o minimapa redesenham quando muda.
  final ValueNotifier<double> clock = ValueNotifier(0);

  NpcComponent? _touching;

  MapData? mapData;
  CollisionMap? collision;

  /// Diálogo, aula, prova, mapa ou mural aberto: o jogador não anda.
  bool get inputLocked =>
      dialog.value != null ||
      lesson.value != null ||
      quiz.value != null ||
      _quizLoading ||
      mapView.value != null ||
      achievementsOpen.value;

  /// Centro dos pés do jogador, o ponto que a rota usa.
  Offset get playerFeet => Offset(
        player.position.x + kPlayerW / 2,
        player.position.y + kPlayerH - kFootH / 2,
      );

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

    final map = await HubMap.build(this, onArrive: (_) => UiSounds.instance.play(UiSound.confirm));
    world.add(RouteTrailComponent(map.navigator)..priority = 1);
    hubMap.value = map;
  }

  @override
  void update(double dt) {
    super.update(dt);
    clock.value += dt;
    dialog.value?.tick(dt);
    lesson.value?.tick(dt);
    quiz.value?.tick(dt);
    hubMap.value?.navigator.update(dt, playerFeet);
    _checkNpcContact();
  }

  void openMap() {
    final map = hubMap.value;
    if (map == null || inputLocked || paused) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    mapView.value = HubMapController(map, playerFeet, onPick: _goTo);
  }

  void closeMap() {
    if (mapView.value == null) return;
    UiSounds.instance.play(UiSound.close);
    mapView.value = null;
  }

  void openAchievements() {
    if (inputLocked || paused) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    achievementsOpen.value = true;
  }

  void closeAchievements() {
    if (!achievementsOpen.value) return;
    UiSounds.instance.play(UiSound.close);
    achievementsOpen.value = false;
  }

  void clearRoute() {
    final nav = hubMap.value?.navigator;
    if (nav == null || !nav.active) return;
    UiSounds.instance.play(UiSound.select);
    nav.clear();
  }

  void _goTo(NavDestination destination) {
    hubMap.value?.navigator.navigateTo(destination, playerFeet);
    UiSounds.instance.play(UiSound.confirm);
    mapView.value = null;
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
    if (touching != null && touching != _touching && !inputLocked) {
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
        switch (option.action) {
          case DialogAction.learn:
            openLesson(npc.npc);
          case DialogAction.quiz:
            openQuiz(npc.npc);
          default:
            onDialogAction?.call(option.action);
        }
      },
    );
  }

  void openLesson(Npc npc) {
    final script = kNpcDialogs[npc.nome];
    final content = kLessons[npc.nome];
    if (script == null || content == null) return;
    keysPressed.clear();
    UiSounds.instance.play(UiSound.open);
    lesson.value = LessonController(
      content,
      script,
      onFinish: (end) {
        lesson.value = null;
        if (end == LessonEnd.quiz) openQuiz(npc);
      },
    );
  }

  void closeLesson() {
    if (lesson.value == null) return;
    UiSounds.instance.play(UiSound.close);
    lesson.value = null;
  }

  Future<void> openQuiz(Npc npc) async {
    final script = kNpcDialogs[npc.nome];
    if (script == null || _quizLoading || quiz.value != null) return;
    keysPressed.clear();
    _quizLoading = true;
    try {
      const repository = QuizRepository();
      final data = await repository.findByNpc(npc.id);
      if (data == null || data.perguntas.isEmpty) {
        UiSounds.instance.play(UiSound.error);
        return;
      }
      final previous = await repository.lastScore(data.id);
      final student = await const PerfilRepository().nome();
      UiSounds.instance.play(UiSound.open);
      quiz.value = QuizController(
        data,
        teacher: script,
        student: student ?? 'Jogador',
        previousScore: previous,
        onGraded: (answers) => repository.saveAnswers(data, answers),
        onExit: () => quiz.value = null,
      );
    } finally {
      _quizLoading = false;
    }
  }

  void closeQuiz() {
    if (quiz.value == null) return;
    UiSounds.instance.play(UiSound.close);
    quiz.value = null;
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

  static bool _isConfirm(LogicalKeyboardKey key) =>
      GameSettings.instance.matches(GameAction.interact, key) ||
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.space;

  KeyEventResult _lessonKey(LessonController lesson, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down) closeLesson();
    } else if (settings.matches(GameAction.moveUp, key)) {
      lesson.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key)) {
      lesson.moveSelection(1);
    } else if (down && settings.matches(GameAction.moveLeft, key)) {
      lesson.back();
    } else if (down && settings.matches(GameAction.moveRight, key)) {
      lesson.next();
    } else if (down && _isConfirm(key)) {
      lesson.advance();
    } else if (down && _optionKeys.containsKey(key)) {
      lesson.choose(_optionKeys[key]!);
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _quizKey(QuizController quiz, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape) {
      if (down && !quiz.cancel()) closeQuiz();
    } else if (settings.matches(GameAction.moveUp, key)) {
      quiz.up();
    } else if (settings.matches(GameAction.moveDown, key)) {
      quiz.down();
    } else if (settings.matches(GameAction.moveLeft, key)) {
      quiz.left();
    } else if (settings.matches(GameAction.moveRight, key)) {
      quiz.right();
    } else if (down && _isConfirm(key)) {
      quiz.interact();
    } else if (down && _optionKeys.containsKey(key)) {
      quiz.mark(_optionKeys[key]!);
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _mapKey(HubMapController map, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final key = event.logicalKey;
    final settings = GameSettings.instance;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.escape || settings.matches(GameAction.map, key)) {
      if (down) closeMap();
    } else if (settings.matches(GameAction.moveUp, key) || settings.matches(GameAction.moveLeft, key)) {
      map.moveSelection(-1);
    } else if (settings.matches(GameAction.moveDown, key) || settings.matches(GameAction.moveRight, key)) {
      map.moveSelection(1);
    } else if (down &&
        (settings.matches(GameAction.interact, key) ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      map.confirm();
    } else if (down && (key == LogicalKeyboardKey.backspace || key == LogicalKeyboardKey.delete)) {
      clearRoute();
    }
    return KeyEventResult.handled;
  }

  @override
  void releaseHeldKeys() => keysPressed.clear();

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    final openQuiz = quiz.value;
    if (openQuiz != null) {
      this.keysPressed.clear();
      return _quizKey(openQuiz, event);
    }
    final openLesson = lesson.value;
    if (openLesson != null) {
      this.keysPressed.clear();
      return _lessonKey(openLesson, event);
    }
    if (_quizLoading) {
      this.keysPressed.clear();
      return KeyEventResult.handled;
    }
    final open = dialog.value;
    if (open != null) {
      this.keysPressed
        ..clear()
        ..addAll(keysPressed);
      return _dialogKey(open, event);
    }
    final map = mapView.value;
    if (map != null) {
      this.keysPressed.clear();
      return _mapKey(map, event);
    }
    if (achievementsOpen.value) {
      this.keysPressed.clear();
      final key = event.logicalKey;
      if (event is KeyDownEvent &&
          (key == LogicalKeyboardKey.escape || GameSettings.instance.matches(GameAction.achievements, key))) {
        closeAchievements();
      }
      return KeyEventResult.handled;
    }
    // O Esc sobe para a tela, que abre as configurações.
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent && GameSettings.instance.matches(GameAction.map, event.logicalKey)) {
      openMap();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && GameSettings.instance.matches(GameAction.achievements, event.logicalKey)) {
      openAchievements();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.backspace || event.logicalKey == LogicalKeyboardKey.delete)) {
      clearRoute();
      return KeyEventResult.handled;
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

  Facing get facing => _facing;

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

    if (!game.inputLocked) {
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
          mapData.drawTile(canvas, layer, tile, _paint);
        }
      }
    }
  }
}
