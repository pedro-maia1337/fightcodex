import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextStyle;

import '../../../shared/player/player.dart';
import '../logica_fx_config.dart';
import 'for_fireball.dart';
import 'while_ground_wave.dart';

enum GuardianMotion {
  idle,
  walking,
  ifElseWindup,
  ifElseStrike,
  ifElseRecovery,
  forWindup,
  forFiring,
  forRecovery,
  whileWindup,
  whileFiring,
  whileRecovery,
  hurt,
  dying,
  dead,
}

/// Momentos do combate que a câmera e os efeitos precisam ouvir.
enum GuardianEvent {
  ifElseWindup,
  ifElseImpact,
  forWindup,
  forShot,
  forImpact,
  whileWindup,
  whilePulse,
  waveImpact,
  attackEnd,
  enrage,
  deathStart,
  deathCrack,
  deathFinal,
}

typedef GuardianEventListener =
    void Function(GuardianEvent event, Vector2 at);

/// Sentinela do Fluxo. O golpe if/else escolhe um lado e mantém essa escolha
/// até o impacto, dando ao jogador tempo para sair da área marcada.
class LogicGuardian extends PositionComponent {
  LogicGuardian({
    required super.position,
    required this.player,
    required this.onDefeated,
    this.arenaWidth = 1672,
    this.arenaLeft = 0,
    this.stationary = false,
    this.surfaceYAt,
    this.onEvent,
    this.onWaveTravel,
  }) : super(size: Vector2(420, 280), anchor: Anchor.bottomCenter);

  final Player player;
  final void Function() onDefeated;
  final double arenaWidth;
  final double arenaLeft;
  final bool stationary;
  final double? Function(double x)? surfaceYAt;
  double exposureRemaining = 0;
  bool codeShieldActive = false;
  bool orbSequenceActive = false;
  bool orbExhausted = false;
  void Function(double dt)? codeCombatUpdate;
  String? codeAttackLabel;
  String? codeVariableLabel;
  int codeHammerIndex = 0;
  bool get exposed => !codeShieldActive && (!stationary || exposureRemaining > 0);
  final GuardianEventListener? onEvent;

  /// Posição x de cada onda do while enquanto ela corre pelo chão.
  final void Function(double x)? onWaveTravel;

  /// Falso durante a abertura: a Sentinela respira mas não age.
  bool engaged = true;

  /// Abaixo da metade da vida o fluxo acelera: recargas mais curtas.
  bool enraged = false;
  static const enragedCooldownFactor = 0.72;

  static const maxHp = 60;
  static const detectionRange = 520.0;
  static const stoppingDistance = 180.0;
  static const walkSpeed = 85.0;
  static const hurtDuration = 0.42;
  static const deathDuration = 1.8;
  static const ifElseWindupDuration = 0.70;
  static const ifElseStrikeDuration = 0.24;
  static const ifElseRecoveryDuration = 0.55;
  static const ifElseCooldown = 1.4;
  static const ifElseReach = 260.0;
  static const forMinRange = 180.0;
  static const forMaxRange = 560.0;
  static const forWindupDuration = 0.58;
  static const forShotInterval = 0.34;
  static const forShotCount = 3;
  static const forFiringDuration = 0.92;
  static const forRecoveryDuration = 0.48;
  static const whileWindupDuration = 0.75;
  static const whileWaveInterval = 0.29;
  static const whileWaveCount = 4;
  static const whileFiringDuration = 1.10;
  static const whileRecoveryDuration = 0.52;

  int hp = maxHp;
  bool get isDefeated => hp == 0;
  GuardianMotion motionState = GuardianMotion.idle;
  Rect get hurtbox => Rect.fromCenter(
    center: Offset(position.x, position.y - 125),
    width: 180,
    height: 240,
  );

  late final Sprite _idleSprite;
  late final Sprite _walkASprite;
  late final Sprite _walkBSprite;
  late final Sprite _hurtASprite;
  late final Sprite _hurtBSprite;
  late final Sprite _deathASprite;
  late final Sprite _deathBSprite;
  late final Sprite _deathCSprite;
  late final Sprite _ifElseWindupSprite;
  late final Sprite _ifElseStrikeSprite;
  late final Sprite _forCannonSprite;
  late final List<Sprite> _forFireballFrames;
  late final List<Sprite> _forFlameTrailFrames;
  late final List<Sprite> _forEmberTrailFrames;
  late final List<Sprite> _forReleaseFrames;
  late final List<Sprite> _forImpactFrames;
  late final Sprite _whileWindupSprite;
  late final Sprite _whileLiftSprite;
  late final Sprite _whileSwingSprite;
  late final Sprite _whileChannelSprite;
  late final Sprite _whileImpactSprite;
  late final List<Sprite> _whileBurstFrames;
  late final List<Sprite> _whileWaveFrames;
  late final List<Sprite> _whileHitFrames;
  bool _spritesLoaded = false;

  List<Sprite> get forFireballFrames => _spritesLoaded ? _forFireballFrames : const [];
  List<Sprite> get forFlameTrailFrames => _spritesLoaded ? _forFlameTrailFrames : const [];
  List<Sprite> get forReleaseFrames => _spritesLoaded ? _forReleaseFrames : const [];
  List<Sprite> get forImpactFrames => _spritesLoaded ? _forImpactFrames : const [];
  List<Sprite> get whileBurstFrames => _spritesLoaded ? _whileBurstFrames : const [];
  List<Sprite> get whileWaveFrames => _spritesLoaded ? _whileWaveFrames : const [];
  List<Sprite> get whileHitFrames => _spritesLoaded ? _whileHitFrames : const [];
  double _time = 0;
  double _walkClock = 0;
  double _hurtClock = 0;
  double _deathClock = 0;
  double _flash = 0;
  double _hurtAge = 1;
  double _attackClock = 0;
  double _attackCooldown = 1.4;
  bool _strikeConnected = false;
  int _nextAttack = 0; // if/else, for, while
  int _forShotsFired = 0;
  int _whileWavesFired = 0;
  double _forTargetX = 0;
  double _forTargetY = 0;
  double _muzzleFlash = 0;
  int _facing = -1;
  int _attackDirection = -1;
  double _recoil = 0;
  double _recoilDirection = 0;
  int _deathCracks = 0;

  double get animationTime => _time;
  double get impactProgress => (_hurtAge / 0.3).clamp(0.0, 1.0);
  bool get windingUp => motionState == GuardianMotion.ifElseWindup ||
      motionState == GuardianMotion.forWindup ||
      motionState == GuardianMotion.whileWindup;
  int get facingDirection => _facing;
  int get attackDirection => _attackDirection;
  int get forShotsFired => _forShotsFired;
  int get whileWavesFired => _whileWavesFired;
  // 0 repouso, 1 prepara, 2 ergue, 3 desce, 4 impacto, 5 canaliza.
  int get whilePoseFrame {
    if (motionState == GuardianMotion.whileWindup) {
      if (_attackClock < 0.12) return 0;
      if (_attackClock < 0.30) return 1;
      if (_attackClock < 0.60) return 2;
      return 3;
    }
    if (motionState == GuardianMotion.whileFiring) {
      final phase = _attackClock % whileWaveInterval;
      if (phase < 0.06) return 4;
      if (phase < 0.12) return 5;
      if (phase < 0.17) return 1;
      if (phase < 0.23) return 2;
      return 3;
    }
    if (motionState == GuardianMotion.whileRecovery) {
      if (_attackClock < 0.12) return 5;
      if (_attackClock < 0.31) return 1;
      return 0;
    }
    return -1;
  }

  @override
  Future<void> onLoad() async {
    _idleSprite = await Sprite.load('phases/logica/boss/sentinel-idle.png');
    _walkASprite = await Sprite.load('phases/logica/boss/sentinel-walk-a.png');
    _walkBSprite = await Sprite.load('phases/logica/boss/sentinel-walk-b.png');
    _hurtASprite = await Sprite.load('phases/logica/boss/sentinel-hurt-a.png');
    _hurtBSprite = await Sprite.load('phases/logica/boss/sentinel-hurt-b.png');
    _deathASprite = await Sprite.load('phases/logica/boss/sentinel-death-a.png');
    _deathBSprite = await Sprite.load('phases/logica/boss/sentinel-death-b.png');
    _deathCSprite = await Sprite.load('phases/logica/boss/sentinel-death-c.png');
    _ifElseWindupSprite = await Sprite.load('phases/logica/boss/sentinel-ifelse-windup.png');
    _ifElseStrikeSprite = await Sprite.load('phases/logica/boss/sentinel-ifelse-strike.png');
    _forCannonSprite = await Sprite.load('phases/logica/boss/sentinel-for-cannon.png');
    _forFireballFrames = forAttackFrames(
      (await Sprite.load('phases/logica/boss/for-fireball-8frames.png')).image,
    );
    _forFlameTrailFrames = forAttackFrames(
      (await Sprite.load('phases/logica/boss/for-trail-flame-8frames.png')).image,
    );
    _forEmberTrailFrames = forAttackFrames(
      (await Sprite.load('phases/logica/boss/for-trail-embers-8frames.png')).image,
    );
    _forReleaseFrames = _forFireballFrames.take(3).toList();
    _forImpactFrames = forAttackFrames(
      (await Sprite.load('phases/logica/boss/for-impact-8frames.png')).image,
    );
    _whileWindupSprite = await Sprite.load('phases/logica/boss/sentinel-while-windup.png');
    _whileLiftSprite = await Sprite.load('phases/logica/boss/sentinel-while-lift.png');
    _whileSwingSprite = await Sprite.load('phases/logica/boss/sentinel-while-swing.png');
    _whileChannelSprite = await Sprite.load('phases/logica/boss/sentinel-while-channel.png');
    _whileImpactSprite = await Sprite.load('phases/logica/boss/sentinel-while-impact.png');
    _whileBurstFrames = whileAttackFrames(
      (await Sprite.load('phases/logica/boss/while-bomb-burst-8frames.png')).image,
    );
    _whileWaveFrames = whileAttackFrames(
      (await Sprite.load('phases/logica/boss/while-ground-wave-8frames.png')).image,
    );
    _whileHitFrames = whileAttackFrames(
      (await Sprite.load('phases/logica/boss/while-hit-splash-8frames.png')).image,
    );
    _spritesLoaded = true;
    await add(RectangleHitbox(
      position: Vector2(120, 35),
      size: Vector2(180, 240),
      collisionType: CollisionType.passive,
    ));
  }

  bool takeDamage(int amount) {
    if (isDefeated || amount <= 0) return false;
    hp = math.max(0, hp - amount);
    _flash = 0.15;
    _hurtAge = 0;
    if (isDefeated) {
      motionState = GuardianMotion.dying;
      _deathClock = 0;
      _deathCracks = 0;
      _emit(GuardianEvent.deathStart, corePosition);
      return true;
    }
    if (!enraged && hp <= maxHp / 2) {
      enraged = true;
      _emit(GuardianEvent.enrage, corePosition);
    }
    if (motionState != GuardianMotion.hurt &&
        motionState != GuardianMotion.ifElseWindup &&
        motionState != GuardianMotion.ifElseStrike &&
        motionState != GuardianMotion.ifElseRecovery &&
        motionState != GuardianMotion.forWindup &&
        motionState != GuardianMotion.forFiring &&
        motionState != GuardianMotion.forRecovery &&
        motionState != GuardianMotion.whileWindup &&
        motionState != GuardianMotion.whileFiring &&
        motionState != GuardianMotion.whileRecovery) {
      // Golpes repetidos não reiniciam a reação nem interrompem o ataque.
      motionState = GuardianMotion.hurt;
      _hurtClock = 0;
    }
    return true;
  }

  bool receiveSwordHit(int amount, {required double direction, bool heavy = false}) {
    if (!exposed) return false;
    if (!takeDamage(amount)) return false;
    _recoil = heavy ? 0.22 : 0.14;
    _recoilDirection = direction * (heavy ? 12 : 7);
    return true;
  }

  /// O cristal do peito, em coordenadas do mundo.
  Vector2 get corePosition => Vector2(
    position.x + _coreLocalX - size.x / 2,
    position.y - size.y + _coreLocalY,
  );

  static const double _coreLocalX = 210;
  static const double _coreLocalY = 140;

  /// Boca do canhão do for, em coordenadas do mundo.
  Vector2 get muzzlePosition =>
      Vector2(position.x + _attackDirection * 148, position.y - 106);

  void _emit(GuardianEvent event, Vector2 at) => onEvent?.call(event, at);

  /// Permite que ataques de código (`for`, `if/else`, `while`) disparem
  /// câmera, hit-stop, tremores e efeitos do `LogicDuelDirector`.
  void emitEvent(GuardianEvent event, Vector2 at) => _emit(event, at);

  double get _cooldown =>
      enraged ? ifElseCooldown * enragedCooldownFactor : ifElseCooldown;

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    _hurtAge += dt;
    _flash = math.max(0, _flash - dt);
    _muzzleFlash = math.max(0, _muzzleFlash - dt);
    _recoil = math.max(0, _recoil - dt);
    exposureRemaining = math.max(0, exposureRemaining - dt);

    if (motionState == GuardianMotion.dying) {
      _deathClock += dt;
      // Rachaduras de luz em intervalos, cada vez mais próximas.
      final crackAt = 0.25 + _deathCracks * (0.34 - _deathCracks * 0.03);
      if (_deathCracks < 5 && _deathClock >= crackAt) {
        _deathCracks++;
        final spread = Vector2(
          (_deathCracks.isEven ? 1 : -1) * (20.0 + _deathCracks * 12),
          -40.0 + _deathCracks * 18,
        );
        _emit(GuardianEvent.deathCrack, corePosition + spread);
      }
      if (_deathClock >= deathDuration) {
        motionState = GuardianMotion.dead;
        _emit(GuardianEvent.deathFinal, corePosition);
        onDefeated();
      }
      return;
    }
    if (motionState == GuardianMotion.dead) return;
    if (!engaged) {
      motionState = GuardianMotion.idle;
      return;
    }

    if (codeCombatUpdate != null) {
      _attackClock += dt;
      if (motionState == GuardianMotion.hurt) {
        _hurtClock += dt;
        if (_hurtClock >= hurtDuration) motionState = GuardianMotion.idle;
      }
      codeCombatUpdate!(dt);
      return;
    }

    // O tempo até o próximo golpe também avança durante a reação de dano.
    _attackCooldown = math.max(0, _attackCooldown - dt);

    if (motionState == GuardianMotion.hurt) {
      _hurtClock += dt;
      if (_hurtClock < hurtDuration) return;
      motionState = GuardianMotion.idle;
    }

    if (motionState == GuardianMotion.ifElseWindup ||
        motionState == GuardianMotion.ifElseStrike ||
        motionState == GuardianMotion.ifElseRecovery) {
      _updateIfElse(dt);
      return;
    }
    if (motionState == GuardianMotion.forWindup ||
        motionState == GuardianMotion.forFiring ||
        motionState == GuardianMotion.forRecovery) {
      _updateFor(dt);
      return;
    }
    if (motionState == GuardianMotion.whileWindup ||
        motionState == GuardianMotion.whileFiring ||
        motionState == GuardianMotion.whileRecovery) {
      _updateWhile(dt);
      return;
    }

    if (player.isDefeated) {
      motionState = GuardianMotion.idle;
      return;
    }

    final delta = player.position.x - position.x;
    if (delta.abs() > 1) _facing = delta < 0 ? -1 : 1;

    if (_attackCooldown == 0 &&
        delta.abs() >= (stationary ? 0 : 55) &&
        delta.abs() <= (stationary ? 1200 : forMaxRange) &&
        (player.position.y - position.y).abs() <= (stationary ? 300 : 120)) {
      _attackDirection = _facing;
      _attackClock = 0;
      final close = delta.abs() <= ifElseReach &&
          (player.position.y - position.y).abs() <= 120;
      if (_nextAttack == 2 && (!stationary || close)) {
        _whileWavesFired = 0;
        motionState = GuardianMotion.whileWindup;
        _emit(GuardianEvent.whileWindup, _whileOrigin);
      } else if ((stationary && !close) ||
          (delta.abs() >= forMinRange &&
          (_nextAttack == 1 || delta.abs() > ifElseReach))) {
        _forTargetX = player.position.x;
        _forTargetY = player.position.y - 48;
        _forShotsFired = 0;
        motionState = GuardianMotion.forWindup;
        _emit(GuardianEvent.forWindup, muzzlePosition);
      } else {
        _strikeConnected = false;
        motionState = GuardianMotion.ifElseWindup;
        _emit(GuardianEvent.ifElseWindup, _ifElseImpactPoint);
      }
      return;
    }

    if (!stationary && delta.abs() > stoppingDistance && delta.abs() <= detectionRange) {
      motionState = GuardianMotion.walking;
      final step = math.min(walkSpeed * dt, delta.abs() - stoppingDistance);
      position.x = (position.x + _facing * step).clamp(arenaLeft + 210, arenaWidth - 210);
      _walkClock += dt;
    } else {
      motionState = GuardianMotion.idle;
      _walkClock = 0;
    }
  }

  void setIfElsePose(GuardianMotion pose) {
    orbExhausted = false;
    exposureRemaining = 0;
    _attackClock = 0;
    if (pose == GuardianMotion.ifElseWindup || pose == GuardianMotion.forWindup) {
      _facing = player.position.x < position.x ? -1 : 1;
      _attackDirection = _facing;
    }
    motionState = pose;
  }

  void prepareOrbSequence() {
    orbExhausted = false;
    codeShieldActive = false;
    exposureRemaining = 0;
    _attackClock = 0;
    motionState = GuardianMotion.forWindup;
  }

  void finishOrbSequence(double duration) {
    finishCodeAttack(counterattack: duration);
    orbExhausted = true;
  }

  /// Usa os mesmos sprites e eventos do combate original.
  void prepareCodeShot({required String label, required String variable, bool resetCounter = false}) {
    codeAttackLabel = label;
    codeVariableLabel = variable;
    _attackDirection = player.position.x < position.x ? -1 : 1;
    _facing = _attackDirection;
    _forTargetX = player.position.x;
    _forTargetY = player.position.y - 48;
    if (resetCounter) _forShotsFired = 0;
    _attackClock = 0;
    motionState = GuardianMotion.forWindup;
    _emit(GuardianEvent.forWindup, muzzlePosition);
  }

  void fireCodeShot() {
    motionState = GuardianMotion.forFiring;
    _attackClock = 0;
    _fireForShot();
  }

  void prepareCodeHammer(int index, Rect bridge) {
    codeHammerIndex = index;
    codeAttackLabel = 'for · martelada ${index + 1}/3';
    codeVariableLabel = 'i=$index';
    _attackDirection = bridge.center.dx == position.x
        ? (player.position.x < position.x ? -1 : 1)
        : (bridge.center.dx < position.x ? -1 : 1);
    _facing = _attackDirection;
    _attackClock = 0;
    motionState = GuardianMotion.ifElseWindup;
    _emit(GuardianEvent.ifElseWindup, Vector2(bridge.center.dx, bridge.top));
  }

  void impactCodeHammer(Rect bridge) {
    _attackClock = 0;
    motionState = GuardianMotion.ifElseStrike;
    _emit(GuardianEvent.ifElseImpact, Vector2(bridge.center.dx, bridge.top));
    if (player.position.x >= bridge.left - 12 && player.position.x <= bridge.right + 12 &&
        (player.position.y - bridge.top).abs() <= 65 && !player.isDefeated) {
      if (player.takeCombatDamage(1, reason: 'martelada $codeHammerIndex')) {
        player.stagger(direction: _attackDirection.toDouble());
      }
    }
  }

  void finishCodeAttack({double counterattack = 0}) {
    exposureRemaining = counterattack;
    motionState = counterattack > 0 ? GuardianMotion.ifElseRecovery : GuardianMotion.idle;
    _attackClock = 0;
    _emit(GuardianEvent.attackEnd, corePosition);
  }

  void _updateIfElse(double dt) {
    _attackClock += dt;
    if (motionState == GuardianMotion.ifElseWindup) {
      if (_attackClock >= ifElseWindupDuration) {
        _attackClock -= ifElseWindupDuration;
        motionState = GuardianMotion.ifElseStrike;
        _emit(GuardianEvent.ifElseImpact, _ifElseImpactPoint);
        _tryIfElseHit();
      }
      return;
    }
    if (motionState == GuardianMotion.ifElseStrike) {
      _tryIfElseHit();
      if (_attackClock >= ifElseStrikeDuration) {
        _attackClock -= ifElseStrikeDuration;
        motionState = GuardianMotion.ifElseRecovery;
        if (stationary && !_strikeConnected) exposureRemaining = 3.2;
      }
      return;
    }
    if (_attackClock >= (stationary && !_strikeConnected ? 2.6 : ifElseRecoveryDuration)) {
      _attackClock = 0;
      _attackCooldown = _cooldown;
      _nextAttack = 1;
      motionState = GuardianMotion.idle;
      _emit(GuardianEvent.attackEnd, corePosition);
    }
  }

  void _updateFor(double dt) {
    _attackClock += dt;
    if (motionState == GuardianMotion.forWindup) {
      if (_attackClock >= forWindupDuration) {
        _attackClock -= forWindupDuration;
        motionState = GuardianMotion.forFiring;
        _fireForShot();
      }
      return;
    }
    if (motionState == GuardianMotion.forFiring) {
      while (_forShotsFired < forShotCount &&
          _attackClock >= _forShotsFired * forShotInterval) {
        _fireForShot();
      }
      if (_attackClock >= forFiringDuration) {
        _attackClock -= forFiringDuration;
        motionState = GuardianMotion.forRecovery;
        if (stationary) exposureRemaining = 1.8;
      }
      return;
    }
    if (_attackClock >= forRecoveryDuration) {
      _attackClock = 0;
      _attackCooldown = _cooldown;
      _nextAttack = 2;
      motionState = GuardianMotion.idle;
      _emit(GuardianEvent.attackEnd, corePosition);
    }
  }

  void _updateWhile(double dt) {
    _attackClock += dt;
    if (motionState == GuardianMotion.whileWindup) {
      if (_attackClock >= whileWindupDuration) {
        _attackClock -= whileWindupDuration;
        motionState = GuardianMotion.whileFiring;
        _fireWhileWave();
      }
      return;
    }
    if (motionState == GuardianMotion.whileFiring) {
      while (_whileWavesFired < whileWaveCount &&
          _attackClock >= _whileWavesFired * whileWaveInterval) {
        _fireWhileWave();
      }
      if (_attackClock >= whileFiringDuration) {
        _attackClock -= whileFiringDuration;
        motionState = GuardianMotion.whileRecovery;
        if (stationary) exposureRemaining = 2.2;
      }
      return;
    }
    if (_attackClock >= whileRecoveryDuration) {
      _attackClock = 0;
      _attackCooldown = _cooldown;
      _nextAttack = 0;
      motionState = GuardianMotion.idle;
      _emit(GuardianEvent.attackEnd, corePosition);
    }
  }

  Vector2 get _whileOrigin =>
      Vector2(position.x + _attackDirection * 125, position.y);

  Vector2 get _ifElseImpactPoint =>
      Vector2(position.x + _attackDirection * 160, position.y - 12);

  void _fireWhileWave() {
    _whileWavesFired++;
    final origin = _whileOrigin;
    _emit(GuardianEvent.whilePulse, origin.clone());
    if (_whileWavesFired == 1) {
      parent?.add(WhileGroundBurst(
        position: origin.clone(),
        frames: _whileBurstFrames,
      ));
    }
    parent?.add(WhileGroundWave(
      position: origin,
      frames: _whileWaveFrames,
      impactFrames: _whileHitFrames,
      player: player,
      direction: _attackDirection,
      arenaWidth: arenaWidth,
      isBossDefeated: () => isDefeated,
      onTravel: onWaveTravel,
      onImpact: (at) => _emit(GuardianEvent.waveImpact, at),
      surfaceYAt: surfaceYAt,
    ));
  }

  void _fireForShot() {
    _forShotsFired++;
    _muzzleFlash = 0.13;
    final origin = muzzlePosition;
    _emit(GuardianEvent.forShot, origin.clone());
    final aim = Vector2(_forTargetX - origin.x, _forTargetY - origin.y);
    final velocity = aim.normalized() * 430;
    parent?.add(ForFireballRelease(
      position: origin.clone(),
      frames: _forReleaseFrames,
    ));
    parent?.add(ForFireball(
      position: origin,
      velocity: velocity,
      frames: _forFireballFrames,
      flameTrailFrames: _forFlameTrailFrames,
      emberTrailFrames: _forEmberTrailFrames,
      impactFrames: _forImpactFrames,
      player: player,
      isBossDefeated: () => isDefeated,
      arenaWidth: arenaWidth,
      groundY: position.y,
      direction: _attackDirection,
      onImpact: (at) => _emit(GuardianEvent.forImpact, at),
      surfaceYAt: surfaceYAt,
    ));
  }

  void _tryIfElseHit() {
    if (_strikeConnected || player.isDefeated) return;
    final forward = (player.position.x - position.x) * _attackDirection;
    final height = position.y - player.position.y;
    if (forward < (stationary ? -25 : 50) ||
        forward > ifElseReach ||
        height < -20 ||
        height > 125) {
      return;
    }
    if (player.takeCombatDamage(1, reason: 'golpe if/else')) {
      _strikeConnected = true;
      player.stagger(direction: _attackDirection.toDouble());
    }
  }

  Sprite get _currentSprite {
    if (orbExhausted && !isDefeated) {
      return (_time * 3).floor().isEven ? _hurtASprite : _hurtBSprite;
    }
    if (whilePoseFrame >= 0) {
      return switch (whilePoseFrame) {
        1 => _whileWindupSprite,
        2 => _whileLiftSprite,
        3 => _whileSwingSprite,
        4 => _whileImpactSprite,
        5 => _whileChannelSprite,
        _ => _idleSprite,
      };
    }
    if (motionState == GuardianMotion.forWindup ||
        motionState == GuardianMotion.forFiring ||
        motionState == GuardianMotion.forRecovery) {
      return _forCannonSprite;
    }
    if (motionState == GuardianMotion.ifElseWindup) {
      return _ifElseWindupSprite;
    }
    if (motionState == GuardianMotion.ifElseStrike) {
      return _ifElseStrikeSprite;
    }
    if (motionState == GuardianMotion.ifElseRecovery) {
      return _attackClock < 0.18 ? _ifElseStrikeSprite : _idleSprite;
    }
    if (motionState == GuardianMotion.hurt) {
      return _hurtClock < 0.13 ? _hurtASprite : _hurtBSprite;
    }
    if (motionState == GuardianMotion.dying) {
      if (_deathClock < 0.40) return _deathASprite;
      if (_deathClock < 0.90) return _deathBSprite;
      return _deathCSprite;
    }
    if (motionState == GuardianMotion.dead) return _deathCSprite;
    if (motionState == GuardianMotion.idle) return _idleSprite;
    return switch ((_walkClock / 0.15).floor() % 4) {
      0 => _walkASprite,
      2 => _walkBSprite,
      _ => _idleSprite,
    };
  }


  // -------------------------------------------------------------------------
  // Render. Coordenadas locais: os pés ficam em (210, 280).
  // -------------------------------------------------------------------------

  final Paint _glowPaint = Paint()..blendMode = BlendMode.plus;
  final Paint _fillPaint = Paint();
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;

  static final TextPaint _ifLabel = _label(logicAmberHot);
  static final TextPaint _elseLabel = _label(const Color(0x9973D9E0));

  static TextPaint _label(Color color) => TextPaint(
    style: TextStyle(
      fontFamily: 'PressStart2P',
      fontSize: 13,
      color: color,
      shadows: const [Shadow(color: Color(0xFF07020D), offset: Offset(2, 2))],
    ),
  );

  void _glow(Canvas canvas, Offset at, double radius, Color color, double alpha,
      {double squash = 1}) {
    if (alpha <= 0.005 || radius <= 0) return;
    _glowPaint.shader = Gradient.radial(Offset.zero, radius, [
      color.withValues(alpha: alpha.clamp(0.0, 1.0)),
      color.withValues(alpha: (alpha * 0.32).clamp(0.0, 1.0)),
      color.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(1, squash)
      ..drawCircle(Offset.zero, radius, _glowPaint)
      ..restore();
  }

  @override
  void render(Canvas canvas) {
    _renderAura(canvas);
    if (motionState == GuardianMotion.ifElseWindup) {
      _renderIfElseWarning(canvas);
    }
    if (motionState == GuardianMotion.whileWindup ||
        motionState == GuardianMotion.whileFiring) {
      _renderWhileGroundCharge(canvas);
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(210, 277),
        width: motionState == GuardianMotion.dead ? 320 : 230,
        height: 17,
      ),
      _fillPaint..color = const Color(0x77070915),
    );

    final walking = motionState == GuardianMotion.walking;
    final bob = walking
        ? math.sin(_walkClock * math.pi / 0.30).abs() * 3.5
        : motionState == GuardianMotion.idle
            ? math.sin(_time * 2.2) * 1.8
            : 0.0;
    final lean = walking ? math.sin(_walkClock * math.pi / 0.30) * 0.018 : 0.0;
    final paint = Paint()..filterQuality = FilterQuality.none;
    if (_flash > 0) {
      paint.colorFilter = const ColorFilter.mode(
        Color(0x99CCFCFF), BlendMode.srcATop,
      );
    } else if (windingUp) {
      // Um brilho quente sobe pelo corpo enquanto o golpe carrega.
      final heat = math.sin(_time * 18).abs() * 0.18;
      paint.colorFilter = ColorFilter.mode(
        logicAmber.withValues(alpha: heat),
        BlendMode.srcATop,
      );
    }

    canvas.save();
    canvas.translate(210, 290 - bob);
    if (_recoil > 0) {
      final k = _recoil / 0.22;
      canvas.translate(_recoilDirection * k * k, 0);
    }
    if (motionState == GuardianMotion.dying) {
      final tremble = 2 + _deathClock * 3;
      canvas.translate(
        math.sin(_time * 61) * tremble,
        math.cos(_time * 47) * tremble * 0.4,
      );
    }
    if (motionState == GuardianMotion.forFiring) {
      canvas.translate(-_attackDirection * 5 * (_muzzleFlash / 0.13), 0);
    }
    if (whilePoseFrame == 4) {
      // Compressão curta no exato quadro em que a onda sai do punho.
      canvas.scale(1.035, 0.955);
    } else if (whilePoseFrame == 2) {
      canvas.scale(0.99, 1.015);
    }
    if (_facing > 0) canvas.scale(-1, 1);
    canvas.rotate(lean);
    _currentSprite.render(
      canvas,
      position: Vector2(-210, -280 + (whilePoseFrame == 3 ? 8 : 0)),
      size: size,
      overridePaint: paint,
    );
    canvas.restore();

    _renderCore(canvas);
    if (motionState == GuardianMotion.ifElseStrike) {
      _renderIfElseImpact(canvas);
    }
    if (_muzzleFlash > 0 && motionState == GuardianMotion.forFiring) {
      _renderForMuzzleFlash(canvas);
    } else if (motionState == GuardianMotion.forWindup) {
      _renderForCharge(canvas);
    }
    if (motionState == GuardianMotion.dying) {
      _renderDeathLight(canvas);
    }
  }

  /// Aura atrás do corpo: um respiro âmbar, ciano-magma quando enfurecida.
  void _renderAura(Canvas canvas) {
    if (motionState == GuardianMotion.dead) return;
    final breathe = 0.5 + 0.5 * math.sin(_time * (enraged ? 4.2 : 1.6));
    final base = enraged ? 0.32 : 0.16;
    _glow(
      canvas,
      const Offset(210, 160),
      170 + 18 * breathe,
      enraged ? logicMagma : logicAmber,
      base + 0.1 * breathe,
      squash: 0.9,
    );
    if (enraged) {
      _glow(canvas, const Offset(210, 150), 120, logicCyan, 0.12 + 0.1 * breathe);
    }
  }

  /// O cristal do peito pulsa; carrega forte antes de cada golpe.
  void _renderCore(Canvas canvas) {
    if (motionState == GuardianMotion.dead) return;
    final at = Offset(_coreLocalX, _coreLocalY + (whilePoseFrame == 3 ? 8 : 0));
    final charge = windingUp ? (_attackClock / 0.7).clamp(0.0, 1.0) : 0.0;
    final pulse = 0.5 + 0.5 * math.sin(_time * (enraged ? 7 : 3.4));
    // Luz larga e suave: as poses não deixam o cristal sempre no mesmo
    // pixel, então o brilho banha o peito em vez de marcar um ponto.
    _glow(
      canvas,
      at,
      48 + 12 * pulse + 34 * charge,
      enraged ? logicCyanHot : logicCyan,
      0.16 + 0.1 * pulse + 0.32 * charge,
    );
  }

  void _renderWhileGroundCharge(Canvas canvas) {
    final progress = motionState == GuardianMotion.whileWindup
        ? (_attackClock / whileWindupDuration).clamp(0.0, 1.0)
        : 1.0;
    final foot = Offset(210 + _attackDirection * 125, 272);
    final width = 95 + progress * 155;
    _glow(canvas, foot, width * 0.7, logicCyan, 0.25 + 0.4 * progress,
        squash: 0.22);
    canvas.drawOval(
      Rect.fromCenter(center: foot, width: width, height: 10 + progress * 9),
      _fillPaint
        ..color = Color.fromARGB((65 + 95 * progress).round(), 42, 241, 231),
    );
    // Faixa de perigo apontando para onde as ondas vão correr.
    final lane = Rect.fromLTWH(
      _attackDirection > 0 ? foot.dx : foot.dx - 520 * progress,
      262,
      520 * progress,
      14,
    );
    _glowPaint.shader = Gradient.linear(
      Offset(foot.dx, 0),
      Offset(foot.dx + _attackDirection * 520, 0),
      [
        logicCyan.withValues(alpha: 0.4 * progress),
        logicCyan.withValues(alpha: 0),
      ],
    );
    canvas.drawRect(lane, _glowPaint);
    final line = _strokePaint
      ..color = Color.fromARGB((100 + 135 * progress).round(), 113, 255, 250)
      ..strokeWidth = 2 + progress * 2;
    for (var i = 0; i < 4; i++) {
      final x = foot.dx + _attackDirection * (28 + i * 47);
      final hop = math.sin(_time * 14 - i * 0.9).abs() * 5 * progress;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, 269 - hop), width: 16, height: 13),
        math.pi,
        math.pi,
        false,
        line,
      );
    }
    if (motionState == GuardianMotion.whileFiring) {
      final phase = _attackClock % whileWaveInterval;
      if (phase < 0.12) {
        final spread = phase / 0.12;
        canvas.drawOval(
          Rect.fromCenter(
            center: foot,
            width: 30 + 145 * spread,
            height: 8 + 25 * spread,
          ),
          _strokePaint
            ..color = Color.fromARGB((220 * (1 - spread)).round(), 148, 255, 250)
            ..strokeWidth = 4 * (1 - spread) + 1,
        );
        _glow(canvas, foot, 90 * (1 - spread) + 20, logicCyanHot,
            0.6 * (1 - spread), squash: 0.35);
      }
    }
  }

  void _renderForCharge(Canvas canvas) {
    final progress = (_attackClock / forWindupDuration).clamp(0.0, 1.0);
    final center = Offset(210 + _attackDirection * 148, 174);

    // Linha de mira tracejada até o alvo travado no início da sequência.
    final target = Offset(
      _forTargetX - position.x + 210,
      _forTargetY - position.y + 280,
    );
    final aim = target - center;
    final length = aim.distance;
    if (length > 1 && !orbSequenceActive) {
      final dir = aim / length;
      final dash = _strokePaint
        ..color = logicMagma.withValues(alpha: 0.25 + 0.5 * progress)
        ..strokeWidth = 2;
      final march = (_time * 160) % 24;
      for (var d = march; d < length; d += 24) {
        final a = center + dir * d;
        final b = center + dir * math.min(d + 12, length);
        canvas.drawLine(a, b, dash);
      }
      _strokePaint
        ..color = logicMagma.withValues(alpha: 0.5 + 0.4 * progress)
        ..strokeWidth = 2;
      final r = 16 - 6 * progress;
      canvas
        ..drawCircle(target, r, _strokePaint)
        ..drawLine(target - Offset(r + 6, 0), target - Offset(r - 4, 0), _strokePaint)
        ..drawLine(target + Offset(r + 6, 0), target + Offset(r - 4, 0), _strokePaint);
    }

    _glow(canvas, center, 30 + 50 * progress, logicMagma, 0.3 + 0.5 * progress);
    final charge = _strokePaint
      ..color = Color.fromARGB((80 + progress * 145).round(), 77, 240, 247)
      ..strokeWidth = 2 + progress * 2;
    final radius = 12 + progress * 16;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      _time * 4,
      math.pi * 1.35,
      false,
      charge,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius + 7),
      -_time * 6,
      math.pi * 0.8,
      false,
      charge..strokeWidth = 1.5,
    );
    // Três marcas: uma por iteração do laço que vai disparar.
    for (var i = 0; i < forShotCount; i++) {
      final a = -math.pi / 2 + (i - 1) * 0.55;
      final lit = progress > (i + 1) / (forShotCount + 1);
      final pip = center + Offset(math.cos(a), math.sin(a)) * (radius + 14);
      canvas.drawCircle(
        pip,
        lit ? 3.5 : 2.5,
        _fillPaint..color = lit ? logicAmberHot : const Color(0x664DF0F7),
      );
    }
    canvas.drawCircle(
      center,
      5 + 8 * progress,
      _fillPaint
        ..color = Color.fromARGB((80 + progress * 155).round(), 255, 170, 53),
    );
  }

  void _renderForMuzzleFlash(Canvas canvas) {
    final intensity = _muzzleFlash / 0.13;
    final center = Offset(210 + _attackDirection * 148, 174);
    _glow(canvas, center, 70 * (0.6 + 0.4 * intensity), logicMagma, 0.9 * intensity);
    canvas.drawCircle(
      center,
      18 + 16 * (1 - intensity),
      _fillPaint..color = Color.fromARGB((110 * intensity).round(), 255, 133, 20),
    );
    canvas.drawCircle(
      center,
      10 + 9 * intensity,
      _fillPaint..color = Color.fromARGB((220 * intensity).round(), 255, 225, 119),
    );
    // Raios curtos saindo da boca do canhão.
    final ray = _strokePaint
      ..color = logicAmberHot.withValues(alpha: intensity)
      ..strokeWidth = 2.5 * intensity + 0.5;
    for (var i = -1; i <= 1; i++) {
      final a = (_attackDirection > 0 ? 0.0 : math.pi) + i * 0.45;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + dir * 14,
        center + dir * (30 + 26 * (1 - intensity)),
        ray,
      );
    }
  }

  void _renderIfElseWarning(Canvas canvas) {
    // A arena de pontes desenha a bifurcação real em IfElseAttack.
    // O indicador antigo usava só a direção do sprite, podendo apontar o lado errado.
    if (orbSequenceActive) return;
    final progress = (_attackClock / ifElseWindupDuration).clamp(0.0, 1.0);
    final side = _attackDirection;
    final target = Rect.fromCenter(
      center: Offset(210 + side * 160, 268),
      width: 210,
      height: 22,
    );
    final other = target.shift(Offset(-side * 320.0, 0));

    // O ramo "else" fica apagado: é o lado seguro.
    canvas.drawOval(
      other,
      _strokePaint
        ..color = const Color(0x5573D9E0)
        ..strokeWidth = 2,
    );
    _elseLabel.render(
      canvas,
      'else',
      Vector2(other.center.dx, 236),
      anchor: Anchor.center,
    );

    // O ramo "if" escolhido enche de fora para dentro até o impacto.
    final glow = _fillPaint
      ..color = Color.lerp(
        const Color(0x336EEDEB),
        const Color(0xAAFFC16A),
        progress,
      )!;
    canvas.drawOval(target, glow);
    _glow(canvas, target.center, 120 * (0.5 + 0.5 * progress), logicAmber,
        0.2 + 0.5 * progress, squash: 0.25);
    final danger = Rect.fromCenter(
      center: target.center,
      width: target.width * progress,
      height: target.height * progress,
    );
    canvas.drawOval(
      danger,
      _fillPaint..color = logicMagma.withValues(alpha: 0.35 + 0.3 * progress),
    );
    final outline = _strokePaint
      ..color = const Color(0xFFFFD17C)
      ..strokeWidth = 3;
    final inset = 18 * (1 - progress);
    for (final x in <double>[target.left + inset, target.right - inset]) {
      canvas.drawLine(Offset(x, 247), Offset(x, 267), outline);
    }
    final blink = progress > 0.7 && (_time * 16).floor().isEven;
    _ifLabel.render(
      canvas,
      blink ? 'if !' : 'if',
      Vector2(target.center.dx, 232 - 6 * progress),
      anchor: Anchor.center,
    );
  }

  void _renderIfElseImpact(Canvas canvas) {
    final progress = (_attackClock / ifElseStrikeDuration).clamp(0.0, 1.0);
    final center = Offset(210 + _attackDirection * 160, 264);
    _glow(canvas, center, 150 * (1 - progress * 0.5), logicAmberHot,
        0.85 * (1 - progress), squash: 0.4);
    final ring = _strokePaint
      ..color = Color.lerp(
        const Color(0xEFFFF0AA),
        const Color(0x00A7FDFF),
        progress,
      )!
      ..strokeWidth = 5 * (1 - progress) + 1;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: 35 + 150 * progress,
        height: 9 + 40 * progress,
      ),
      ring,
    );
    final spark = _strokePaint..color = const Color(0xFF8FF6F1);
    for (var i = 0; i < 4; i++) {
      final dx = (i - 1.5) * (18 + 16 * progress);
      final tip = Offset(
        center.dx + dx,
        center.dy - 15 - (i.isEven ? 15 : 27) * (1 - progress),
      );
      canvas.drawLine(
        Offset(center.dx + dx * 0.65, center.dy - 4),
        tip,
        spark..strokeWidth = 2 * (1 - progress),
      );
    }
  }

  /// Rachaduras de luz que escapam do núcleo enquanto a Sentinela cai.
  void _renderDeathLight(Canvas canvas) {
    final k = (_deathClock / deathDuration).clamp(0.0, 1.0);
    final core = Offset(_coreLocalX, _coreLocalY);
    _glow(canvas, core, 60 + 220 * k * k, logicCyanHot, 0.35 + 0.6 * k);
    final beam = _strokePaint
      ..color = logicCyanHot.withValues(alpha: 0.4 + 0.5 * k)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < _deathCracks; i++) {
      final a = -math.pi / 2 + (i - 2) * 0.62 + math.sin(i * 7.1) * 0.2;
      final len = 70 + 40 * k + i * 12;
      beam.strokeWidth = 3 + 5 * k;
      canvas.drawLine(
        core,
        core + Offset(math.cos(a), math.sin(a)) * len,
        beam,
      );
    }
    beam.strokeCap = StrokeCap.butt;
  }
}
