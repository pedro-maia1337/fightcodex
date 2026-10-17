// Ajuste de movimento por fase: velocidade, pulo e dash.

library;

import 'player.dart';

/// How a phase scales the player's movement, relative to the base
/// constants in `player.dart` / `dash_controller.dart` (which are in world
/// pixels and were calibrated for a 110px player).
///
/// Why it exists: those constants are world pixels, but phases draw the
/// player at different sizes. binary_tree draws him at half size (55px,
/// `displayScale` 0.5) behind a 2.3x tighter camera, so on screen he is the
/// same size as in linked_list — yet he covers 4 body-lengths per second
/// there and only 2 here, and jumps 2.6 bodies high instead of 1.3. That is
/// the "binary_tree feels faster and more fluid" gap. A phase that draws
/// the player at full size passes a tuning that restores the same
/// body-relative speeds.
///
/// [jumpFactor] scales the jump impulse **and** gravity by the same amount:
/// the apex grows by that factor while the time to reach it (0.5s) stays
/// the same, so the jump gets bigger without getting floatier.
class MovementTuning {
  const MovementTuning({
    this.speedFactor = 1,
    this.jumpFactor = 1,
    this.dashFactor = 1,
  });

  final double speedFactor;
  final double jumpFactor;
  final double dashFactor;

  double get moveSpeed => playerMoveSpeed * speedFactor;

  double get jumpVelocity => playerJumpVelocity * jumpFactor;

  double gravityFor(double verticalVelocity) =>
      playerGravityFor(verticalVelocity) * jumpFactor;

  /// Apex of a single jump, in world px.
  double get jumpApex =>
      jumpVelocity * jumpVelocity / (2 * playerGravity * jumpFactor);

  double get dashDistance => playerDashDistance * dashFactor;
}
