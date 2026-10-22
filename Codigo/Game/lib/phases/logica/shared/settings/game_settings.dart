import 'package:flutter/services.dart';

/// Key bindings used by the Player copied from the Binary Tree phase.
enum GameAction { moveLeft, moveRight, moveUp, jump, dash, attack }

class GameSettings {
  GameSettings._();

  static final GameSettings instance = GameSettings._();

  static final Map<GameAction, Set<LogicalKeyboardKey>> _keys = {
    GameAction.moveLeft: {LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft},
    GameAction.moveRight: {LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight},
    GameAction.moveUp: {LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp},
    GameAction.jump: {LogicalKeyboardKey.space},
    GameAction.dash: {LogicalKeyboardKey.keyC, LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftRight},
    GameAction.attack: {LogicalKeyboardKey.keyJ, LogicalKeyboardKey.keyE},
  };

  bool isPressed(GameAction action, Set<LogicalKeyboardKey> pressed) =>
      pressed.any(_keys[action]!.contains);
}
