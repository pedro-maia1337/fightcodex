import 'dart:math' as math;
import 'dart:ui' show Canvas, Color, Paint, PaintingStyle, Rect;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import '../../hub/phone/hub_shop.dart';
import '../player/player.dart';

/// Especificação de um mob (boss secundário) que auxilia o boss principal de uma fase.
class MobSpec {
  const MobSpec({
    required this.id,
    required this.displayName,
    required this.assetDir,
    this.hasIdleSheet = true,
    this.maxHp = 4,
    this.moveSpeed = 82,
    this.chaseSpeed = 112,
    this.aggroRange = 360,
    this.attackRange = 86,
    this.attackDamage = 1,
    this.contactDamage = 1,
    this.attackCooldown = 1.65,
    this.displayScale = 0.85,
    this.floating = false,
    this.hitboxWidth = 54,
    this.hitboxHeight = 62,
    this.accentColor = const Color(0xFFFF6B35),
  });

  final String id;
  final String displayName;

  /// Caminho relativo a `assets/`, terminando com `/` (ex: `phases/logica/mobs/bug_sintaxe/`).
  final String assetDir;
  final bool hasIdleSheet;
  final int maxHp;
  final double moveSpeed;
  final double chaseSpeed;
  final double aggroRange;
  final double attackRange;
  final int attackDamage;
  final int contactDamage;
  final double attackCooldown;
  final double displayScale;
  final bool floating;
  final double hitboxWidth;
  final double hitboxHeight;
  final Color accentColor;
}

/// Especificações dos 4 mobs secundários do jogo (vida escala conforme o avanço das fases).
const MobSpec kNoCorrompidoSpec = MobSpec(
  id: 'no_corrompido',
  displayName: 'Nó Corrompido',
  assetDir: 'phases/linked_list/mobs/no_corrompido/',
  maxHp: 5,
  moveSpeed: 76,
  chaseSpeed: 105,
  displayScale: 0.92,
  accentColor: Color(0xFFC084FC),
);

const MobSpec kFolhaOrfaSpec = MobSpec(
  id: 'folha_orfa',
  displayName: 'Folha Órfã',
  assetDir: 'phases/binary_tree/mobs/folha_orfa/',
  maxHp: 6,
  moveSpeed: 88,
  chaseSpeed: 122,
  displayScale: 0.92,
  accentColor: Color(0xFFFF6B35),
);

const MobSpec kVerticeIsoladoSpec = MobSpec(
  id: 'vertice_isolado',
  displayName: 'Vértice Isolado',
  assetDir: 'phases/grafos/mobs/vertice_isolado/',
  maxHp: 7,
  moveSpeed: 96,
  chaseSpeed: 130,
  aggroRange: 440,
  attackRange: 92,
  displayScale: 0.95,
  floating: true,
  accentColor: Color(0xFF38BDF8),
);

const MobSpec kBugSintaxeSpec = MobSpec(
  id: 'bug_sintaxe',
  displayName: 'Bug de Sintaxe',
  assetDir: 'phases/logica/mobs/bug_sintaxe/',
  hasIdleSheet: false,
  maxHp: 4,
  moveSpeed: 84,
  chaseSpeed: 118,
  displayScale: 0.9,
  accentColor: Color(0xFF2DD4BF),
);

const String kMobSpawnEffectPath = 'shared/effects/mob_spawn.png';
const String kMobDeathBurstEffectPath = 'shared/effects/mob_death_burst.png';

enum MobState { idle, run, attack, hurt, death }

/// Área de patrulha onde um [PhaseMob] nasce e se movimenta.
class MobSpawnPoint {
  const MobSpawnPoint({
    required this.position,
    required this.minX,
    required this.maxX,
  });

  final Vector2 position;
  final double minX;
  final double maxX;
}

/// Boss secundário que patrulha a arena, persegue o jogador, ataca e pode ser
/// derrotado com a espada.
class PhaseMob extends PositionComponent with CollisionCallbacks {
  PhaseMob({
    required this.spec,
    required this.player,
    required Vector2 position,
    required this.minX,
    required this.maxX,
    this.isSolidUnder,
    this.onDefeated,
    int priority = 2,
  })  : hp = spec.maxHp,
        _baseY = position.y,
        super(position: position, anchor: Anchor.bottomCenter, priority: priority);

  final MobSpec spec;
  final Player player;
  final double minX;
  final double maxX;

  /// Opcional: verifica se o chão abaixo do mob continua sólido (ex: vagões da
  /// lista encadeada). Se retornar `false`, o mob se dissolve.
  final bool Function(Vector2 pos)? isSolidUnder;
  final void Function(PhaseMob mob)? onDefeated;

  static const double _frameSize = 256;
  static const double _bottomPadNative = 56;

  int hp;
  bool get isDead => _state == MobState.death || hp <= 0;

  MobState _state = MobState.run;
  MobState get state => _state;

  int _facing = 1; // 1 = direita (east), -1 = esquerda (west)
  int _patrolDir = 1;
  double _stateTimer = 0;
  double _attackCooldown = 0.8;
  double _contactCooldown = 0;
  double _knockbackVx = 0;
  double _floatPhase = 0;
  bool _attackHitDealt = false;
  final double _baseY;

  late final SpriteAnimationComponent _visual;
  late final RectangleHitbox _hitbox;
  final Map<MobState, SpriteAnimation> _animations = {};

  final Paint _hpBgPaint = Paint()..color = const Color(0xCC0A101E);
  final Paint _hpBorderPaint = Paint()
    ..color = const Color(0xCCFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  late final Paint _hpFillPaint = Paint()..color = spec.accentColor;

  @override
  Future<void> onLoad() async {
    final cellSize = Vector2.all(_frameSize);
    Future<SpriteAnimation> loadAnim(
      String file,
      int frames, {
      required double stepTime,
      bool loop = true,
    }) async {
      final image = await Flame.images.load('${spec.assetDir}$file');
      final sheet = SpriteSheet(image: image, srcSize: cellSize);
      return sheet.createAnimation(
        row: 0,
        stepTime: stepTime,
        to: frames,
        loop: loop,
      );
    }

    final runAnim = await loadAnim('run_east.png', 6, stepTime: 0.10);
    _animations[MobState.run] = runAnim;
    _animations[MobState.idle] = spec.hasIdleSheet
        ? await loadAnim('idle_east.png', 4, stepTime: 0.16)
        : runAnim;
    _animations[MobState.attack] =
        await loadAnim('attack_east.png', 6, stepTime: 0.085, loop: false);
    _animations[MobState.hurt] =
        await loadAnim('hurt_east.png', 3, stepTime: 0.09, loop: false);
    _animations[MobState.death] =
        await loadAnim('death_east.png', 6, stepTime: 0.09, loop: false);

    final visualScale = spec.displayScale;
    _visual = SpriteAnimationComponent(
      animation: _animations[MobState.run],
      size: cellSize,
      anchor: Anchor.bottomCenter,
      scale: Vector2.all(visualScale),
      position: Vector2(0, _bottomPadNative * visualScale),
    );
    await add(_visual);

    _hitbox = RectangleHitbox(
      size: Vector2(
        spec.hitboxWidth * visualScale,
        spec.hitboxHeight * visualScale,
      ),
      anchor: Anchor.bottomCenter,
      position: Vector2.zero(),
      collisionType: CollisionType.passive,
    );
    await add(_hitbox);

    // Efeito visual de surgimento.
    parent?.add(_MobBurstEffect(
      assetPath: kMobSpawnEffectPath,
      position: position.clone(),
      scale: visualScale * 0.9,
      priority: priority + 1,
    ));
  }

  /// Aplica dano de espada ao mob com recuo e animação de dano/morte.
  bool takeDamage(int amount, {required double fromX}) {
    if (isDead) return false;
    final bonus = PlayerCombatBonuses.instance.bonusDamage;
    final total = math.max(1, amount + bonus);
    hp = math.max(0, hp - total);

    final pushDir = position.x >= fromX ? 1.0 : -1.0;
    _knockbackVx = pushDir * 170;

    if (hp <= 0) {
      _die();
      return true;
    }

    _setState(MobState.hurt);
    _stateTimer = 0.27;
    return true;
  }

  /// Dissolve o mob (ex.: vitória do jogador ou perda de plataforma).
  void forceKill() {
    if (_state == MobState.death) return;
    hp = 0;
    _die();
  }

  void _die() {
    _setState(MobState.death);
    _stateTimer = 0.56;
    _hitbox.collisionType = CollisionType.inactive;
    parent?.add(_MobBurstEffect(
      assetPath: kMobDeathBurstEffectPath,
      position: position.clone(),
      scale: spec.displayScale * 0.95,
      priority: priority + 1,
    ));
    onDefeated?.call(this);
  }

  void _setState(MobState next) {
    if (_state == next) return;
    _state = next;
    final anim = _animations[next];
    if (anim != null && isLoaded) {
      _visual.animation = anim;
      _visual.animationTicker?.reset();
    }
  }

  void _setFacing(int dir) {
    if (dir == 0 || dir == _facing) return;
    _facing = dir;
    if (isLoaded) {
      _visual.scale.x = spec.displayScale * _facing;
    }
  }

  @override
  void update(double dt) {
    final step = math.min(dt, 1 / 45);
    super.update(step);
    dt = step;

    if (_attackCooldown > 0) _attackCooldown = math.max(0, _attackCooldown - dt);
    if (_contactCooldown > 0) _contactCooldown = math.max(0, _contactCooldown - dt);

    if (_knockbackVx.abs() > 1) {
      position.x = (position.x + _knockbackVx * dt).clamp(minX, maxX);
      _knockbackVx *= math.pow(0.05, dt).toDouble();
    } else {
      _knockbackVx = 0;
    }

    if (_state == MobState.death) {
      _stateTimer -= dt;
      if (_stateTimer <= 0) removeFromParent();
      return;
    }

    if (isSolidUnder != null && !isSolidUnder!(position)) {
      forceKill();
      return;
    }

    if (spec.floating) {
      _floatPhase += dt * 3.0;
      position.y = _baseY + math.sin(_floatPhase) * 14;
    }

    if (_state == MobState.hurt) {
      _stateTimer -= dt;
      if (_stateTimer <= 0) {
        _setState(MobState.run);
      }
      return;
    }

    final dx = player.position.x - position.x;
    final dy = player.position.y - position.y;
    final horizontalDist = dx.abs();
    final sameLevel = spec.floating ? dy.abs() < 220 : dy.abs() < 120;

    if (_state == MobState.attack) {
      _stateTimer -= dt;
      if (!_attackHitDealt && _stateTimer <= 0.28) {
        _attackHitDealt = true;
        if (!player.controlsLocked &&
            !player.isDefeated &&
            horizontalDist <= spec.attackRange * 1.15 &&
            dy.abs() < 105) {
          if (player.takeCombatDamage(
            spec.attackDamage,
            reason: spec.displayName,
          )) {
            player.knockback(
              direction: dx >= 0 ? 1 : -1,
              speedX: 220,
              speedY: 160,
            );
          }
        }
      }
      if (_stateTimer <= 0) {
        _attackCooldown = spec.attackCooldown;
        _setState(MobState.run);
      }
      return;
    }

    // Dano por contato direto se o jogador encostar no mob.
    if (_contactCooldown <= 0 &&
        !player.controlsLocked &&
        !player.isDefeated &&
        !player.isDashInvulnerable &&
        horizontalDist < (spec.hitboxWidth * spec.displayScale) * 0.55 &&
        dy.abs() < (spec.hitboxHeight * spec.displayScale) * 0.85) {
      _contactCooldown = 0.9;
      if (player.takeCombatDamage(
        spec.contactDamage,
        reason: spec.displayName,
      )) {
        player.knockback(
          direction: dx >= 0 ? 1 : -1,
          speedX: 190,
          speedY: 140,
        );
      }
    }

    // Inicia ataque se o jogador estiver ao alcance.
    if (!player.controlsLocked &&
        !player.isDefeated &&
        sameLevel &&
        horizontalDist <= spec.attackRange &&
        _attackCooldown <= 0) {
      _setFacing(dx >= 0 ? 1 : -1);
      _attackHitDealt = false;
      _stateTimer = 0.51;
      _setState(MobState.attack);
      return;
    }

    // Perseguição dentro dos limites ou patrulha contínua.
    final chasing = !player.controlsLocked &&
        !player.isDefeated &&
        sameLevel &&
        horizontalDist <= spec.aggroRange &&
        horizontalDist > 18;
    final dir = chasing ? (dx >= 0 ? 1 : -1) : _patrolDir;
    final speed = chasing ? spec.chaseSpeed : spec.moveSpeed;
    final nextX = position.x + dir * speed * dt;

    if (nextX <= minX) {
      position.x = minX;
      _patrolDir = 1;
      _setFacing(1);
    } else if (nextX >= maxX) {
      position.x = maxX;
      _patrolDir = -1;
      _setFacing(-1);
    } else {
      position.x = nextX;
      _setFacing(dir);
    }

    if (spec.floating && chasing) {
      final targetY = (player.position.y - 24).clamp(_baseY - 90, _baseY + 70);
      position.y += (targetY - position.y) * math.min(1.0, dt * 2.2);
    }

    _setState(MobState.run);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (_state == MobState.death) return;

    // Mini barra de vida do boss secundário acima do mob.
    final barW = 52.0 * spec.displayScale;
    const barH = 6.0;
    final barY = -(spec.hitboxHeight * spec.displayScale) - 14;
    final bg = Rect.fromLTWH(-barW / 2, barY, barW, barH);
    canvas.drawRect(bg, _hpBgPaint);
    final fillW = (barW * (hp / spec.maxHp)).clamp(0.0, barW);
    if (fillW > 0) {
      canvas.drawRect(Rect.fromLTWH(-barW / 2, barY, fillW, barH), _hpFillPaint);
    }
    canvas.drawRect(bg, _hpBorderPaint);
  }
}

/// Efeito animado único (spawn / explosão de morte) compartilhado entre os mobs.
class _MobBurstEffect extends SpriteAnimationComponent {
  _MobBurstEffect({
    required this.assetPath,
    required Vector2 position,
    required double scale,
    super.priority,
  }) : super(
          position: position,
          size: Vector2.all(256),
          anchor: Anchor.bottomCenter,
          scale: Vector2.all(scale),
          removeOnFinish: true,
        );

  final String assetPath;

  @override
  Future<void> onLoad() async {
    final image = await Flame.images.load(assetPath);
    final sheet = SpriteSheet(image: image, srcSize: Vector2.all(256));
    animation = sheet.createAnimation(
      row: 0,
      stepTime: 0.075,
      to: 6,
      loop: false,
    );
    position.y += 40 * scale.y;
  }
}

/// Gerencia o surgimento e reaparecimento do mob secundário durante a luta do boss.
class PhaseMobSpawner extends Component {
  PhaseMobSpawner({
    required this.world,
    required this.player,
    required this.spec,
    required this.isFightActive,
    required this.isVictory,
    required this.spawnProvider,
    this.isSolidUnder,
    this.maxAlive = 2,
    this.initialDelay = 2.5,
    this.staggerDelay = 2.6,
    this.respawnDelay = 10.0,
    this.mobPriority = 2,
  }) : _cooldown = initialDelay;

  final World world;
  final Player player;
  final MobSpec spec;
  final bool Function() isFightActive;
  final bool Function() isVictory;
  final MobSpawnPoint? Function(int attempt) spawnProvider;
  final bool Function(Vector2 pos)? isSolidUnder;
  final int maxAlive;
  final double initialDelay;
  final double staggerDelay;
  final double respawnDelay;
  final int mobPriority;

  final List<PhaseMob> _alive = [];
  double _cooldown;
  int _spawnCount = 0;

  List<PhaseMob> get aliveMobs => List.unmodifiable(_alive);

  /// Remove imediatamente os mobs ativos (ex.: ao reiniciar a luta).
  void reset() {
    for (final mob in List<PhaseMob>.from(_alive)) {
      mob.removeFromParent();
    }
    _alive.clear();
    _cooldown = initialDelay;
  }

  /// Tenta aplicar dano de espada caso [target] seja um [PhaseMob].
  bool handleSwordContact(PositionComponent target, {int damage = 1}) {
    if (target is! PhaseMob) return false;
    return target.takeDamage(damage, fromX: player.position.x);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _alive.removeWhere((m) => !m.isMounted || m.isDead);

    if (isVictory()) {
      for (final mob in List<PhaseMob>.from(_alive)) {
        mob.forceKill();
      }
      _alive.clear();
      return;
    }

    if (!isFightActive() || player.isDefeated) {
      return;
    }

    if (_alive.length >= maxAlive) return;

    _cooldown -= dt;
    if (_cooldown > 0) return;

    final point = spawnProvider(_spawnCount++);
    if (point == null) {
      _cooldown = 2.0;
      return;
    }

    final mob = PhaseMob(
      spec: spec,
      player: player,
      position: point.position,
      minX: point.minX,
      maxX: point.maxX,
      isSolidUnder: isSolidUnder,
      priority: mobPriority,
      onDefeated: (_) {
        if (_cooldown <= 0 || _cooldown > respawnDelay) {
          _cooldown = respawnDelay;
        }
      },
    );
    _alive.add(mob);
    world.add(mob);
    _cooldown = _alive.length < maxAlive ? staggerDelay : respawnDelay;
  }
}
