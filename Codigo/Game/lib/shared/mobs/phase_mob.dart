import 'dart:math' as math;
import 'dart:ui'
    show
        BlendMode,
        Canvas,
        Color,
        ColorFilter,
        Offset,
        Paint,
        PaintingStyle,
        RRect,
        Radius,
        Rect,
        Shadow,
        StrokeCap;

import 'package:flame/collisions.dart';
import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';
import 'package:flame/text.dart';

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
    this.strikeReach = 74,
    this.earlyStrikeReach,
    this.attackWindup = 0.32,
    this.attackDamage = 1,
    this.contactDamage = 1,
    this.attackCooldown = 1.65,
    this.displayScale = 0.85,
    this.floating = false,
    this.hitboxWidth = 54,
    this.hitboxHeight = 62,
    this.accentColor = const Color(0xFFFF6B35),
    this.bottomPadNative = 56,
    this.hoverBob = 14,
    this.showAura = false,
    this.groundShadow = false,
    this.stepDust = false,
    this.shedColor,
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

  /// Até onde o golpe chega, a partir do centro do mob, em pixels da arte
  /// (256 px por quadro). Medido no quadro mais esticado do `attack_east`.
  final double strikeReach;

  /// Alcance no 1º quadro do golpe (o 2º da folha), quando a arte ainda não
  /// esticou tudo. Sem valor, vale o mesmo [strikeReach] nos dois quadros.
  final double? earlyStrikeReach;

  /// Tempo em que o mob "carrega" o golpe (piscando em vermelho) antes de
  /// atacar — a janela para o jogador reagir.
  final double attackWindup;
  final int attackDamage;
  final int contactDamage;
  final double attackCooldown;
  final double displayScale;
  final bool floating;
  final double hitboxWidth;
  final double hitboxHeight;
  final Color accentColor;

  /// Linha vazia (px da arte) entre a base do desenho e a base do quadro:
  /// alinha os "pés" (ou a base do corpo flutuante) com a posição do mob.
  final double bottomPadNative;

  /// Amplitude do flutuar (só para [floating]).
  final double hoverBob;

  /// Anel pulsante com arestas partidas atrás do mob (o "vértice isolado").
  final bool showAura;

  /// Sombra de contato nos pés (mobs de chão; os flutuantes sempre têm).
  final bool groundShadow;

  /// Poeira nos pés ao correr e ao virar.
  final bool stepDust;

  /// Cor das folhas que o mob solta ao andar, ao levar dano e ao morrer
  /// (sem valor, não solta nada).
  final Color? shedColor;

  /// Alcance do golpe em unidades do mundo.
  double get worldReach => strikeReach * displayScale;

  /// Alcance do 1º quadro de golpe em unidades do mundo.
  double get earlyWorldReach => (earlyStrikeReach ?? strikeReach) * displayScale;
}

/// Especificações dos 4 mobs secundários do jogo (vida escala conforme o avanço das fases).
const MobSpec kNoCorrompidoSpec = MobSpec(
  id: 'no_corrompido',
  displayName: 'Nó Corrompido',
  assetDir: 'phases/linked_list/mobs/no_corrompido/',
  maxHp: 5,
  moveSpeed: 76,
  chaseSpeed: 105,
  strikeReach: 72,
  displayScale: 0.92,
  accentColor: Color(0xFFC084FC),
);

/// Alcance medido na arte (`attack_east.png`, centro do quadro = 128):
/// o quadro 2 chega a +28 px e o quadro 3 (o mais esticado) a +46 px.
/// O corpo tem ~44 px de largura e ~64 px de altura.
const MobSpec kFolhaOrfaSpec = MobSpec(
  id: 'folha_orfa',
  displayName: 'Folha Órfã',
  assetDir: 'phases/binary_tree/mobs/folha_orfa/',
  maxHp: 6,
  moveSpeed: 84,
  chaseSpeed: 116,
  aggroRange: 340,
  strikeReach: 44,
  earlyStrikeReach: 27,
  attackWindup: 0.36,
  attackCooldown: 1.7,
  displayScale: 0.92,
  hitboxHeight: 66,
  groundShadow: true,
  stepDust: true,
  shedColor: Color(0xFFFF8A3D),
  accentColor: Color(0xFFFF6B35),
);

/// Alcance medido na arte (`attack_east.png`, centro do quadro = 128):
/// o quadro 2 chega a +76 px e o quadro 3 (o mais esticado) a +110 px.
/// A base do corpo fica ~72 px acima da base do quadro.
const MobSpec kVerticeIsoladoSpec = MobSpec(
  id: 'vertice_isolado',
  displayName: 'Vértice Isolado',
  assetDir: 'phases/grafos/mobs/vertice_isolado/',
  maxHp: 7,
  moveSpeed: 84,
  chaseSpeed: 118,
  aggroRange: 360,
  strikeReach: 106,
  earlyStrikeReach: 74,
  attackWindup: 0.36,
  attackCooldown: 1.8,
  displayScale: 0.95,
  floating: true,
  hitboxWidth: 60,
  hitboxHeight: 64,
  bottomPadNative: 72,
  hoverBob: 9,
  showAura: true,
  accentColor: Color(0xFF38BDF8),
);

const MobSpec kBugSintaxeSpec = MobSpec(
  id: 'bug_sintaxe',
  displayName: 'Bug de Sintaxe',
  assetDir: 'phases/logica/mobs/bug_sintaxe/',
  hasIdleSheet: false,
  maxHp: 4,
  moveSpeed: 70,
  chaseSpeed: 104,
  aggroRange: 320,
  strikeReach: 76,
  attackWindup: 0.36,
  attackCooldown: 1.8,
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
    this.platform,
    this.groundY,
  });

  final Vector2 position;
  final double minX;
  final double maxX;

  /// Plataforma que se move (ex.: ilhas em órbita): o mob vai junto com ela
  /// e some se ela deixar de ser sólida ([PlayerPlatform.isSolid]).
  final PositionComponent? platform;

  /// Altura do chão embaixo do ponto (para a sombra e o aviso de um mob
  /// flutuante). Sem valor, usa [position].y ou o topo da [platform].
  final double? groundY;

  double get telegraphY =>
      groundY ??
      switch (platform) {
        final PlayerPlatform p => p.platformTopY,
        _ => position.y,
      };

  /// O mesmo ponto deslocado por [delta] (a plataforma andou).
  MobSpawnPoint shifted(Vector2 delta) => MobSpawnPoint(
        position: position + delta,
        minX: minX + delta.x,
        maxX: maxX + delta.x,
        platform: platform,
        groundY: groundY == null ? null : groundY! + delta.y,
      );
}

/// Corpo do jogador usado para o mob acertar: um retângulo dos pés até a
/// altura do peito, mais estreito que o sprite (só acerta se encostar).
/// Calibrado com o jogador em escala 0.8 (lógica); nas fases em que ele
/// aparece menor (árvore e grafos, 0.5) o corpo encolhe junto.
const double _playerBodyHalfWidthAt1 = 17 / 0.8;
const double _playerBodyHeightAt1 = 82 / 0.8;

/// Velocidade com que o mob sai de dentro do jogador quando os dois se
/// sobrepõem (sem colisão sólida, o jogador atravessaria o mob).
const double _separationSpeed = 260;

/// Duração das fases do ataque (a animação tem 6 quadros de 0.085 s).
const double _attackStepTime = 0.085;
const double _attackAnimDuration = _attackStepTime * 6;

/// Quadros 2 e 3 são os do golpe esticado: só neles o ataque machuca.
const double _strikeStart = _attackStepTime * 2;
const double _strikeEnd = _attackStepTime * 4;

const double _spawnIntroDuration = 0.5;
const double _hurtDuration = 0.3;
const double _hitFlashDuration = 0.12;
const double _hitStopDuration = 0.06;
const double _deathAnimDuration = 0.54;
const double _deathFadeDuration = 0.4;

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
    this.platform,
    double? groundY,
    int priority = 2,
  })  : hp = spec.maxHp,
        _baseY = position.y,
        _groundY = groundY,
        _hpShown = spec.maxHp.toDouble(),
        _hpGhost = spec.maxHp.toDouble(),
        _floatPhase = _rng.nextDouble() * math.pi * 2,
        super(position: position, anchor: Anchor.bottomCenter, priority: priority);

  static final math.Random _rng = math.Random();

  final MobSpec spec;
  final Player player;

  /// Limites da patrulha (andam junto com a [platform], se houver).
  double minX;
  double maxX;

  /// Plataforma em movimento que carrega o mob (ex.: ilha em órbita).
  final PositionComponent? platform;
  Vector2? _platformLast;

  /// Opcional: verifica se o chão abaixo do mob continua sólido (ex: pontes
  /// que explodem). Se retornar `false`, o mob se dissolve.
  final bool Function(Vector2 pos)? isSolidUnder;
  final void Function(PhaseMob mob)? onDefeated;

  static const double _frameSize = 256;

  int hp;
  bool get isDead => _state == MobState.death || hp <= 0;

  MobState _state = MobState.run;
  MobState get state => _state;

  /// Ainda surgindo: não se move nem causa dano.
  bool get isSpawning => _spawnTimer > 0;

  /// Carregando o golpe (antes da animação de ataque começar).
  bool get isWindingUp => _state == MobState.attack && _attackElapsed < spec.attackWindup;

  int _facing = 1; // 1 = direita (east), -1 = esquerda (west)
  int _patrolDir = 1;
  double _stateTimer = 0;
  double _attackElapsed = 0;
  double _attackCooldown = 1.0;
  double _contactCooldown = 0;
  double _knockbackVx = 0;
  double _floatPhase;
  double _hoverOffset = 0;
  double _lean = 0;
  double _turnPop = 0;
  double _fallVy = 0;
  double _auraClock = 0;
  double _dustTimer = 0;
  double _shedTimer = 0.6;
  double? _groundY;
  double _spawnTimer = _spawnIntroDuration;
  double _hitFlash = 0;
  double _hitStop = 0;
  double _squash = 0;
  double _deathFade = 0;
  double _barFlash = 0;
  double _hpShown;
  double _hpGhost;
  double _ghostDelay = 0;
  bool _attackHitDealt = false;
  double _baseY;

  late final SpriteAnimationComponent _visual;
  late final RectangleHitbox _hitbox;
  final Map<MobState, SpriteAnimation> _animations = {};

  final Paint _hpBgPaint = Paint()..color = const Color(0xE60A101E);
  final Paint _hpBorderPaint = Paint()
    ..color = const Color(0xFFFFFFFF)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  final Paint _hpGhostPaint = Paint()..color = const Color(0xFFFFE4A0);
  final Paint _hpTickPaint = Paint()..color = const Color(0xB30A101E);
  late final Paint _hpFillPaint = Paint()..color = spec.accentColor;
  final Paint _hpShinePaint = Paint()..color = const Color(0x59FFFFFF);
  final Paint _warnPaint = Paint();
  final Paint _shadowPaint = Paint();
  final Paint _auraPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Chão embaixo do mob (sombra e queda ao morrer, para os flutuantes).
  double? get groundY {
    if (platform case final PlayerPlatform p) return p.platformTopY;
    return _groundY;
  }

  /// A plataforma que carrega o mob cedeu.
  bool get _platformGone => switch (platform) {
        final PlayerPlatform p => !p.isSolid,
        _ => false,
      };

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
        await loadAnim('attack_east.png', 6, stepTime: _attackStepTime, loop: false);
    _animations[MobState.hurt] =
        await loadAnim('hurt_east.png', 3, stepTime: 0.1, loop: false);
    _animations[MobState.death] =
        await loadAnim('death_east.png', 6, stepTime: _deathAnimDuration / 6, loop: false);

    final visualScale = spec.displayScale;
    _visual = SpriteAnimationComponent(
      animation: _animations[MobState.run],
      size: cellSize,
      anchor: Anchor.bottomCenter,
      scale: Vector2.all(visualScale),
      position: Vector2(0, spec.bottomPadNative * visualScale),
    );
    _visual.opacity = 0;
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
    _platformLast = platform?.position.clone();

    // Efeito visual de surgimento.
    parent?.add(_MobBurstEffect(
      assetPath: kMobSpawnEffectPath,
      position: position.clone(),
      scale: visualScale * 0.9,
      priority: priority + 1,
    ));
  }

  /// Último golpe da espada (swingId do jogador) que já machucou o mob.
  int _lastSwingHit = -1;

  /// Dano de um golpe da espada: no máximo uma vez por golpe, venha o
  /// contato da colisão do Flame ou de [_checkSwordOverlap].
  bool strikeBySword(int damage) {
    final swing = player.attack.swingId;
    if (isDead || swing == _lastSwingHit) return false;
    _lastSwingHit = swing;
    return takeDamage(damage, fromX: player.position.x);
  }

  /// A colisão do Flame só avisa quando as bordas dos retângulos se cruzam.
  /// Com o mob inteiro dentro da área da espada e a mesma linha de chão, o
  /// resultado fica por conta do arredondamento: virado para um lado
  /// acerta, para o outro não (a árvore e o grafos não marcam a espada como
  /// sólida). Por isso a área da espada ativa é comparada direto com a
  /// hitbox do mob.
  void _checkSwordOverlap() {
    if (isDead || !isLoaded) return;
    final sword = player.swordHitbox;
    if (!sword.isLoaded || !sword.isLive) return;
    if (hurtRect.overlaps(sword.hitbox.toAbsoluteRect())) strikeBySword(1);
  }

  /// Aplica dano de espada ao mob com recuo e animação de dano/morte.
  bool takeDamage(int amount, {required double fromX}) {
    if (isDead) return false;
    final bonus = PlayerCombatBonuses.instance.bonusDamage;
    final total = math.max(1, amount + bonus);
    hp = math.max(0, hp - total);

    final pushDir = position.x >= fromX ? 1.0 : -1.0;
    _knockbackVx = pushDir * 210;
    _hitFlash = _hitFlashDuration;
    _hitStop = _hitStopDuration;
    _squash = 1;
    _barFlash = 1;
    _ghostDelay = 0.35;
    _spawnTimer = 0;
    if (spec.floating) _hoverOffset -= 10;
    _shedLeaves(hp <= 0 ? 0 : 5, burst: 120);

    final world = parent;
    if (world != null) {
      final chest = Vector2(position.x, position.y - spec.hitboxHeight * spec.displayScale * 0.6);
      world.add(_PixelShards(
        origin: chest,
        color: spec.accentColor,
        count: 8,
        direction: pushDir,
        speed: 180,
        priority: priority + 2,
      ));
      world.add(_DamagePopup(
        text: '-$total',
        position: Vector2(chest.x, chest.y - 26),
        color: hp <= 0 ? const Color(0xFFFFD166) : const Color(0xFFFFFFFF),
        priority: priority + 3,
      ));
    }

    if (hp <= 0) {
      _die();
      return true;
    }

    // Golpe interrompe a carga/ataque: recompensa quem acerta primeiro.
    _setState(MobState.hurt, force: true);
    _stateTimer = _hurtDuration;
    _attackCooldown = math.max(_attackCooldown, 0.6);
    return true;
  }

  /// Dissolve o mob (ex.: vitória do jogador ou perda de plataforma).
  void forceKill() {
    if (_state == MobState.death) return;
    hp = 0;
    _die();
  }

  void _die() {
    _setState(MobState.death, force: true);
    _stateTimer = _deathAnimDuration;
    _deathFade = 0;
    _hitFlash = _hitFlashDuration * 1.5;
    if (isLoaded) _hitbox.collisionType = CollisionType.inactive;
    final world = parent;
    if (world != null) {
      world.add(_MobBurstEffect(
        assetPath: kMobDeathBurstEffectPath,
        position: position.clone(),
        scale: spec.displayScale * 0.95,
        priority: priority + 1,
      ));
      world.add(_PixelShards(
        origin: Vector2(position.x, position.y - spec.hitboxHeight * spec.displayScale * 0.5),
        color: spec.accentColor,
        count: 22,
        direction: 0,
        speed: 230,
        priority: priority + 2,
      ));
    }
    _shedLeaves(14, burst: 170);
    onDefeated?.call(this);
  }

  void _setState(MobState next, {bool force = false}) {
    if (_state == next && !force) return;
    _state = next;
    final anim = _animations[next];
    if (anim != null && isLoaded) {
      _visual.animation = anim;
      _visual.animationTicker?.reset();
      // Sem folha de "parado", o mob segura o 1º quadro da corrida.
      _visual.playing = !(next == MobState.idle && !spec.hasIdleSheet);
    }
  }

  void _setFacing(int dir) {
    if (dir == 0) return;
    if (dir != _facing && _state != MobState.attack) {
      _turnPop = 1;
      if (_state == MobState.run) _puffDust(count: 3, back: dir.toDouble());
    }
    _facing = dir;
  }

  bool get _playerTargetable =>
      !player.controlsLocked && !player.isDefeated && !player.isRespawning;

  /// Retângulo do golpe, no mundo: à frente do mob, do quadril até a ponta
  /// da arte esticada.
  Rect get strikeRect => _strikeRectFor(spec.worldReach);

  /// Área do golpe no quadro atual: no 1º quadro esticado a arte ainda não
  /// chegou na ponta ([MobSpec.earlyWorldReach]).
  Rect get activeStrikeRect {
    final t = _attackElapsed - spec.attackWindup;
    final early = t < _strikeStart + _attackStepTime;
    return _strikeRectFor(early ? spec.earlyWorldReach : spec.worldReach);
  }

  Rect _strikeRectFor(double reach) {
    final s = spec.displayScale;
    final near = position.x + _facing * 6 * s;
    final far = position.x + _facing * reach;
    final top = position.y - spec.hitboxHeight * s * 1.15;
    return Rect.fromLTRB(math.min(near, far), top, math.max(near, far), position.y);
  }

  /// Área em que a espada machuca o mob, no mundo (a hitbox dele).
  Rect get hurtRect => _hitbox.toAbsoluteRect();

  /// Corpo do mob, no mundo (para o dano por contato).
  Rect get bodyRect {
    final s = spec.displayScale;
    final half = spec.hitboxWidth * s * 0.42;
    return Rect.fromLTRB(
      position.x - half,
      position.y - spec.hitboxHeight * s,
      position.x + half,
      position.y,
    );
  }

  double get _playerBodyHalfWidth => _playerBodyHalfWidthAt1 * player.displayScale;
  double get _playerBodyHeight => _playerBodyHeightAt1 * player.displayScale;

  Rect get _playerBody => Rect.fromLTRB(
        player.position.x - _playerBodyHalfWidth,
        player.position.y - _playerBodyHeight,
        player.position.x + _playerBodyHalfWidth,
        player.position.y,
      );

  /// O jogador está golpeando na direção do mob: o golpe dele tem
  /// prioridade sobre o dano por contato (senão o empurrão cancela o golpe
  /// e o ataque "atravessa" o mob sem dano).
  bool get _playerSwingingAtMe {
    if (!player.attack.isAttacking) return false;
    final towardMe = position.x >= player.position.x ? 1 : -1;
    final facing = player.facing == PlayerFacing.west ? -1 : 1;
    return facing == towardMe;
  }

  /// Tira o mob de dentro do jogador, para o lado em que ele já está.
  void _separateFromPlayer(double dt) {
    if (player.isDefeated || player.isRespawning) return;
    final body = bodyRect;
    final playerBody = _playerBody;
    if (!body.overlaps(playerBody)) return;
    final dx = position.x - player.position.x;
    final side = dx.abs() > 0.5 ? dx.sign : (_patrolDir >= 0 ? 1.0 : -1.0);
    final touching = body.width / 2 + playerBody.width / 2;
    final overlap = touching - dx.abs();
    if (overlap <= 0) return;
    final step = math.min(overlap, _separationSpeed * dt);
    position.x = (position.x + side * step).clamp(minX, maxX);
  }

  /// O jogador está à frente e dentro do alcance (com folga [slack] para
  /// iniciar o ataque um pouco antes de encostar).
  bool _playerInReach({double slack = 0, Rect? area}) {
    final body = _playerBody;
    final strike = area ?? strikeRect;
    final reach = _facing > 0
        ? Rect.fromLTRB(strike.left, strike.top, strike.right + slack, strike.bottom)
        : Rect.fromLTRB(strike.left - slack, strike.top, strike.right, strike.bottom);
    return reach.overlaps(body);
  }

  @override
  void update(double dt) {
    final step = math.min(dt, 1 / 45);
    dt = step;

    _hitFlash = math.max(0, _hitFlash - dt);
    _barFlash = math.max(0, _barFlash - dt * 3);
    _squash = math.max(0, _squash - dt * 6);
    _turnPop = math.max(0, _turnPop - dt * 9);
    _auraClock += dt;
    _updateHpBar(dt);
    _followPlatform();
    _checkSwordOverlap();

    // Congela o mob por um instante no impacto (hit-stop).
    if (_hitStop > 0) {
      _hitStop -= dt;
      _applyVisual();
      return;
    }
    super.update(step);

    if (_attackCooldown > 0) _attackCooldown = math.max(0, _attackCooldown - dt);
    if (_contactCooldown > 0) _contactCooldown = math.max(0, _contactCooldown - dt);

    if (_knockbackVx.abs() > 1) {
      position.x = (position.x + _knockbackVx * dt).clamp(minX, maxX);
      _knockbackVx *= math.pow(0.02, dt).toDouble();
    } else {
      _knockbackVx = 0;
    }

    if (_state == MobState.death) {
      _updateDeathFall(dt);
      if (_stateTimer > 0) {
        _stateTimer -= dt;
      } else {
        _deathFade += dt / _deathFadeDuration;
        if (_deathFade >= 1) removeFromParent();
      }
      _applyVisual();
      return;
    }

    if ((isSolidUnder != null && !isSolidUnder!(position)) || _platformGone) {
      forceKill();
      _applyVisual();
      return;
    }

    final prevX = position.x;
    if (spec.floating) {
      _floatPhase += dt * 3.0;
      position.y = _baseY + _hoverOffset + math.sin(_floatPhase) * spec.hoverBob;
    }

    if (_spawnTimer > 0) {
      _spawnTimer = math.max(0, _spawnTimer - dt);
      _applyVisual();
      return;
    }

    if (_state == MobState.hurt) {
      _stateTimer -= dt;
      if (_stateTimer <= 0) _setState(MobState.run);
      _separateFromPlayer(dt);
      _updateHover(dt, engaged: false);
      _updateLean(dt, prevX);
      _applyVisual();
      return;
    }

    final dx = player.position.x - position.x;
    final dy = player.position.y - position.y;
    final horizontalDist = dx.abs();
    final sameLevel = spec.floating ? dy.abs() < 220 : dy.abs() < 120;
    final engaged = _playerTargetable && sameLevel && horizontalDist <= spec.aggroRange;
    _updateHover(dt, engaged: engaged);

    if (_state == MobState.attack) {
      _updateAttack(dt);
      _updateLean(dt, prevX);
      _applyVisual();
      return;
    }

    _separateFromPlayer(dt);

    // Dano por contato só se o jogador realmente encostar no corpo do mob.
    if (_contactCooldown <= 0 &&
        _playerTargetable &&
        !player.isDashInvulnerable &&
        !_playerSwingingAtMe &&
        bodyRect.overlaps(_playerBody)) {
      _contactCooldown = 1.0;
      if (player.takeCombatDamage(spec.contactDamage, reason: spec.displayName)) {
        player.knockback(direction: dx >= 0 ? 1 : -1, speedX: 190, speedY: 140);
      }
    }

    // Inicia o ataque só com o jogador praticamente encostado na frente.
    if (_playerTargetable && _attackCooldown <= 0) {
      final prevFacing = _facing;
      _setFacing(dx >= 0 ? 1 : -1);
      if (_playerInReach(slack: 10)) {
        _attackHitDealt = false;
        _attackElapsed = 0;
        _setState(MobState.attack);
        if (isLoaded) _visual.playing = false; // segura o 1º quadro durante a carga
        _applyVisual();
        return;
      }
      _facing = prevFacing;
    }

    // Persegue até ficar a um passo do jogador (sem entrar nele), senão patrulha.
    final chasing = engaged;
    // Para a um passo do jogador, mas nunca dentro dele (um mob pequeno com
    // golpe curto ficaria colado, dando dano de contato sem parar).
    final touching = bodyRect.width / 2 + _playerBodyHalfWidth + 4;
    final standOff = math.max(spec.worldReach * 0.7, touching);
    if (chasing && horizontalDist <= standOff) {
      _setFacing(dx >= 0 ? 1 : -1);
      _setState(MobState.idle);
      _updateLean(dt, prevX);
      _applyVisual();
      return;
    }

    final dir = chasing ? (dx >= 0 ? 1 : -1) : _patrolDir;
    final speed = chasing ? spec.chaseSpeed : spec.moveSpeed;
    final nextX = position.x + dir * speed * dt;

    if (nextX <= minX) {
      position.x = minX;
      _patrolDir = 1;
      _setFacing(chasing ? dir : 1);
    } else if (nextX >= maxX) {
      position.x = maxX;
      _patrolDir = -1;
      _setFacing(chasing ? dir : -1);
    } else {
      position.x = nextX;
      _setFacing(dir);
    }

    _setState(MobState.run);
    _updateLean(dt, prevX);
    _emitTrail(dt, (position.x - prevX).abs() / dt, chasing: chasing);
    _applyVisual();
  }

  /// Poeira nos passos e folhas soltas enquanto anda.
  void _emitTrail(double dt, double speed, {required bool chasing}) {
    if (speed < 20) return;
    if (spec.stepDust && !spec.floating) {
      _dustTimer -= dt;
      if (_dustTimer <= 0) {
        _dustTimer = chasing ? 0.18 : 0.3;
        _puffDust(count: chasing ? 2 : 1, back: -_facing.toDouble());
      }
    }
    if (spec.shedColor != null) {
      _shedTimer -= dt;
      if (_shedTimer <= 0) {
        _shedTimer = 0.55 + _rng.nextDouble() * 0.6;
        _shedLeaves(1, burst: 30);
      }
    }
  }

  void _puffDust({required int count, required double back}) {
    if (!spec.stepDust || spec.floating) return;
    final world = parent;
    if (world == null) return;
    world.add(_DustPuffs(
      origin: Vector2(position.x - _facing * 8, position.y - 2),
      count: count,
      direction: back,
      priority: priority - 1,
    ));
  }

  void _shedLeaves(int count, {required double burst}) {
    final color = spec.shedColor;
    final world = parent;
    if (color == null || world == null || count <= 0) return;
    world.add(_FallingLeaves(
      origin: Vector2(position.x, position.y - spec.hitboxHeight * spec.displayScale * 0.7),
      color: color,
      count: count,
      burst: burst,
      floorY: position.y,
      priority: priority + 1,
    ));
  }

  /// Anda junto com a plataforma (ilhas em órbita): posição, altura base,
  /// chão e limites da patrulha.
  void _followPlatform() {
    final p = platform;
    final last = _platformLast;
    if (p == null || last == null) return;
    final dx = p.position.x - last.x;
    final dy = p.position.y - last.y;
    if (dx == 0 && dy == 0) return;
    last.setFrom(p.position);
    position.x += dx;
    position.y += dy;
    _baseY += dy;
    minX += dx;
    maxX += dx;
    if (_groundY != null) _groundY = _groundY! + dy;
  }

  /// Flutuante: sobe/desce até a altura do peito do jogador quando o
  /// persegue e volta para a altura base quando patrulha.
  void _updateHover(double dt, {required bool engaged}) {
    if (!spec.floating) return;
    final target = engaged
        ? (player.position.y - 20 - _baseY).clamp(-90.0, 60.0)
        : 0.0;
    _hoverOffset += (target - _hoverOffset) * math.min(1.0, dt * 2.6);
  }

  /// Inclina o corpo na direção em que está indo.
  void _updateLean(double dt, double prevX) {
    final vx = dt > 0 ? (position.x - prevX) / dt : 0.0;
    final maxLean = spec.floating ? 0.16 : 0.05;
    final target = (vx / spec.chaseSpeed).clamp(-1.0, 1.0) * maxLean;
    _lean += (target - _lean) * math.min(1.0, dt * 8);
  }

  /// Flutuante derrotado: cai até o chão enquanto se desfaz.
  void _updateDeathFall(double dt) {
    final ground = groundY;
    if (!spec.floating || ground == null) return;
    if (position.y >= ground) return;
    _fallVy += 900 * dt;
    position.y = math.min(ground, position.y + _fallVy * dt);
    _lean += (0.5 * _facing - _lean) * math.min(1.0, dt * 3);
  }

  void _updateAttack(double dt) {
    _attackElapsed += dt;
    final windup = spec.attackWindup;
    if (_attackElapsed < windup) return;

    if (!_visual.playing) {
      _visual.playing = true;
      _visual.animationTicker?.reset();
    }

    // O golpe só machuca nos quadros esticados e só se encostar no jogador.
    final t = _attackElapsed - windup;
    if (!_attackHitDealt &&
        t >= _strikeStart &&
        t <= _strikeEnd &&
        _playerTargetable &&
        _playerInReach(area: activeStrikeRect)) {
      _attackHitDealt = true;
      if (player.takeCombatDamage(spec.attackDamage, reason: spec.displayName)) {
        player.knockback(direction: _facing.toDouble(), speedX: 220, speedY: 160);
        parent?.add(_PixelShards(
          origin: Vector2(
            player.position.x - _facing * _playerBodyHalfWidth * 0.5,
            player.position.y - _playerBodyHeight * 0.55,
          ),
          color: const Color(0xFFFF5A5A),
          count: 6,
          direction: _facing.toDouble(),
          speed: 150,
          priority: priority + 2,
        ));
      }
    }

    if (t >= _attackAnimDuration) {
      _attackCooldown = spec.attackCooldown;
      _setState(MobState.run);
    }
  }

  void _updateHpBar(double dt) {
    _hpShown += (hp - _hpShown) * (1 - math.exp(-18 * dt));
    if (_ghostDelay > 0) {
      _ghostDelay -= dt;
    } else {
      _hpGhost += (hp - _hpGhost) * (1 - math.exp(-5 * dt));
    }
    if (_hpGhost < _hpShown) _hpGhost = _hpShown;
  }

  /// Escala (squash no impacto, "pop" no surgimento), opacidade e tintas.
  void _applyVisual() {
    if (!isLoaded) return;
    final s = spec.displayScale;
    var sx = 1.0;
    var sy = 1.0;
    var alpha = 1.0;

    if (_spawnTimer > 0) {
      final p = 1 - _spawnTimer / _spawnIntroDuration;
      final ease = 1 - math.pow(1 - p, 3).toDouble();
      // Sobe esticado e assenta com um leve quique.
      sy = 0.3 + 0.7 * ease + math.sin(p * math.pi) * 0.12;
      sx = 1.25 - 0.25 * ease;
      alpha = math.min(1.0, p * 1.8);
    }
    if (_squash > 0) {
      sx *= 1 + 0.18 * _squash;
      sy *= 1 - 0.14 * _squash;
    }
    if (_turnPop > 0) sx *= 1 - 0.14 * _turnPop;

    // Antecipação: recua e se encolhe enquanto carrega o golpe. No golpe a
    // arte volta ao lugar, então a ponta desenhada é a ponta do alcance.
    var pullBack = 0.0;
    if (isWindingUp) {
      final p = (_attackElapsed / spec.attackWindup).clamp(0.0, 1.0);
      final ease = math.sin(p * math.pi / 2);
      pullBack = 8 * ease;
      sx *= 1 - 0.07 * ease;
      sy *= 1 + 0.06 * ease;
    }
    if (_state == MobState.death && _deathFade > 0) {
      alpha = (1 - _deathFade).clamp(0.0, 1.0);
      sy *= 1 - 0.25 * _deathFade;
    }

    _visual.scale.setValues(s * _facing * sx, s * sy);
    _visual.position.x = -_facing * pullBack;
    _visual.angle = _lean;
    _visual.opacity = alpha;

    if (_hitFlash > 0) {
      _visual.paint.colorFilter = const ColorFilter.mode(Color(0xFFFFFFFF), BlendMode.srcATop);
    } else if (isWindingUp) {
      final pulse = 0.5 + 0.5 * math.sin(_attackElapsed * 38);
      _visual.paint.colorFilter = ColorFilter.mode(
        Color.fromRGBO(255, 60, 60, 0.25 + 0.4 * pulse),
        BlendMode.srcATop,
      );
    } else {
      _visual.paint.colorFilter = null;
    }
  }

  /// Desenhado antes dos filhos: sombra e aura ficam atrás do sprite.
  @override
  void render(Canvas canvas) {
    super.render(canvas);
    _renderShadow(canvas);
    _renderAura(canvas);
    _renderWarning(canvas);
    _renderHpBar(canvas);
  }

  double get _presence {
    if (_spawnTimer > 0) return 1 - _spawnTimer / _spawnIntroDuration;
    if (_state == MobState.death) return (1 - _deathFade).clamp(0.0, 1.0);
    return 1;
  }

  /// Sombra no chão sob o mob flutuante: menor e mais fraca quanto mais alto.
  void _renderShadow(Canvas canvas) {
    final ground = spec.floating ? groundY : (spec.groundShadow ? position.y : null);
    if (ground == null) return;
    final h = ground - position.y;
    if (h < -4 || h > 320) return;
    final far = (h / 320).clamp(0.0, 1.0);
    final s = spec.displayScale;
    final w = spec.hitboxWidth * s * (1.1 - 0.5 * far);
    _shadowPaint.color = Color.fromRGBO(5, 10, 25, 0.32 * (1 - far) * _presence);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, h), width: w, height: w * 0.22),
      _shadowPaint,
    );
  }

  /// Anel do vértice com arestas partidas girando devagar. Na carga do
  /// golpe ele se fecha e fica vermelho.
  void _renderAura(Canvas canvas) {
    if (!spec.showAura) return;
    final alpha = _presence;
    if (alpha <= 0.01) return;
    final s = spec.displayScale;
    final center = Offset(0, -spec.hitboxHeight * s * 0.5);
    final pulse = 0.5 + 0.5 * math.sin(_auraClock * 3.2);
    var radius = spec.hitboxWidth * s * 0.78 + pulse * 3;
    var color = spec.accentColor;
    if (isWindingUp) {
      final p = (_attackElapsed / spec.attackWindup).clamp(0.0, 1.0);
      radius *= 1 - 0.25 * p;
      color = Color.lerp(color, const Color(0xFFFF4A4A), p)!;
    }

    _auraPaint
      ..strokeWidth = 2
      ..color = color.withValues(alpha: (0.22 + 0.18 * pulse) * alpha);
    canvas.drawCircle(center, radius, _auraPaint);

    // Três arestas cortadas: um traço que sai do anel e some no meio.
    const edges = 3;
    final spin = _auraClock * 0.6;
    for (var i = 0; i < edges; i++) {
      final a = spin + i * math.pi * 2 / edges;
      final dir = Offset(math.cos(a), math.sin(a));
      final start = center + dir * (radius + 3);
      final mid = center + dir * (radius + 15);
      final tip = center + dir * (radius + 22 + pulse * 3);
      _auraPaint
        ..strokeWidth = 2.5
        ..color = color.withValues(alpha: 0.55 * alpha);
      canvas.drawLine(start, mid, _auraPaint);
      _auraPaint
        ..strokeWidth = 1.5
        ..color = color.withValues(alpha: 0.22 * alpha);
      canvas.drawLine(mid + dir * 3, tip, _auraPaint);
    }
  }

  /// "!" sobre a cabeça enquanto carrega o golpe.
  void _renderWarning(Canvas canvas) {
    if (!isWindingUp) return;
    final s = spec.displayScale;
    final p = (_attackElapsed / spec.attackWindup).clamp(0.0, 1.0);
    final y = -(spec.hitboxHeight * s) - 34 - 4 * math.sin(p * math.pi);
    _warnPaint.color = Color.fromRGBO(255, 70, 70, 0.6 + 0.4 * p);
    canvas.drawRect(Rect.fromLTWH(-2.5, y - 12, 5, 10), _warnPaint);
    canvas.drawRect(Rect.fromLTWH(-2.5, y + 1, 5, 4), _warnPaint);
  }

  void _renderHpBar(Canvas canvas) {
    var alpha = 1.0;
    if (_spawnTimer > 0) alpha = 1 - _spawnTimer / _spawnIntroDuration;
    if (_state == MobState.death) {
      alpha = _stateTimer > 0 ? 1 : (1 - _deathFade * 2).clamp(0.0, 1.0);
    }
    if (alpha <= 0.01) return;

    final s = spec.displayScale;
    final barW = 56.0 * s;
    const barH = 7.0;
    final shake = _barFlash > 0 ? math.sin(_barFlash * 60) * 1.5 * _barFlash : 0.0;
    final left = -barW / 2 + shake;
    final barY = -(spec.hitboxHeight * s) - 18;
    final bg = Rect.fromLTWH(left, barY, barW, barH);
    final max = spec.maxHp.toDouble();

    _hpBgPaint.color = Color.fromRGBO(10, 16, 30, 0.9 * alpha);
    canvas.drawRRect(RRect.fromRectAndRadius(bg.inflate(1.5), const Radius.circular(2)), _hpBgPaint);

    final ghostW = (barW * (_hpGhost / max)).clamp(0.0, barW);
    if (ghostW > 0) {
      _hpGhostPaint.color = Color.fromRGBO(255, 228, 160, 0.85 * alpha);
      canvas.drawRect(Rect.fromLTWH(left, barY, ghostW, barH), _hpGhostPaint);
    }
    final fillW = (barW * (_hpShown / max)).clamp(0.0, barW);
    if (fillW > 0) {
      final low = hp / max <= 0.34;
      final base = low ? const Color(0xFFFF5A5A) : spec.accentColor;
      final flashed = Color.lerp(base, const Color(0xFFFFFFFF), _barFlash * 0.8)!;
      _hpFillPaint.color = flashed.withValues(alpha: alpha);
      canvas.drawRect(Rect.fromLTWH(left, barY, fillW, barH), _hpFillPaint);
      _hpShinePaint.color = Color.fromRGBO(255, 255, 255, 0.35 * alpha);
      canvas.drawRect(Rect.fromLTWH(left, barY, fillW, 2), _hpShinePaint);
    }
    // Divisões: uma por ponto de vida.
    _hpTickPaint.color = Color.fromRGBO(10, 16, 30, 0.7 * alpha);
    for (var i = 1; i < spec.maxHp; i++) {
      final x = left + barW * i / max;
      canvas.drawRect(Rect.fromLTWH(x - 0.5, barY, 1, barH), _hpTickPaint);
    }
    _hpBorderPaint.color = Color.fromRGBO(255, 255, 255, 0.8 * alpha);
    canvas.drawRRect(RRect.fromRectAndRadius(bg.inflate(1.5), const Radius.circular(2)), _hpBorderPaint);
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

/// Estilhaços quadrados (pixel art) que saltam no impacto ou na morte.
class _PixelShards extends Component {
  _PixelShards({
    required Vector2 origin,
    required Color color,
    required int count,
    required double direction,
    required double speed,
    super.priority,
  }) {
    final rng = math.Random();
    for (var i = 0; i < count; i++) {
      // direction 0 = explode para todos os lados; ±1 = cone para o lado.
      final angle = direction == 0
          ? -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.6
          : (direction > 0 ? 0.0 : math.pi) +
              (direction > 0 ? -1 : 1) * rng.nextDouble() * 1.1;
      final v = speed * (0.45 + rng.nextDouble() * 0.75);
      _shards.add(_Shard(
        x: origin.x + (rng.nextDouble() - 0.5) * 10,
        y: origin.y + (rng.nextDouble() - 0.5) * 10,
        vx: math.cos(angle) * v,
        vy: math.sin(angle) * v - 60,
        size: 2.5 + rng.nextDouble() * 3.5,
        life: 0.35 + rng.nextDouble() * 0.35,
        color: rng.nextDouble() < 0.3 ? const Color(0xFFFFFFFF) : color,
      ));
    }
  }

  final List<_Shard> _shards = [];
  final Paint _paint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    var alive = false;
    for (final s in _shards) {
      if (s.age >= s.life) continue;
      alive = true;
      s.age += dt;
      s.vy += 620 * dt;
      s.vx *= math.pow(0.15, dt).toDouble();
      s.x += s.vx * dt;
      s.y += s.vy * dt;
    }
    if (!alive) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final s in _shards) {
      if (s.age >= s.life) continue;
      final t = 1 - s.age / s.life;
      _paint.color = s.color.withValues(alpha: t.clamp(0.0, 1.0));
      final size = s.size * (0.5 + 0.5 * t);
      canvas.drawRect(Rect.fromCenter(center: Offset(s.x, s.y), width: size, height: size), _paint);
    }
  }
}

class _Shard {
  _Shard({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.life,
    required this.color,
  });

  double x;
  double y;
  double vx;
  double vy;
  final double size;
  final double life;
  final Color color;
  double age = 0;
}

/// Nuvenzinhas de poeira nos pés (passos, viradas).
class _DustPuffs extends Component {
  _DustPuffs({
    required Vector2 origin,
    required int count,
    required double direction,
    super.priority,
  }) {
    final rng = math.Random();
    for (var i = 0; i < count; i++) {
      _puffs.add(_Puff(
        x: origin.x + (rng.nextDouble() - 0.5) * 10,
        y: origin.y - rng.nextDouble() * 3,
        vx: direction * (25 + rng.nextDouble() * 35),
        vy: -(8 + rng.nextDouble() * 14),
        size: 4 + rng.nextDouble() * 3,
        life: 0.32 + rng.nextDouble() * 0.18,
      ));
    }
  }

  final List<_Puff> _puffs = [];
  final Paint _paint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    var alive = false;
    for (final p in _puffs) {
      if (p.age >= p.life) continue;
      alive = true;
      p.age += dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= math.pow(0.05, dt).toDouble();
    }
    if (!alive) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final p in _puffs) {
      if (p.age >= p.life) continue;
      final t = p.age / p.life;
      _paint.color = Color.fromRGBO(220, 205, 180, 0.45 * (1 - t));
      final size = p.size * (1 + t * 1.4);
      canvas.drawRect(Rect.fromCenter(center: Offset(p.x, p.y), width: size, height: size), _paint);
    }
  }
}

class _Puff {
  _Puff({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.life,
  });

  double x;
  double y;
  double vx;
  final double vy;
  final double size;
  final double life;
  double age = 0;
}

/// Folhas que se soltam do mob e caem balançando até o chão.
class _FallingLeaves extends Component {
  _FallingLeaves({
    required Vector2 origin,
    required Color color,
    required int count,
    required double burst,
    required this.floorY,
    super.priority,
  }) {
    final rng = math.Random();
    for (var i = 0; i < count; i++) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * math.pi * 1.4;
      final v = burst * (0.4 + rng.nextDouble() * 0.6);
      _leaves.add(_Leaf(
        x: origin.x + (rng.nextDouble() - 0.5) * 14,
        y: origin.y + (rng.nextDouble() - 0.5) * 14,
        vx: math.cos(angle) * v,
        vy: math.sin(angle) * v,
        spin: rng.nextDouble() * math.pi * 2,
        spinSpeed: (rng.nextDouble() - 0.5) * 9,
        sway: rng.nextDouble() * math.pi * 2,
        size: 3 + rng.nextDouble() * 2.5,
        life: 0.9 + rng.nextDouble() * 0.6,
        color: rng.nextDouble() < 0.35
            ? Color.lerp(color, const Color(0xFFFFD166), 0.5)!
            : color,
      ));
    }
  }

  final double floorY;
  final List<_Leaf> _leaves = [];
  final Paint _paint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    var alive = false;
    for (final l in _leaves) {
      if (l.age >= l.life) continue;
      alive = true;
      l.age += dt;
      l.sway += dt * 5;
      l.spin += l.spinSpeed * dt;
      // Arrasto forte: a folha perde o impulso e plana.
      l.vx *= math.pow(0.08, dt).toDouble();
      l.vy = math.min(l.vy + 380 * dt, 55.0);
      l.x += (l.vx + math.sin(l.sway) * 28) * dt;
      l.y = math.min(floorY - 1, l.y + l.vy * dt);
    }
    if (!alive) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    for (final l in _leaves) {
      if (l.age >= l.life) continue;
      final t = l.age / l.life;
      final alpha = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
      _paint.color = l.color.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(l.x, l.y);
      canvas.rotate(l.spin);
      // Achata conforme gira: parece uma folha virando no ar.
      canvas.scale(1, 0.35 + 0.65 * math.cos(l.sway).abs());
      canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: l.size * 1.6, height: l.size), _paint);
      canvas.restore();
    }
  }
}

class _Leaf {
  _Leaf({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.spin,
    required this.spinSpeed,
    required this.sway,
    required this.size,
    required this.life,
    required this.color,
  });

  double x;
  double y;
  double vx;
  double vy;
  double spin;
  final double spinSpeed;
  double sway;
  final double size;
  final double life;
  final Color color;
  double age = 0;
}

/// Número de dano que sobe e some acima do mob.
class _DamagePopup extends PositionComponent {
  _DamagePopup({
    required this.text,
    required Vector2 position,
    required this.color,
    super.priority,
  }) : super(position: position, anchor: Anchor.center);

  static const double _life = 0.7;
  final String text;
  final Color color;
  double _age = 0;
  final double _drift = (math.Random().nextDouble() - 0.5) * 30;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    position.y -= (70 * (1 - _age / _life)) * dt;
    position.x += _drift * dt;
    if (_age >= _life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final t = (_age / _life).clamp(0.0, 1.0);
    final alpha = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
    final pop = t < 0.15 ? 1 + (0.15 - t) * 4 : 1.0;
    final paint = TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: 10 * pop,
        color: color.withValues(alpha: alpha),
        shadows: [
          Shadow(
            color: Color.fromRGBO(10, 16, 30, alpha),
            offset: const Offset(1.5, 1.5),
          ),
        ],
      ),
    );
    paint.render(canvas, text, Vector2.zero(), anchor: Anchor.center);
  }
}

/// Marca no chão que avisa onde um mob vai surgir.
class _SpawnTelegraph extends PositionComponent {
  _SpawnTelegraph({
    required Vector2 position,
    required this.color,
    required this.duration,
    super.priority,
  }) : super(position: position);

  final Color color;
  final double duration;
  double _age = 0;
  final Paint _paint = Paint();

  bool get done => _age >= duration;

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
  }

  @override
  void render(Canvas canvas) {
    final p = (_age / duration).clamp(0.0, 1.0);
    final pulse = 0.5 + 0.5 * math.sin(_age * 18);
    final w = 22 + 30 * p;
    _paint
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: 0.18 + 0.22 * pulse);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 2, height: 10), _paint);
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color.withValues(alpha: 0.5 + 0.4 * pulse);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 2, height: 10), _paint);
    // Fagulhas subindo.
    _paint.style = PaintingStyle.fill;
    for (var i = 0; i < 4; i++) {
      final phase = (_age * 1.6 + i / 4) % 1.0;
      final x = math.sin(i * 2.1 + _age * 3) * w * 0.6;
      _paint.color = color.withValues(alpha: (1 - phase) * 0.8);
      canvas.drawRect(Rect.fromLTWH(x - 1.5, -phase * 46, 3, 3), _paint);
    }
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
    this.telegraphDuration = 0.8,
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

  /// Quanto tempo a marca no chão aparece antes do mob surgir (0 = sem aviso).
  final double telegraphDuration;
  final int mobPriority;

  final List<PhaseMob> _alive = [];
  double _cooldown;
  int _spawnCount = 0;
  _SpawnTelegraph? _telegraph;
  MobSpawnPoint? _pendingPoint;
  Vector2? _pendingPlatformAt;

  List<PhaseMob> get aliveMobs => List.unmodifiable(_alive);

  /// Pontos onde um mob está para surgir (já reservados).
  MobSpawnPoint? get pendingSpawn => _pendingPoint;

  /// Remove imediatamente os mobs ativos (ex.: ao reiniciar a luta).
  void reset() {
    for (final mob in List<PhaseMob>.from(_alive)) {
      mob.removeFromParent();
    }
    _alive.clear();
    _cancelTelegraph();
    _cooldown = initialDelay;
  }

  void _cancelTelegraph() {
    _telegraph?.removeFromParent();
    _telegraph = null;
    _pendingPoint = null;
    _pendingPlatformAt = null;
  }

  /// O aviso anda junto com a plataforma (ilhas em órbita).
  void _followPendingPlatform() {
    final point = _pendingPoint;
    final at = _pendingPlatformAt;
    final platform = point?.platform;
    if (point == null || at == null || platform == null) return;
    final delta = platform.position - at;
    if (delta.isZero()) return;
    at.setFrom(platform.position);
    _pendingPoint = point.shifted(delta);
    _telegraph?.position.add(delta);
  }

  /// Tenta aplicar dano de espada caso [target] seja um [PhaseMob].
  bool handleSwordContact(PositionComponent target, {int damage = 1}) {
    if (target is! PhaseMob) return false;
    target.strikeBySword(damage);
    return true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _alive.removeWhere((m) => m.isRemoved || m.isDead);

    if (isVictory()) {
      for (final mob in List<PhaseMob>.from(_alive)) {
        mob.forceKill();
      }
      _alive.clear();
      _cancelTelegraph();
      return;
    }

    if (!isFightActive() || player.isDefeated) {
      _cancelTelegraph();
      return;
    }

    // Aviso no chão: quando acaba, o mob surge (se o chão ainda existir).
    _followPendingPlatform();
    final telegraph = _telegraph;
    final pending = _pendingPoint;
    if (telegraph != null && pending != null) {
      if (!telegraph.done) return;
      _cancelTelegraph();
      final platformOk = switch (pending.platform) {
        final PlayerPlatform p => p.isSolid,
        _ => true,
      };
      if (platformOk && (isSolidUnder == null || isSolidUnder!(pending.position))) {
        _spawn(pending);
      } else {
        _cooldown = 1.5;
      }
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

    if (telegraphDuration <= 0) {
      _spawn(point);
      return;
    }
    _pendingPoint = point;
    _pendingPlatformAt = point.platform?.position.clone();
    _telegraph = _SpawnTelegraph(
      position: Vector2(point.position.x, point.telegraphY),
      color: spec.accentColor,
      duration: telegraphDuration,
      priority: mobPriority,
    );
    world.add(_telegraph!);
  }

  void _spawn(MobSpawnPoint point) {
    final mob = PhaseMob(
      spec: spec,
      player: player,
      position: point.position,
      minX: point.minX,
      maxX: point.maxX,
      platform: point.platform,
      groundY: point.groundY,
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
