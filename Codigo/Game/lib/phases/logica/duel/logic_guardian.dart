import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';

import '../shared/player/player.dart';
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

/// Sentinela do Fluxo. O golpe if/else escolhe um lado e mantém essa escolha
/// até o impacto, dando ao jogador tempo para sair da área marcada.
class LogicGuardian extends PositionComponent {
  LogicGuardian({
    required super.position,
    required this.player,
    required this.onDefeated,
    this.arenaWidth = 1672,
  }) : super(size: Vector2(420, 280), anchor: Anchor.bottomCenter);

  final Player player;
  final void Function() onDefeated;
  final double arenaWidth;

  static const maxHp = 40;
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
    } else if (motionState != GuardianMotion.hurt &&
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
    return takeDamage(amount);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _time += dt;
    _hurtAge += dt;
    _flash = math.max(0, _flash - dt);
    _muzzleFlash = math.max(0, _muzzleFlash - dt);

    if (motionState == GuardianMotion.dying) {
      _deathClock += dt;
      if (_deathClock >= deathDuration) {
        motionState = GuardianMotion.dead;
        onDefeated();
      }
      return;
    }
    if (motionState == GuardianMotion.dead) return;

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
        delta.abs() >= 55 &&
        delta.abs() <= forMaxRange &&
        (player.position.y - position.y).abs() <= 120) {
      _attackDirection = _facing;
      _attackClock = 0;
      if (_nextAttack == 2) {
        _whileWavesFired = 0;
        motionState = GuardianMotion.whileWindup;
      } else if (delta.abs() >= forMinRange &&
          (_nextAttack == 1 || delta.abs() > ifElseReach)) {
        _forTargetX = player.position.x;
        _forTargetY = player.position.y - 48;
        _forShotsFired = 0;
        motionState = GuardianMotion.forWindup;
      } else {
        _strikeConnected = false;
        motionState = GuardianMotion.ifElseWindup;
      }
      return;
    }

    if (delta.abs() > stoppingDistance && delta.abs() <= detectionRange) {
      motionState = GuardianMotion.walking;
      final step = math.min(walkSpeed * dt, delta.abs() - stoppingDistance);
      position.x = (position.x + _facing * step).clamp(210, arenaWidth - 210);
      _walkClock += dt;
    } else {
      motionState = GuardianMotion.idle;
      _walkClock = 0;
    }
  }

  void _updateIfElse(double dt) {
    _attackClock += dt;
    if (motionState == GuardianMotion.ifElseWindup) {
      if (_attackClock >= ifElseWindupDuration) {
        _attackClock -= ifElseWindupDuration;
        motionState = GuardianMotion.ifElseStrike;
        _tryIfElseHit();
      }
      return;
    }
    if (motionState == GuardianMotion.ifElseStrike) {
      _tryIfElseHit();
      if (_attackClock >= ifElseStrikeDuration) {
        _attackClock -= ifElseStrikeDuration;
        motionState = GuardianMotion.ifElseRecovery;
      }
      return;
    }
    if (_attackClock >= ifElseRecoveryDuration) {
      _attackClock = 0;
      _attackCooldown = ifElseCooldown;
      _nextAttack = 1;
      motionState = GuardianMotion.idle;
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
      }
      return;
    }
    if (_attackClock >= forRecoveryDuration) {
      _attackClock = 0;
      _attackCooldown = ifElseCooldown;
      _nextAttack = 2;
      motionState = GuardianMotion.idle;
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
      }
      return;
    }
    if (_attackClock >= whileRecoveryDuration) {
      _attackClock = 0;
      _attackCooldown = ifElseCooldown;
      _nextAttack = 0;
      motionState = GuardianMotion.idle;
    }
  }

  void _fireWhileWave() {
    _whileWavesFired++;
    final origin = Vector2(position.x + _attackDirection * 125, position.y);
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
    ));
  }

  void _fireForShot() {
    _forShotsFired++;
    _muzzleFlash = 0.13;
    final origin = Vector2(position.x + _attackDirection * 148, position.y - 106);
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
    ));
  }

  void _tryIfElseHit() {
    if (_strikeConnected || player.isDefeated) return;
    final forward = (player.position.x - position.x) * _attackDirection;
    final height = position.y - player.position.y;
    if (forward < 50 ||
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

  @override
  void render(Canvas canvas) {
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
      Paint()..color = const Color(0x77070915),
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
    }

    canvas.save();
    canvas.translate(210, 290 - bob);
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
    if (motionState == GuardianMotion.ifElseStrike) {
      _renderIfElseImpact(canvas);
    }
    if (_muzzleFlash > 0 && motionState == GuardianMotion.forFiring) {
      _renderForMuzzleFlash(canvas);
    } else if (motionState == GuardianMotion.forWindup) {
      _renderForCharge(canvas);
    }
  }

  void _renderWhileGroundCharge(Canvas canvas) {
    final progress = motionState == GuardianMotion.whileWindup
        ? (_attackClock / whileWindupDuration).clamp(0.0, 1.0)
        : 1.0;
    final foot = Offset(210 + _attackDirection * 125, 272);
    final width = 95 + progress * 155;
    canvas.drawOval(
      Rect.fromCenter(center: foot, width: width, height: 10 + progress * 9),
      Paint()..color = Color.fromARGB((65 + 95 * progress).round(), 42, 241, 231),
    );
    final line = Paint()
      ..color = Color.fromARGB((100 + 135 * progress).round(), 113, 255, 250)
      ..strokeWidth = 2 + progress * 2;
    for (var i = 0; i < 4; i++) {
      final x = foot.dx + _attackDirection * (28 + i * 47);
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, 269), width: 16, height: 13),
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
          Paint()
            ..color = Color.fromARGB((220 * (1 - spread)).round(), 148, 255, 250)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * (1 - spread) + 1,
        );
      }
    }
  }

  void _renderForCharge(Canvas canvas) {
    final progress = (_attackClock / forWindupDuration).clamp(0.0, 1.0);
    final center = Offset(210 + _attackDirection * 148, 174);
    final charge = Paint()
      ..color = Color.fromARGB((80 + progress * 145).round(), 77, 240, 247)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 + progress * 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 12 + progress * 16),
      _time * 4,
      math.pi * 1.35,
      false,
      charge,
    );
    canvas.drawCircle(
      center,
      5 + 8 * progress,
      Paint()..color = Color.fromARGB((80 + progress * 155).round(), 255, 170, 53),
    );
  }

  void _renderForMuzzleFlash(Canvas canvas) {
    final intensity = _muzzleFlash / 0.13;
    final center = Offset(210 + _attackDirection * 148, 174);
    canvas.drawCircle(
      center,
      18 + 16 * (1 - intensity),
      Paint()..color = Color.fromARGB((110 * intensity).round(), 255, 133, 20),
    );
    canvas.drawCircle(
      center,
      10 + 9 * intensity,
      Paint()..color = Color.fromARGB((220 * intensity).round(), 255, 225, 119),
    );
  }

  void _renderIfElseWarning(Canvas canvas) {
    final progress = (_attackClock / ifElseWindupDuration).clamp(0.0, 1.0);
    final side = _attackDirection;
    final target = Rect.fromCenter(
      center: Offset(210 + side * 160, 268),
      width: 210,
      height: 22,
    );
    final glow = Paint()
      ..color = Color.lerp(
        const Color(0x336EEDEB),
        const Color(0xAAFFC16A),
        progress,
      )!;
    canvas.drawOval(target, glow);
    final outline = Paint()
      ..color = const Color(0xFFFFD17C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final left = target.left;
    final right = target.right;
    for (final x in <double>[left, right]) {
      canvas.drawLine(Offset(x, 247), Offset(x, 267), outline);
    }
  }

  void _renderIfElseImpact(Canvas canvas) {
    final progress = (_attackClock / ifElseStrikeDuration).clamp(0.0, 1.0);
    final center = Offset(210 + _attackDirection * 160, 264);
    final ring = Paint()
      ..color = Color.lerp(
        const Color(0xEFFFF0AA),
        const Color(0x00A7FDFF),
        progress,
      )!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * (1 - progress) + 1;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: 35 + 150 * progress,
        height: 9 + 40 * progress,
      ),
      ring,
    );
    final spark = Paint()..color = const Color(0xFF8FF6F1);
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
}
