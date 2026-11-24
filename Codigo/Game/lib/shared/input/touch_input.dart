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
  int _pendingJumps = 0;
  bool _pendingDash = false;
  int? _pendingDashDirection;

  bool isHeld(GameAction action) => _held.contains(action);

  Offset get stick => _stick;

  void press(GameAction action) => _held.add(action);

  void release(GameAction action) => _held.remove(action);

  /// Enfileira um pulo disparado por toque rápido (garante que 1 ou 2 toques
  /// rápidos nunca se percam entre frames).
  void triggerJump() => _pendingJumps++;

  /// Consome um pulo enfileirado por toque.
  bool consumeJump() {
    if (_pendingJumps <= 0) return false;
    _pendingJumps--;
    return true;
  }

  /// Dispara um dash por gesto (deslizar o dedo) na direção informada (-1/1).
  void triggerDash({int? direction}) {
    _pendingDash = true;
    _pendingDashDirection = direction;
  }

  /// Consome o dash pendente, retornando `(disparado, direção)`.
  (bool, int?) consumeDash() {
    if (!_pendingDash) return (false, null);
    final dir = _pendingDashDirection;
    _pendingDash = false;
    _pendingDashDirection = null;
    return (true, dir);
  }

  void setStick(Offset value) {
    final length = value.distance;
    _stick = length > 1 ? value / length : value;
  }

  void releaseAll() {
    _held.clear();
    _stick = Offset.zero;
    _pendingJumps = 0;
    _pendingDash = false;
    _pendingDashDirection = null;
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
