import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'dart:math' as math;
import 'dart:ui' show Canvas, Color, FilterQuality, Paint;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flutter/services.dart';

import 'package:flame/effects.dart';

import '../../hub/inventory/hub_inventory.dart';
import '../../hub/phone/hub_shop.dart';
import '../fx/contact_shadow.dart';
import '../fx/fx_config.dart';
import '../fx/game_curves.dart';
import '../input/touch_input.dart';
import '../physics/arena_wall.dart';
import '../physics/player_platform.dart';
import '../settings/game_settings.dart';
import 'attack_controller.dart';
import 'dash_controller.dart';
import 'movement_tuning.dart';
import 'playable_character.dart';
import 'player_animations.dart';
import 'player_combat_config.dart';
import 'player_fx.dart';
import 'sword_hitbox.dart';

export 'attack_controller.dart';
export 'dash_controller.dart';
export 'player_animations.dart';
export 'player_combat_config.dart';
export '../physics/player_platform.dart';

/// Measured opaque (non-transparent) content height of the calibration
/// reference frame — `idle_east.png` frame 0 — at native scale: pixel-alpha
/// bounding-box scan, threshold alpha > 10, rows 108..199 -> 92px.
///
/// Módulo 15: the reference moved from walk frame 0 to idle frame 0. The
/// walk sheets were regenerated along with the new ones (the character now
/// occupies 87px of the 256px cell, not the 230px the Módulo 11 constant
/// recorded) and idle is the pose the player actually rests in now, so it
/// is the natural "grounded" reference. Every other sheet is fitted to it
/// through [PlayerSheetSpec.artScale]. `player_test` re-measures the PNG.
const double playerFrameOpaqueHeightNative = 92;

/// Target on-screen player height = 110px (section 2.3, unchanged).
/// scale = 110 / 92 = 1.1957.
const double playerDisplayScale = 110 / playerFrameOpaqueHeightNative;

/// Actual rendered opaque height at [playerDisplayScale] (≈ 110px) — used
/// by the debug height-ruler harness as the "1x" reference line length.
const double playerRenderedHeightPx =
    playerFrameOpaqueHeightNative * playerDisplayScale;

/// Transparent rows below the lowest opaque foot pixel, native. Every
/// delivered sheet shares the same foot baseline (row 199 of 256), so this
/// is one number for all of them; `player_test` checks each sheet.
const double playerFrameBottomPadNative = 56;

/// Shifts the idle art **down** by its scaled bottom padding so the visible
/// foot — not the frame's transparent edge — lands on local y = 0, where
/// the feet hitbox and the landing snap operate. Other sheets use the same
/// rule at their own scale (see `Player._applyVisualScale`).
///
/// Módulo 15 sign fix: with `Anchor.bottomCenter` the frame's bottom edge
/// sits at the visual's `position.y`, and the foot is `pad * scale` *above*
/// that edge. The Módulo 11 value was negative, which moved the art up and
/// left the foot `2 * pad * scale` above the platform — ~8px with the old
/// 9px padding (unnoticed), ~134px with the regenerated sheets' 56px.
const double playerVisualYOffset =
    playerFrameBottomPadNative * playerDisplayScale;

/// Not spec'd numerically in the design doc — a reasonable default.
const double playerMoveSpeed = 220;

/// Gravity and jump impulse (world px/s^2, px/s). Apex = v0^2/(2g) =
/// 580^2/2320 = 145px, time-to-apex 0.5s (Módulo 11 calibration,
/// unchanged).
const double playerGravity = 1160;
const double playerJumpVelocity = -580;

/// Módulo 15, Frente 3 — weight on the way down.
///
/// Gravity is multiplied by this once the player is falling (vy >= 0).
/// Rising is untouched, so the apex stays exactly 145px and the maximum
/// reachable platform height is unchanged; the fall is only ~9% quicker
/// (0.5s -> 0.456s for a same-height landing), which still clears the
/// 180px slot spacing with its +120px step (checked in `player_test`).
const double playerFallGravityMultiplier = 1.2;

/// Gravity for the current vertical velocity.
double playerGravityFor(double verticalVelocity) => verticalVelocity < 0
    ? playerGravity
    : playerGravity * playerFallGravityMultiplier;

/// Reserved extension points (Frente 3) — names only, no logic reads them
/// yet. Coyote time: seconds after leaving a ledge in which a jump still
/// counts as grounded. Jump buffer: seconds a press made just before
/// landing is remembered.
const double playerCoyoteTime = 0;
const double playerJumpBufferTime = 0;

/// Mudança 3 — double jump: the grounded jump plus one more in the air.
const int playerMaxJumps = 2;

/// Vertical impulse of the *second* jump, as a multiple of
/// [playerJumpVelocity] ("mesmo impulso vertical do primeiro").
const double playerDoubleJumpVelocityFactor = 1.0;

/// Fixed collision hitbox at the player's feet — deliberately small and
/// independent of the visual sprite's size.
const double playerHitboxWidth = 50;
const double playerHitboxHeight = 10;

/// Seconds between trail puffs while dashing.
const double playerDashTrailInterval = 0.03;

/// The player: horizontal movement, jump + double jump, dash and a two-hit
/// sword combo. Keys come from [GameSettings] (defaults: A-D/arrows,
/// Space/W/ArrowUp, C and J).
///
/// Structured like a phase platform (e.g. the linked_list `Vagao`): a plain (zero-size) [PositionComponent]
/// wrapper anchored at the feet, holding *sibling* children — the visual
/// [SpriteAnimationComponent], a fixed-size feet [RectangleHitbox], the
/// contact shadow and the [SwordHitbox]. The feet hitbox never depends on
/// which animation is showing.
///
/// Landing is resolved by Flame's own collision engine; this class only
/// reacts to `onCollision`/`onCollisionEnd`.
class Player extends PositionComponent with CollisionCallbacks {
  final Set<LogicalKeyboardKey> Function() getPressedKeys;

  /// `deathZone.y` from slots_config.json. Crossing it fires
  /// [onPlayerDeath].
  final double deathZoneY;

  /// Where [onPlayerDeath] resets the player to.
  final Vector2 respawnPosition;

  /// Optional: picks the respawn point at the moment of the reset, for
  /// phases whose floor changes (a fixed point can be a hole by then).
  /// Falls back to [respawnPosition] when absent or when it returns null.
  final Vector2? Function()? respawnPointProvider;

  /// Segundos entre a queda e o renascimento. Nesse intervalo o player
  /// fica escondido e parado (sem física nem input) e os timers de combate
  /// congelam, então a invulnerabilidade da queda ainda vale quando ele
  /// reaparece. 0 (padrão) = renasce no mesmo frame, como antes.
  final double respawnDelay;

  /// Extension hook invoked every time [onPlayerDeath] fires; the phase
  /// decides what a fall costs (linked_list charges `quedaDamage`).
  final void Function()? onDeath;

  /// Maps a platform the player just landed on to its logical index in the
  /// phase's structure (a slot of the linked list, say), or `null` when the
  /// platform is not part of it. Supplied by the phase; read-only.
  final int? Function(PlayerPlatform platform)? platformIndexOf;

  /// Fired when the platform under the player stops being solid.
  final void Function(PlayerPlatform lost)? onSupportLost;

  /// Fired whenever [takeCombatDamage] actually lands.
  final void Function(String reason, int hp)? onDamaged;

  /// Fired after a landing with real vertical movement, with the foot
  /// position and the impact speed.
  final void Function(Vector2 footPosition, double impactSpeed)? onLanded;

  /// Fired once per swing per target the sword's live hitbox touches. The
  /// arena decides what a contact means (a boss contact is resolved by
  /// `AttackDirector.resolvePlayerAttack`, i.e. `boss.takeDamage`).
  final void Function(PositionComponent target)? onSwordContact;

  final void Function(bool airJump)? onJumped;

  final void Function()? onDashStarted;

  final void Function(SwordSwing swing)? onSwing;

  final double displayScale;

  /// Per-phase movement scaling (speed, jump, dash). Default: the base
  /// constants, unchanged.
  final MovementTuning movement;

  final SwordTuning sword;

  double get swordReach =>
      playerAttackReach * displayScale * sword.reachFactor;

  late final SpriteAnimationComponent _visual;
  late final RectangleHitbox _feetHitbox;
  late final SwordHitbox _swordHitbox;
  late final PlayerFx _fx;

  final Map<(PlayerState, PlayerFacing), SpriteAnimation> _animations = {};

  PlayerFacing _facing = PlayerFacing.east;
  PlayerFacing get facing => _facing;

  PlayerState _state = PlayerState.idle;
  PlayerState get state => _state;

  /// Every state change, newest last — read by tests to check transition
  /// order. Bounded so a long session cannot grow it without limit.
  final List<PlayerState> stateHistory = [];

  final DashController dash;
  final AttackController attack;

  /// Vertical velocity only — horizontal movement is applied directly as a
  /// position delta.
  double _verticalVelocity = 0;
  double get verticalVelocity => _verticalVelocity;
  bool _isOnGround = false;
  bool get isOnGround => _isOnGround;

  int _horizontalInput = 0;
  int get horizontalInput => _horizontalInput;

  /// Jumps left before the player has to touch the ground again.
  int jumpsRemaining = playerMaxJumps;

  /// Edge detection for the held-key inputs.
  bool _jumpKeyWasDown = false;
  bool _dashKeyWasDown = false;
  bool _attackKeyWasDown = false;

  /// Seconds left of the double-jump flip animation.
  double _doubleJumpRemaining = 0;

  double _dashTrailTimer = 0;

  /// The platform currently supporting the player, if any.
  PlayerPlatform? _supportingPlatform;
  PlayerPlatform? get supportingPlatform => _supportingPlatform;

  /// While true the player ignores every input (keys and touch) — for a
  /// phase's cutscenes. Physics keeps running.
  bool controlsLocked = false;

  /// Squash-and-stretch state (visual only).
  double _squashPeak = 1;
  double _squashDuration = 0;
  double _squashElapsed = 0;

  late final ContactShadow _contactShadow;
  late final _EquippedSwordVisual _equippedSwordVisual;

  Player({
    required Vector2 position,
    required this.getPressedKeys,
    required this.deathZoneY,
    required this.respawnPosition,
    this.respawnPointProvider,
    this.respawnDelay = 0,
    this.platformIndexOf,
    this.onDeath,
    this.onLanded,
    this.onSupportLost,
    this.onDamaged,
    this.onSwordContact,
    this.onJumped,
    this.onDashStarted,
    this.onSwing,
    this.displayScale = 1,
    this.sword = const SwordTuning(),
    this.movement = const MovementTuning(),
  }) : attack = AttackController(tuning: sword),
       dash = DashController(distance: movement.dashDistance),
       super(position: position, anchor: Anchor.bottomCenter);

  // ---------------------------------------------------------------------------
  // Módulo 14 — combat state
  // ---------------------------------------------------------------------------

  int get maxHp => playerMaxHp + PlayerCombatBonuses.instance.bonusHp;

  int hp = playerMaxHp + PlayerCombatBonuses.instance.bonusHp;

  bool get isDefeated => hp <= 0;

  /// Recupera até [amount] pontos de vida sem ultrapassar [maxHp].
  /// Retorna quantos pontos foram efetivamente restaurados.
  int heal(int amount) {
    if (isDefeated || amount <= 0 || hp >= maxHp) return 0;
    final before = hp;
    hp = math.min(maxHp, hp + amount);
    return hp - before;
  }

  double _invulnerableRemaining = 0;
  bool get isInvulnerable => _invulnerableRemaining > 0;

  /// Tempo restante até renascer depois de uma queda ([respawnDelay]).
  double _respawnPending = 0;
  bool get isRespawning => _respawnPending > 0;

  /// Sobe a cada [resetCombat], para [onPlayerDeath] saber se o próprio
  /// [onDeath] reiniciou a luta (e então não esperar para renascer).
  int _combatResets = 0;

  /// Reserved (Frente 2): dash i-frames. Always false while
  /// [playerDashGrantsInvulnerability] is off, and nothing consults it yet.
  bool get isDashInvulnerable =>
      playerDashGrantsInvulnerability && dash.isDashing;

  double _staggerRemaining = 0;
  bool get isStaggered => _staggerRemaining > 0;

  double _knockbackVelocityX = 0;
  bool get isKnockedBack => _knockbackVelocityX != 0;

  /// Constant horizontal speed of a [launchTo] arc; zero when not launched.
  /// Unlike the knockback it has no drag — the arc is solved for it.
  double _launchVelocityX = 0;
  bool get isLaunched => _launchVelocityX != 0;

  int _currentSlotIndex = 0;
  int get currentSlotIndex => _currentSlotIndex;

  bool _tweenActive = false;
  bool get isBeingMoved => _tweenActive;

  double _damageFlashElapsed = 0;

  @override
  Future<void> onLoad() async {
    final frameSize = Vector2.all(playerFrameSize);
    final spritesheetDir = SelectedCharacterService.instance.current.combatSpritesheetDir;
    for (final state in PlayerState.values) {
      final spec = playerSheetFor(state);
      if (spec == null) {
        continue;
      }
      for (final facing in PlayerFacing.values) {
        final sheet = SpriteSheet(
          image: await Flame.images.load(
            spec.assetPath(facing, spritesheetDir: spritesheetDir),
          ),
          srcSize: frameSize,
        );
        final isSwing =
            state == PlayerState.attack1 || state == PlayerState.attack2;
        _animations[(state, facing)] = sheet.createAnimation(
          row: 0,
          stepTime: isSwing ? spec.stepTime / sword.speed : spec.stepTime,
          to: spec.frameCount,
          loop: spec.loop,
        );
      }
    }

    _visual = SpriteAnimationComponent(
      animation: _animations[(_state, _facing)],
      size: frameSize.clone(),
      anchor: Anchor.bottomCenter,
      scale: Vector2.all(playerDisplayScale),
      position: Vector2(0, playerVisualYOffset),
    );
    await add(_visual);

    _equippedSwordVisual = _EquippedSwordVisual(player: this, priority: 1);
    await add(_equippedSwordVisual);

    _feetHitbox = RectangleHitbox(
      size: Vector2(playerHitboxWidth, playerHitboxHeight),
      anchor: Anchor.bottomCenter,
      position: Vector2.zero(),
      collisionType: CollisionType.active,
    );
    await add(_feetHitbox);

    _contactShadow = await ContactShadow.load(
      width: playerContactShadowWidth,
      baseOpacity: playerContactShadowOpacity,
    );
    await add(_contactShadow);

    _swordHitbox = SwordHitbox(
      reach: swordReach,
      height: playerAttackHitboxHeight * displayScale * sword.heightFactor,
      onContact: (target) => onSwordContact?.call(target),
    );
    await add(_swordHitbox);

    _fx = await PlayerFx.load(
      scale: displayScale,
      slashScale: displayScale * sword.reachFactor,
      slashSpeed: sword.speed,
    );

    attack.onSwingStarted = _onSwingStarted;
  }

  @override
  void update(double dt) {
    // Limita o passo de física em picos de lag. O atravessar plataformas
    // finas é resolvido pelo hitbox varrido ([_sweepFeetHitbox]); o limite
    // fica igual ao das arenas (1/30) para o jogador não andar mais devagar
    // que o boss e os projéteis quando o celular roda abaixo de 45fps.
    final step = math.min(dt, 1 / 30);
    super.update(step);
    dt = step;

    // Caiu: fica fora de cena até o delay acabar, então renasce.
    if (_respawnPending > 0) {
      _respawnPending = math.max(0, _respawnPending - dt);
      if (_respawnPending == 0) {
        _resetToRespawn();
        _visual.opacity = 1;
      }
      return;
    }

    _tickCombatTimers(dt);

    // A scripted move owns `position` for its duration.
    if (_tweenActive) {
      _updateContactShadow();
      return;
    }

    // Teclas vindas das configurações (Módulo 15: o dash tem botão
    // próprio em vez de toque duplo na direção).
    final keys = getPressedKeys();
    final bindings = GameSettings.instance;
    final touch = TouchInput.instance;
    bool pressed(GameAction action) =>
        bindings.isPressed(action, keys) || touch.isHeld(action);
    var movingLeft = pressed(GameAction.moveLeft);
    var movingRight = pressed(GameAction.moveRight);
    var jumpPressed =
        pressed(GameAction.jump) || bindings.isPressed(GameAction.moveUp, keys);
    var dashPressed = pressed(GameAction.dash);
    var attackPressed = pressed(GameAction.attack);
    var analogInput = touch.horizontal;
    var touchJumpTriggered = touch.consumeJump();
    final (rawTouchDash, rawTouchDashDir) = touch.consumeDash();
    var touchDashTriggered = rawTouchDash;

    // Módulo 14: a stagger is a brief loss of control, not a freeze. A
    // cutscene ([controlsLocked]) takes control the same way: gravity and
    // landing still run, input does not.
    if (isStaggered || controlsLocked) {
      movingLeft = false;
      movingRight = false;
      jumpPressed = false;
      dashPressed = false;
      attackPressed = false;
      analogInput = 0;
      touchJumpTriggered = false;
      touchDashTriggered = false;
      dash.cancel(DashCancelReason.interrupted);
    }

    final jumpJustPressed =
        (jumpPressed && !_jumpKeyWasDown) || touchJumpTriggered;
    final dashJustPressed =
        (dashPressed && !_dashKeyWasDown) || touchDashTriggered;
    final attackJustPressed = attackPressed && !_attackKeyWasDown;
    _jumpKeyWasDown = jumpPressed;
    _dashKeyWasDown = dashPressed;
    _attackKeyWasDown = attackPressed;

    final double horizontalSpeed = movingLeft == movingRight
        ? (movingLeft ? 0 : analogInput)
        : (movingLeft ? -1 : 1);
    final horizontalInput = horizontalSpeed.sign.toInt();
    _horizontalInput = horizontalInput;

    if (attackJustPressed) {
      requestAttack();
    }
    if (dashJustPressed) {
      final dashDir = touchDashTriggered && rawTouchDashDir != null
          ? rawTouchDashDir
          : (horizontalInput == 0 ? null : horizontalInput);
      requestDash(direction: dashDir);
    }
    if (jumpJustPressed &&
        jumpsRemaining > 0 &&
        sword.recoveryCancel &&
        attack.inRecovery) {
      attack.cancel();
    }

    final wasAttacking = attack.isAttacking;
    if (attack.isAttacking && !_isOnGround && !sword.airAttack) {
      attack.cancel();
    }
    attack.tick(dt);
    _swordHitbox.setLive(
      live: attack.isHitboxActive,
      swingId: attack.swingId,
      facing: _facing,
    );

    final dashing = dash.isDashing;
    final attacking = wasAttacking || attack.isAttacking;
    // Sampled before the tick below, so the frame that finishes an air dash
    // still holds the player's height instead of applying gravity.
    final airDash = dashing && !dash.startedGrounded;

    if (!dashing) {
      final moveFactor = !attacking
          ? 1.0
          : (_isOnGround ? sword.groundMoveFactor : sword.airMoveFactor);
      if (horizontalInput != 0) {
        position.x += movement.moveSpeed *
            PlayerCombatBonuses.instance.speedMultiplier *
            dt *
            horizontalSpeed *
            moveFactor;
        // Facing follows the input in the air too. It used to switch only
        // while grounded, so a mid-jump reversal moved the player the new
        // way while the art kept facing the old one until landing — which
        // read as the reversal lagging.
        if (!attacking || (sword.turnDuringWindup && attack.inWindup)) {
          _setFacing(
            horizontalInput < 0 ? PlayerFacing.west : PlayerFacing.east,
          );
        }
      }

      // One jump per *press*, up to [jumpsRemaining] between landings.
      if (!attacking && jumpJustPressed && jumpsRemaining > 0) {
        _jump();
      }
    }

    final swing = attack.swing;
    if (swing != null && sword.lunge > 0 && attack.inWindup) {
      final dir = _facing == PlayerFacing.west ? -1 : 1;
      position.x += dir * sword.lunge / attack.windupOf(swing) * dt;
    }

    // Dash movement. Horizontal only; a grounded dash ends the moment the
    // floor does, an air dash holds the player's height.
    if (dashing) {
      if (dash.startedGrounded && !_isOnGround) {
        dash.cancel(DashCancelReason.lostGround);
      } else {
        position.x += dash.tick(dt);
        _emitDashTrail(dt);
      }
    } else {
      dash.tick(dt);
    }

    _applyKnockback(dt);
    if (_launchVelocityX != 0) {
      position.x += _launchVelocityX * dt;
    }

    if (_doubleJumpRemaining > 0) {
      _doubleJumpRemaining = math.max(0, _doubleJumpRemaining - dt);
    }

    // If the wagon supporting the player stopped being solid, drop the
    // player even though the hitboxes still overlap.
    if (_isOnGround &&
        _supportingPlatform != null &&
        !_supportingPlatform!.isSolid) {
      final lost = _supportingPlatform!;
      _isOnGround = false;
      _supportingPlatform = null;
      onSupportLost?.call(lost);
    }

    final footYBefore = position.y;
    if (airDash) {
      _verticalVelocity = 0;
    } else {
      var gravity = movement.gravityFor(_verticalVelocity);
      if (attacking && !_isOnGround && _verticalVelocity >= 0) {
        gravity *= sword.airAttackGravityFactor;
      }
      _verticalVelocity += gravity * dt;
      position.y += _verticalVelocity * dt;
    }
    _sweepFeetHitbox(position.y - footYBefore);

    if (position.y > deathZoneY) {
      onPlayerDeath();
    }

    _setState(_resolveState(isWalking: horizontalInput != 0));

    _updateSquashAndStretch(dt);
    _updateContactShadow();
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  void _jump() {
    final isAirJump = !_isOnGround;
    final jumpBoost = PlayerCombatBonuses.instance.jumpMultiplier;
    _verticalVelocity = (isAirJump
            ? movement.jumpVelocity * playerDoubleJumpVelocityFactor
            : movement.jumpVelocity) *
        jumpBoost;
    _isOnGround = false;
    _supportingPlatform = null;
    jumpsRemaining--;

    _startSquash(playerJumpStretchFactor, playerJumpStretchDuration);
    if (isAirJump) {
      _doubleJumpRemaining = playerDoubleJumpSheet.duration;
      // Anchored at the feet at the instant of activation — a world
      // sibling, so it stays where the jump happened.
      parent?.add(_fx.doubleJumpBurst(position.clone()));
    }
    onJumped?.call(isAirJump);
  }

  /// Starts a dash towards [direction] (-1/1), or the facing direction.
  /// Returns whether it started. Ignored mid-swing and while a scripted
  /// move owns the player.
  bool requestDash({int? direction}) {
    final cutsSwing = attack.isAttacking;
    if (_tweenActive ||
        isStaggered ||
        (cutsSwing && !(sword.recoveryCancel && attack.inRecovery))) {
      return false;
    }
    final dir = direction ?? (_facing == PlayerFacing.west ? -1 : 1);
    if (!dash.tryStart(direction: dir, grounded: _isOnGround)) {
      return false;
    }
    if (cutsSwing) {
      attack.cancel();
    }
    _setFacing(dir < 0 ? PlayerFacing.west : PlayerFacing.east);
    _doubleJumpRemaining = 0;
    _dashTrailTimer = 0;
    if (!_isOnGround) {
      _verticalVelocity = 0;
    }
    onDashStarted?.call();
    return true;
  }

  bool requestAttack() {
    if (_tweenActive || dash.isDashing || isStaggered) {
      return false;
    }
    return attack.press(grounded: _isOnGround);
  }

  static Color? _equippedSwordSlashTint() => switch (HubInventoryService.instance.equippedSwordId) {
        'shop_espada_ferro' => const Color(0xFFD8F3FF),
        'shop_espada_grafos' => const Color(0xFF38BDF8),
        'shop_espada_lendaria' => const Color(0xFFFF6B35),
        'shop_espada_quantica' => const Color(0xFFE879F9),
        _ => null,
      };

  void _onSwingStarted(SwordSwing swing) {
    onSwing?.call(swing);
    if (!_isOnGround && _verticalVelocity > 0) {
      _verticalVelocity *= sword.airAttackFallDamping;
    }
    final row = swing == SwordSwing.first ? 0 : 1;
    final slashScale = displayScale * sword.reachFactor;
    final swingId = attack.swingId;
    add(
      TimerComponent(
        period: attack.windupOf(swing),
        removeOnFinish: true,
        onTick: () {
          if (!attack.isAttacking || attack.swingId != swingId) {
            return;
          }
          final dir = _facing == PlayerFacing.west ? -1.0 : 1.0;
          add(
            _fx.slashArc(
              _facing,
              row,
              Vector2(
                dir * swordReach * 0.5,
                (PlayerFx.slashArcBladeY[row] -
                        PlayerFx.slashArcContentOffsetY[row]) *
                    slashScale,
              ),
              tint: _equippedSwordSlashTint(),
            ),
          );
        },
      ),
    );
  }

  void _emitDashTrail(double dt) {
    _dashTrailTimer -= dt;
    if (_dashTrailTimer > 0) {
      return;
    }
    _dashTrailTimer = playerDashTrailInterval;
    final behind = dash.direction * -30.0 * displayScale;
    parent?.add(
      _fx.dashTrail(_facing, position + Vector2(behind, -45 * displayScale)),
    );
  }

  // ---------------------------------------------------------------------------
  // Animation state
  // ---------------------------------------------------------------------------

  PlayerState _resolveState({required bool isWalking}) {
    final swing = attack.swing;
    if (swing != null) {
      return swing == SwordSwing.first
          ? PlayerState.attack1
          : PlayerState.attack2;
    }
    if (dash.isDashing) {
      return PlayerState.dash;
    }
    if (!_isOnGround) {
      if (_doubleJumpRemaining > 0) {
        return PlayerState.doubleJump;
      }
      return _verticalVelocity < 0
          ? PlayerState.jumpRise
          : PlayerState.jumpFall;
    }
    return isWalking ? PlayerState.walk : PlayerState.idle;
  }

  void _setState(PlayerState next) {
    if (next == _state) {
      return;
    }
    _state = next;
    stateHistory.add(next);
    if (stateHistory.length > 64) {
      stateHistory.removeAt(0);
    }
    _refreshAnimation();
  }

  void _setFacing(PlayerFacing facing) {
    if (facing == _facing) {
      return;
    }
    _facing = facing;
    _refreshAnimation(keepProgress: true);
  }

  /// Swaps the visual to the current (state, facing) animation.
  ///
  /// [keepProgress] is for facing-only swaps: west/east sheets share frame
  /// timing, so the new ticker resumes where the old one was — turning in
  /// mid-air must not restart the rise or the flip.
  void _refreshAnimation({bool keepProgress = false}) {
    if (!isLoaded) {
      return;
    }
    final previous = _visual.animationTicker;
    _visual.animation = _animations[(_state, _facing)];
    final next = _visual.animationTicker;
    if (keepProgress && previous != null && next != null) {
      next
        ..currentIndex = previous.currentIndex
        ..clock = previous.clock
        ..elapsed = previous.elapsed;
    }
    _applyVisualScale();
  }

  double get _baseScale =>
      displayScale *
      playerDisplayScale /
      (playerSheetFor(_state)?.artScale ?? 1);

  /// Writes the current sheet's calibrated scale (times the squash
  /// multiplier) and keeps the visible foot on local y = 0 at that scale.
  void _applyVisualScale([double scaleY = 1]) {
    final base = _baseScale;
    if (scaleY == 1) {
      _visual.scale = Vector2.all(base);
    } else {
      _visual.scale = Vector2(base / scaleY, base * scaleY);
    }
    _visual.position.y = playerFrameBottomPadNative * _visual.scale.y;
  }

  /// Starts a squash/stretch: [peak] is the vertical scale multiplier the
  /// deformation begins at, easing back to 1 over [duration] seconds.
  void _startSquash(double peak, double duration) {
    _squashPeak = peak;
    _squashDuration = duration;
    _squashElapsed = 0;
  }

  /// Eases the current deformation out. Only ever multiplies the sheet's
  /// calibrated scale, and returns to it exactly when finished.
  void _updateSquashAndStretch(double dt) {
    if (_squashDuration <= 0) {
      return;
    }

    _squashElapsed += dt;
    final progress = (_squashElapsed / _squashDuration).clamp(0.0, 1.0);

    if (progress >= 1) {
      _squashDuration = 0;
      _squashPeak = 1;
      _applyVisualScale();
      return;
    }

    final eased = GameCurves.softOutAt(progress);
    _applyVisualScale(_squashPeak + (1 - _squashPeak) * eased);
  }

  void _updateContactShadow() {
    _contactShadow.opacity = _isOnGround
        ? playerContactShadowOpacity
        : playerContactShadowAirborneOpacity;
  }

  // ---------------------------------------------------------------------------
  // Death / reset
  // ---------------------------------------------------------------------------

  /// Fires when the player falls past [deathZoneY]: log, hook, reset.
  void onPlayerDeath() {
    if (kDebugMode) {
      developer.log(
        'Player died (fell past deathZone.y=$deathZoneY at y=${position.y})',
        name: 'Player',
      );
    }

    final resetsBefore = _combatResets;
    onDeath?.call();
    if (_combatResets != resetsBefore) {
      return; // a queda zerou o HP e a luta já reiniciou o player.
    }

    if (respawnDelay > 0) {
      if (_respawnPending > 0) {
        return; // já esperando para renascer.
      }
      _respawnPending = respawnDelay;
      _verticalVelocity = 0;
      _knockbackVelocityX = 0;
      _launchVelocityX = 0;
      dash.reset();
      attack.cancel();
      _visual.opacity = 0;
      return;
    }

    _resetToRespawn();
  }

  void _resetToRespawn() {
    position.setFrom(respawnPointProvider?.call() ?? respawnPosition);
    _verticalVelocity = 0;
    _isOnGround = false;
    _supportingPlatform = null;
    jumpsRemaining = playerMaxJumps;
    _jumpKeyWasDown = false;
    _doubleJumpRemaining = 0;
    _knockbackVelocityX = 0;
    _launchVelocityX = 0;
    dash.reset();
    attack.cancel();
  }

  // ---------------------------------------------------------------------------
  // Collisions
  // ---------------------------------------------------------------------------

  @override
  void onCollision(Set<Vector2> intersectionPoints, PositionComponent other) {
    super.onCollision(intersectionPoints, other);

    if (other is ArenaWall) {
      _resolveWall(other);
      return;
    }

    // `other` is the hitbox's parent entity — the platform itself.
    if (other is! PlayerPlatform) {
      return;
    }
    final platform = other as PlayerPlatform;
    if (!platform.isSolid || _verticalVelocity < 0) {
      return;
    }

    // Read before the snap zeroes it.
    final impactSpeed = _verticalVelocity;

    position.y = platform.platformTopY;
    _verticalVelocity = 0;
    _isOnGround = true;
    _supportingPlatform = platform;

    // Touching the ground refills the jumps and ends the flip.
    jumpsRemaining = playerMaxJumps;
    _doubleJumpRemaining = 0;

    // A launch ends where it lands; control comes back after a beat.
    if (_launchVelocityX != 0) {
      _launchVelocityX = 0;
      _staggerRemaining = math.min(_staggerRemaining, playerLaunchRecovery);
    }

    final index = platformIndexOf?.call(platform);
    if (index != null) {
      _currentSlotIndex = index;
    }

    _onLandingFx(impactSpeed);
  }

  /// Colisão contínua na queda: o hitbox dos pés (10px) é esticado para
  /// cima pelo quanto o jogador caiu neste passo, cobrindo todo o trajeto
  /// desde a posição anterior. Sem isso, numa queda rápida (pulo duplo,
  /// arremesso do InserirNo, frame lento no mobile) os pés avançam mais que
  /// os 20px de sobreposição possível (10px do pé + 10px do vagão) e
  /// "pulam" por cima do colisor do vagão sem nunca o tocar.
  void _sweepFeetHitbox(double fallDelta) {
    if (!isLoaded) return;
    final height = playerHitboxHeight + math.max(0.0, fallDelta);
    if (_feetHitbox.size.y != height) {
      _feetHitbox.size.y = height;
    }
  }

  /// Pushes the feet hitbox out of [wall] horizontally and ends any dash.
  void _resolveWall(ArenaWall wall) {
    final rect = wall.hitbox.toAbsoluteRect();
    final half = playerHitboxWidth / 2;
    if (position.x < rect.center.dx) {
      position.x = math.min(position.x, rect.left - half);
    } else {
      position.x = math.max(position.x, rect.right + half);
    }
    dash.cancel(DashCancelReason.wall);
    _knockbackVelocityX = 0;
    _launchVelocityX = 0;
  }

  /// Squash + dust on touchdown, gated on a real vertical impact.
  void _onLandingFx(double impactSpeed) {
    if (impactSpeed < playerLandingImpactThreshold) {
      return;
    }

    final intensity =
        (impactSpeed / movement.jumpVelocity.abs()).clamp(0.35, 1.0);
    _startSquash(
      1 - (1 - playerLandSquashFactor) * intensity,
      playerLandSquashDuration,
    );

    onLanded?.call(position.clone(), impactSpeed);
  }

  @override
  void onCollisionEnd(PositionComponent other) {
    super.onCollisionEnd(other);
    if (other is PlayerPlatform) {
      _isOnGround = false;
      if (identical(_supportingPlatform, other)) {
        _supportingPlatform = null;
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Módulo 14 — combat
  // ---------------------------------------------------------------------------

  void _tickCombatTimers(double dt) {
    if (_invulnerableRemaining > 0) {
      _invulnerableRemaining = math.max(0, _invulnerableRemaining - dt);
      _damageFlashElapsed += dt;
      final blinkOn = (_damageFlashElapsed / playerDamageFlashPeriod)
          .floor()
          .isEven;
      _visual.opacity = blinkOn ? 0.35 : 1;
      if (_invulnerableRemaining == 0) {
        _visual.opacity = 1;
        _damageFlashElapsed = 0;
      }
    }

    if (_staggerRemaining > 0) {
      _staggerRemaining = math.max(0, _staggerRemaining - dt);
    }
  }

  /// Applies [amount] of combat damage unless the player is still inside
  /// the post-hit immunity window. Returns whether it landed.
  bool takeCombatDamage(int amount, {required String reason}) {
    if (isInvulnerable || isDefeated) {
      return false;
    }
    if (reason != 'queda' && PlayerCombatBonuses.instance.consumeShieldHit()) {
      _invulnerableRemaining = playerInvulnerabilityDuration;
      _damageFlashElapsed = 0;
      if (kDebugMode) {
        developer.log('shield absorbed $amount damage ($reason)',
            name: 'Player');
      }
      return false;
    }

    hp = math.max(0, hp - amount);
    _invulnerableRemaining = playerInvulnerabilityDuration;
    _damageFlashElapsed = 0;
    if (kDebugMode) {
      developer.log('took $amount damage ($reason) -> hp $hp', name: 'Player');
    }
    onDamaged?.call(reason, hp);
    return true;
  }

  /// A brief, non-damaging loss of control plus a small shove.
  void stagger({double direction = 1}) {
    _staggerRemaining = playerStaggerDuration;
    position.x += playerStaggerPushback * direction;
    _startSquash(playerLandSquashFactor, playerStaggerDuration);
  }

  void knockback({
    required double direction,
    required double speedX,
    required double speedY,
    double controlLock = playerKnockbackControlLock,
  }) {
    dash.cancel(DashCancelReason.interrupted);
    attack.cancel();
    final dir = direction < 0 ? -1.0 : 1.0;
    _knockbackVelocityX = dir * speedX.abs();
    _verticalVelocity = -speedY.abs();
    _isOnGround = false;
    _supportingPlatform = null;
    _doubleJumpRemaining = 0;
    _staggerRemaining = math.max(_staggerRemaining, controlLock);
    _setFacing(dir < 0 ? PlayerFacing.east : PlayerFacing.west);
    _startSquash(playerJumpStretchFactor, playerJumpStretchDuration);
  }

  void _applyKnockback(double dt) {
    if (_knockbackVelocityX == 0) {
      return;
    }
    position.x += _knockbackVelocityX * dt;
    final drag = _isOnGround
        ? playerKnockbackGroundDrag
        : playerKnockbackAirDrag;
    _knockbackVelocityX *= math.exp(-drag * dt);
    if (_knockbackVelocityX.abs() < playerKnockbackStopSpeed) {
      _knockbackVelocityX = 0;
    }
  }

  /// Throws the player along a real ballistic arc that lands on [target]
  /// (a platform's top surface), peaking [rise] px above the higher of the
  /// two ends. Used by the head-insertion shove (Módulo 16): the player is
  /// *knocked back* through the air by the same gravity as a jump and
  /// lands by the normal collision, instead of being slid along a straight
  /// line by a tween.
  ///
  /// Control is locked for the flight and given back [playerLaunchRecovery]
  /// after touchdown. Returns the flight time.
  double launchTo(Vector2 target, {double rise = playerLaunchRise}) {
    dash.cancel(DashCancelReason.interrupted);
    attack.cancel();
    _knockbackVelocityX = 0;

    final start = position.clone();
    final apexY = math.min(start.y, target.y) - rise;
    final gUp = movement.gravityFor(-1);
    final gDown = movement.gravityFor(1);
    final v0 = -math.sqrt(2 * gUp * (start.y - apexY));
    final tUp = -v0 / gUp;
    final tDown = math.sqrt(2 * (target.y - apexY) / gDown);
    final flight = tUp + tDown;

    _verticalVelocity = v0;
    _launchVelocityX = (target.x - start.x) / flight;
    _isOnGround = false;
    _supportingPlatform = null;
    _doubleJumpRemaining = 0;
    jumpsRemaining = 0;
    _staggerRemaining = flight + 0.2;
    // Thrown backwards: he keeps facing where the push came from.
    if (_launchVelocityX != 0) {
      _setFacing(_launchVelocityX < 0 ? PlayerFacing.east : PlayerFacing.west);
    }
    _startSquash(playerJumpStretchFactor, playerJumpStretchDuration);
    return flight;
  }

  /// Carries the player to [target] over [duration], then hands control
  /// back — the movement half of `InserirNo`. Visual easing only; the
  /// destination is exact. [onSettled] receives the foot position.
  void shoveToSlot(
    Vector2 target, {
    double duration = playerShoveTweenDuration,
    void Function(Vector2 footPosition)? onSettled,
  }) {
    if (_tweenActive) {
      return;
    }
    _tweenActive = true;
    _verticalVelocity = 0;
    dash.cancel(DashCancelReason.interrupted);
    attack.cancel();
    add(
      MoveToEffect(
        target,
        EffectController(duration: duration, curve: GameCurves.impactOut),
        onComplete: () {
          _tweenActive = false;
          _isOnGround = false;
          _supportingPlatform = null;
          _startSquash(
            playerShoveLandSquashFactor,
            playerShoveLandSquashDuration,
          );
          onSettled?.call(position.clone());
        },
      ),
    );
  }

  /// Test hook: the visual child's current scale. Read-only.
  Vector2 get debugVisualScaleForTest => _visual.scale.clone();

  /// Test hook: the visual child's current foot offset. Read-only.
  double get debugVisualYOffsetForTest => _visual.position.y;

  /// Test hook: the sword hitbox, for asserting when it is live.
  SwordHitbox get swordHitbox => _swordHitbox;

  /// Full reset for a restarted fight.
  void resetCombat() {
    hp = playerMaxHp;
    _invulnerableRemaining = 0;
    _staggerRemaining = 0;
    _respawnPending = 0;
    _combatResets++;
    _currentSlotIndex = 0;
    _visual.opacity = 1;
    _resetToRespawn();
  }
}

/// Desenha a espada comprada na loja e equipada na mochila diretamente no
/// personagem durante as batalhas contra chefes (nas costas ao andar/parado
/// e empunhada em arco durante os golpes).
class _EquippedSwordVisual extends Component {
  _EquippedSwordVisual({required this.player, super.priority});

  final Player player;
  final Map<String, Sprite> _sprites = {};
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  static const Map<String, String> _kSwordAssets = {
    'shop_espada_ferro': 'hub/items/espada_ferro.png',
    'shop_espada_grafos': 'hub/items/espada_grafos.png',
    'shop_espada_lendaria': 'hub/items/espada_lendaria.png',
    'shop_espada_quantica': 'hub/items/espada_quantica.png',
  };

  @override
  Future<void> onLoad() async {
    for (final entry in _kSwordAssets.entries) {
      try {
        final image = await Flame.images.load(entry.value);
        _sprites[entry.key] = Sprite(image);
      } catch (_) {}
    }
  }

  @override
  void render(Canvas canvas) {
    if (player.isRespawning) return;
    final equippedId = HubInventoryService.instance.equippedSwordId;
    if (equippedId == null) return;
    final sprite = _sprites[equippedId];
    if (sprite == null) return;

    final s = player.displayScale;
    final facingLeft = player.facing == PlayerFacing.west;
    final attacking = player.attack.isAttacking;
    final isSecondSwing = player.attack.swing == SwordSwing.second;

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }

    if (attacking) {
      // Empunhada à frente do corpo durante o golpe, rotacionando conforme a fase do ataque.
      final double angle;
      final double ox;
      final double oy;
      if (player.attack.inWindup) {
        angle = isSecondSwing ? 1.15 : -1.05;
        ox = 12 * s;
        oy = -62 * s;
      } else if (player.attack.isHitboxActive) {
        angle = isSecondSwing ? -0.35 : 0.72;
        ox = 38 * s;
        oy = -56 * s;
      } else {
        angle = isSecondSwing ? -0.85 : 1.05;
        ox = 26 * s;
        oy = -48 * s;
      }
      final drawSize = 56 * s;
      canvas.translate(ox, oy);
      canvas.rotate(angle);
      sprite.render(
        canvas,
        position: Vector2(-drawSize * 0.5, -drawSize * 0.5),
        size: Vector2.all(drawSize),
        overridePaint: _paint,
      );
    } else {
      // Presa diagonalmente nas costas/cintura enquanto corre, pula ou descansa.
      final drawSize = 44 * s;
      canvas.translate(-14 * s, -54 * s);
      canvas.rotate(-0.55);
      sprite.render(
        canvas,
        position: Vector2(-drawSize * 0.5, -drawSize * 0.5),
        size: Vector2.all(drawSize),
        overridePaint: _paint,
      );
    }

    canvas.restore();
  }
}
