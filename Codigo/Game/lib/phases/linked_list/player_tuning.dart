// Como o player se move e golpeia nesta fase (Módulo 16).

library;

import '../../shared/player/attack_controller.dart';
import '../../shared/player/movement_tuning.dart';

/// Movement for a full-size (110px) player that should *feel* like the
/// binary_tree one.
///
/// binary_tree draws the player at 55px behind a camera 2.3x tighter, so on
/// screen he is the same size as here — but the shared movement constants
/// are world pixels, so there he runs 4 body-lengths a second and jumps 2.6
/// bodies high, here 2 and 1.3. That gap is what read as "faster and more
/// fluid". These factors close it:
///
/// * **speed x2** — 440 px/s, 4 bodies/s, the same as binary_tree;
/// * **jump x1.6** — apex 232px (2.1 bodies), same 0.5s to the top, so the
///   jump is bigger, not floatier. Not the full x2.6: the overhead rail and
///   the bottom-pinned camera bound how high a jump can usefully go here;
/// * **dash x1.8** — 416px, ~3.8 bodies (binary_tree: 4.2).
const MovementTuning linkedListMovement = MovementTuning(
  speedFactor: 2.0,
  jumpFactor: 1.6,
  dashFactor: 1.8,
);

/// The binary_tree sword feel (faster swings, input buffer, recovery
/// cancel, air attacks, turning during the wind-up, a small lunge),
/// re-scaled for a full-size player: the lunge doubles (the tree's 10px is
/// for a 55px body) and the reach/height factors stay at 1 because the
/// base hitbox is already sized for 110px.
const SwordTuning linkedListSword = SwordTuning(
  speed: 1.3,
  comboWindow: 0.4,
  airAttack: true,
  inputBuffer: 0.22,
  recoveryCancel: true,
  turnDuringWindup: true,
  groundMoveFactor: 0.25,
  airMoveFactor: 0.85,
  airAttackFallDamping: 0.25,
  airAttackGravityFactor: 0.45,
  lunge: 20,
  reachFactor: 1.0,
  heightFactor: 1.15,
);
