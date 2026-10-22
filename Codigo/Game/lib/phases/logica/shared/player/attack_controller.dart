/// Módulo 15, Frente 4 — the sword combo, as plain state (no Flame).
///
/// Separate from movement physics: it owns only *which* swing is playing,
/// which frame of it, whether the hitbox is live, and the combo window. The
/// [Player] turns that into an animation, a hitbox and a slash effect; the
/// damage itself is resolved by `AttackDirector.resolvePlayerAttack`, the
/// same `boss.takeDamage()` path every other damage source uses.
library;

import 'dart:math' as math;

import 'player_animations.dart';

/// Frames (0-based) where the blade is at full extension and the hitbox is
/// live. The brief numbers them 1-based: attack1 frames 3-4, attack2
/// frame 4.
const Set<int> playerAttack1ActiveFrames = {2, 3};
const Set<int> playerAttack2ActiveFrames = {3};

/// Horizontal reach of the hitbox, measured from the player's centre to the
/// tip of the swing: 1.4x the calibrated 110px height.
const double playerAttackReach = 1.4 * 110;

/// Vertical extent of the hitbox, from the feet up.
const double playerAttackHitboxHeight = 90;

/// How long after golpe 1 ends a new press still chains into golpe 2. A
/// press during golpe 1's recovery frames (after its peak) is also kept and
/// chains the moment golpe 1 ends.
const double playerAttackComboWindow = 0.35;

enum SwordSwing { first, second }

class SwordTuning {
  const SwordTuning({
    this.speed = 1,
    this.comboWindow = playerAttackComboWindow,
    this.airAttack = false,
    this.inputBuffer = 0,
    this.recoveryCancel = false,
    this.turnDuringWindup = false,
    this.groundMoveFactor = 0,
    this.airMoveFactor = 0,
    this.airAttackFallDamping = 1,
    this.airAttackGravityFactor = 1,
    this.lunge = 0,
    this.reachFactor = 1,
    this.heightFactor = 1,
  });

  final double speed;

  final double comboWindow;

  final bool airAttack;

  final double inputBuffer;

  final bool recoveryCancel;

  final bool turnDuringWindup;

  final double groundMoveFactor;
  final double airMoveFactor;

  final double airAttackFallDamping;
  final double airAttackGravityFactor;

  final double lunge;

  final double reachFactor;
  final double heightFactor;
}

class AttackController {
  final double comboWindow;
  final SwordTuning tuning;

  AttackController({double? comboWindow, this.tuning = const SwordTuning()})
    : comboWindow = comboWindow ?? tuning.comboWindow;

  SwordSwing? _swing;
  SwordSwing? get swing => _swing;
  bool get isAttacking => _swing != null;

  double _elapsed = 0;

  /// Seconds left in which a press chains into golpe 2.
  double _comboRemaining = 0;
  bool get comboWindowOpen => _comboRemaining > 0;

  bool _comboQueued = false;

  double _bufferRemaining = 0;
  bool get hasBufferedPress => _bufferRemaining > 0;

  /// Bumped every time a swing starts, so the hitbox can remember which
  /// swing already dealt its damage (one hit per swing).
  int _swingId = 0;
  int get swingId => _swingId;

  /// Fired whenever a swing starts (the player swaps the animation there).
  void Function(SwordSwing swing)? onSwingStarted;

  /// Fired when the last swing ends with nothing queued.
  void Function()? onFinished;

  static PlayerSheetSpec sheetOf(SwordSwing swing) =>
      swing == SwordSwing.first ? playerAttack1Sheet : playerAttack2Sheet;

  static Set<int> activeFramesOf(SwordSwing swing) =>
      swing == SwordSwing.first
          ? playerAttack1ActiveFrames
          : playerAttack2ActiveFrames;

  double stepTimeOf(SwordSwing swing) =>
      sheetOf(swing).stepTime / tuning.speed;

  double durationOf(SwordSwing swing) =>
      sheetOf(swing).frameCount * stepTimeOf(swing);

  double windupOf(SwordSwing swing) =>
      activeFramesOf(swing).first * stepTimeOf(swing);

  int get frameIndex {
    final swing = _swing;
    if (swing == null) {
      return -1;
    }
    return (_elapsed / stepTimeOf(swing))
        .floor()
        .clamp(0, sheetOf(swing).frameCount - 1);
  }

  /// True only on the peak frames of the current swing.
  bool get isHitboxActive {
    final swing = _swing;
    return swing != null && activeFramesOf(swing).contains(frameIndex);
  }

  bool get inWindup {
    final swing = _swing;
    return swing != null && frameIndex < activeFramesOf(swing).first;
  }

  bool get inRecovery {
    final swing = _swing;
    return swing != null && frameIndex > activeFramesOf(swing).last;
  }

  bool press({required bool grounded}) {
    if (!grounded && !tuning.airAttack) {
      return false;
    }
    final swing = _swing;
    if (swing == null) {
      _start(comboWindowOpen ? SwordSwing.second : SwordSwing.first);
      return true;
    }
    if (swing == SwordSwing.first &&
        frameIndex >= playerAttack1ActiveFrames.first) {
      _comboQueued = true;
      return true;
    }
    if (tuning.inputBuffer > 0) {
      _bufferRemaining = tuning.inputBuffer;
      return true;
    }
    return false;
  }

  void tick(double dt) {
    if (_comboRemaining > 0) {
      _comboRemaining = math.max(0, _comboRemaining - dt);
    }
    if (_bufferRemaining > 0) {
      _bufferRemaining = math.max(0, _bufferRemaining - dt);
    }
    final swing = _swing;
    if (swing == null) {
      return;
    }
    _elapsed += dt;
    if (swing == SwordSwing.first &&
        _bufferRemaining > 0 &&
        frameIndex >= playerAttack1ActiveFrames.first) {
      _comboQueued = true;
      _bufferRemaining = 0;
    }
    if (_elapsed < durationOf(swing)) {
      return;
    }

    _swing = null;
    if (swing == SwordSwing.first) {
      if (_comboQueued) {
        _start(SwordSwing.second);
        return;
      }
      _comboRemaining = comboWindow;
    } else {
      if (_bufferRemaining > 0) {
        _start(SwordSwing.first);
        return;
      }
      _comboRemaining = 0;
    }
    onFinished?.call();
  }

  /// Aborts the current swing (floor lost, scripted move) and closes the
  /// combo window.
  void cancel() {
    _swing = null;
    _comboQueued = false;
    _comboRemaining = 0;
    _bufferRemaining = 0;
    _elapsed = 0;
  }

  void _start(SwordSwing swing) {
    _swing = swing;
    _elapsed = 0;
    _comboQueued = false;
    _comboRemaining = 0;
    _bufferRemaining = 0;
    _swingId++;
    onSwingStarted?.call(swing);
  }
}
