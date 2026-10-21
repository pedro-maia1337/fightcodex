// Estado do controle na tela, lido pelo player das fases e pelo do hub.

import 'dart:ui' show Offset;

import '../settings/game_settings.dart';

abstract interface class TouchActionTarget {
  void onTouchAction(GameAction action);
}

class TouchInput {
  TouchInput._();

  static final TouchInput instance = TouchInput._();

  static const double deadZone = 0.18;

  static const double minPlatformSpeed = 0.3;

  final Set<GameAction> _held = {};
  Offset _stick = Offset.zero;

  bool isHeld(GameAction action) => _held.contains(action);

  Offset get stick => _stick;

  void press(GameAction action) => _held.add(action);

  void release(GameAction action) => _held.remove(action);

  void setStick(Offset value) {
    final length = value.distance;
    _stick = length > 1 ? value / length : value;
  }

  void releaseAll() {
    _held.clear();
    _stick = Offset.zero;
  }

  Offset get stickDirection {
    final length = _stick.distance;
    if (length < deadZone) return Offset.zero;
    final t = ((length - deadZone) / (1 - deadZone)).clamp(0.0, 1.0);
    return _stick / length * t;
  }

  double get horizontal {
    final x = _stick.dx;
    if (x.abs() < deadZone) return 0;
    final t = ((x.abs() - deadZone) / (1 - deadZone)).clamp(0.0, 1.0);
    return x.sign * (minPlatformSpeed + (1 - minPlatformSpeed) * t);
  }
}
