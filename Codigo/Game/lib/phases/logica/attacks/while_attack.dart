// Os while do Ato III.
//
// `while (cristal_laranja) { disparar(); }`: a Sentinela se ajoelha com o
// escudo e atira enquanto o cristal laranja estiver aceso, cada vez mais
// rápido. Golpear o cristal deixa a condição falsa e o laço acaba.
//
// `while (x < 3) { disparar(); }` sem o incremento: o x nunca muda e o laço
// não acaba sozinho (o Terminal trava). O jogador golpeia a runa
// `x = x + 1` três vezes — cada golpe aumenta o x na Memória — e no
// terceiro a condição fica falsa.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../boss/sentinel_config.dart';
import '../code/code_programs.dart';
import '../fx/attack_fx.dart';
import '../fx/logic_fx.dart';
import '../fx/logica_clips.dart';
import '../fx/projectile_fx.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';
import '../world/bridge_arena.dart';
import '../world/code_rune.dart';
import 'sentinel_attack.dart';

/// O disparo do `while`: sai do peito com um clarão e um "pop" de escala,
/// acelera, com um núcleo branco-quente que pulsa dentro de um halo de
/// magma e faíscas girando, solta brasas e estoura no jogador ou no chão
/// (os níveis de baixo: as pontes suspensas não seguram o tiro). Sem a
/// fita de rastro: a cauda é só a da própria arte e as brasas.
class WhileBolt extends PositionComponent {
  WhileBolt({
    required Vector2 position,
    required Vector2 aim,
    required this.context,
    required this.onHit,
    this.speed = whileBoltSpeed,
  }) : direction = (aim - position).normalized(),
       super(position: position, priority: logicPriorityProjectile);

  final AttackContext context;
  final Vector2 direction;
  final double speed;
  final void Function() onHit;
  bool finished = false;
  double _age = 0;
  double _emberClock = 0;
  SpriteAnimationComponent? _sprite;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;
  final Paint _spike = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;

  /// Escala de entrada: nasce em 35% e passa um pouco do tamanho cheio.
  double get _pop {
    if (_age >= 0.12) return 1;
    final k = _age / 0.12;
    return 0.35 + 0.65 * k + 0.18 * math.sin(k * math.pi);
  }

  /// Escala da arte do tiro (77x22 na folha).
  static const double artScale = 1.9;

  Vector2 get velocity => direction * speed * _ramp;

  /// Sai a 55% da velocidade e chega à cheia em 0,18 s (o tiro "pega").
  double get _ramp => 0.55 + 0.45 * math.min(1, _age / 0.18);

  @override
  Future<void> onLoad() async {
    // A arte voa para a esquerda, com a cabeça a ~30% do centro: gira a
    // partir dela e põe a cabeça na posição do tiro (onde ele acerta).
    final sprite = context.clips.make(
      LogicaClip.bolt,
      Vector2.zero(),
      scale: artScale,
    )..angle = math.atan2(direction.y, direction.x) - math.pi;
    sprite.position = -direction * (LogicaClip.bolt.width * artScale * 0.3);
    _sprite = sprite;
    await add(sprite);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (finished) return;
    _age += dt;
    final before = position.y;
    position += velocity * dt;
    // Nasce pequeno e "estoura" para o tamanho cheio; depois estica e
    // encolhe no sentido do voo.
    final pulse = 1 + 0.09 * math.sin(_age * 34);
    _sprite?.scale = Vector2(pulse * _pop, (2 - pulse) * _pop);
    _emberClock -= dt;
    if (_emberClock <= 0) {
      _emberClock = 0.05;
      context.world.add(
        SparkBurst(
          position: position - direction * 14,
          color: logicMagma,
          hotColor: logicAmberHot,
          count: 2,
          speed: 55,
          spread: math.pi * 2,
          gravity: -40,
          life: 0.26,
          priority: logicPriorityProjectile - 1,
        ),
      );
    }
    final body = context.playerBody;
    final dx = position.x - position.x.clamp(body.left, body.right);
    final dy = position.y - position.y.clamp(body.top, body.bottom);
    if (dx * dx + dy * dy <= whileBoltRadius * whileBoltRadius) {
      onHit();
      pop(hitPlayer: true);
      return;
    }
    final floor = _floorCrossed(before);
    if (floor != null) {
      position.y = floor;
      pop(ground: true);
    } else if (_age >= 3.4 ||
        position.x < -80 ||
        position.x > LogicBridgeArena.width + 80 ||
        position.y > logicArenaHeight + 60) {
      finished = true;
      removeFromParent();
    }
  }

  /// O chão firme de baixo (refúgio, chão central, rota baixa) que o tiro
  /// cruzou de cima para baixo neste quadro. As pontes suspensas não
  /// seguram o tiro: ficar embaixo delas não é esconderijo.
  double? _floorCrossed(double before) {
    if (direction.y <= 0) return null;
    final arena = context.arena;
    final x = position.x;
    final tops = <double>[
      if ((x - LogicBridgeArena.centerX).abs() <= LogicBridgeArena.centerWidth / 2)
        logicFloorTop,
      for (final p in arena.platforms)
        if (p.isSolid && !p.suspended && x >= p.position.x && x <= p.position.x + p.size.x)
          p.position.y,
    ];
    for (final top in tops) {
      if (before < top && position.y >= top) return top;
    }
    return null;
  }

  /// Estoura no lugar (acertou alguém, o chão, ou o laço acabou).
  void pop({bool hitPlayer = false, bool ground = false}) {
    if (finished) return;
    finished = true;
    final at = position.clone();
    context.world
      ..add(
        context.clips.make(
          LogicaClip.boltImpact,
          at,
          scale: hitPlayer ? 2.6 : 2.1,
          priority: logicPriorityImpactFx,
        ),
      )
      ..add(
        GlowPulse(
          position: at,
          color: logicAmberHot,
          radius: hitPlayer ? 95 : 70,
          duration: 0.3,
        ),
      )
      ..add(
        SparkBurst(
          position: at,
          color: logicMagma,
          hotColor: logicAmberHot,
          count: hitPlayer ? 16 : 10,
          speed: 300,
          spread: ground ? math.pi * 0.9 : math.pi * 2,
          angle: ground ? -math.pi / 2 : math.atan2(-direction.y, -direction.x),
          life: 0.4,
        ),
      )
      ..add(
        ShockRing(
          position: at,
          color: hitPlayer ? logicDanger : logicAmber,
          width: ground ? 130 : 90,
          height: ground ? 24 : 60,
          thickness: 4,
          duration: 0.3,
          priority: logicPriorityImpactFx,
        ),
      );
    if (hitPlayer) context.audio.boltHit();
    removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final pop = _pop;
    final flicker = math.sin(_age * 22);
    // Halo de magma, largo e fraco.
    final outer = (38 + 5 * flicker) * pop;
    _glow.shader = Gradient.radial(Offset.zero, outer, [
      logicMagma.withValues(alpha: 0.4),
      logicMagma.withValues(alpha: 0.12),
      logicMagma.withValues(alpha: 0),
    ], const [0, 0.45, 1]);
    canvas.drawCircle(Offset.zero, outer, _glow);
    // Núcleo branco-quente que pulsa.
    final core = (13 + 3 * math.sin(_age * 40)) * pop;
    _glow.shader = Gradient.radial(Offset.zero, core, [
      const Color(0xFFFFFFFF).withValues(alpha: 0.95),
      logicAmberHot.withValues(alpha: 0.75),
      logicAmber.withValues(alpha: 0),
    ], const [0, 0.4, 1]);
    canvas.drawCircle(Offset.zero, core, _glow);
    _glow.shader = null;
    // Quatro faíscas em cruz girando em volta da cabeça.
    final spin = _age * 9;
    for (var i = 0; i < 4; i++) {
      final a = spin + i * math.pi / 2;
      final u = Offset(math.cos(a), math.sin(a));
      final reach = (i.isEven ? 24.0 : 16.0) * pop;
      _spike
        ..strokeWidth = i.isEven ? 2.5 : 1.8
        ..color = logicAmberHot.withValues(alpha: 0.7);
      canvas.drawLine(u * (core * 0.6), u * reach, _spike);
    }
  }
}

/// Mira e atira no jogador. O aviso: a mira segue o jogador e trava nos
/// últimos 40% (o anel se fecha sobre ele), uma linha tracejada corre do
/// peito até a mira e a carga cresce no peito. Depois, o tiro com clarão e
/// um tranco na câmera.
class BoltGun extends Component {
  BoltGun({
    required this.context,
    required this.warning,
    required this.interval,
    required this.onHit,
    this.onFire,
  }) : super(priority: logicPriorityProjectile - 1);

  final AttackContext context;

  /// Aviso e intervalo do tiro em função do tempo de laço (s).
  final double Function(double elapsed) warning;
  final double Function(double elapsed) interval;
  final void Function() onHit;
  final void Function(int shot)? onFire;

  /// Fração do aviso em que a mira trava.
  static const double lockAt = 0.6;

  final List<WhileBolt> bolts = [];
  double elapsed = 0;
  double _remaining = 0.4;
  double _warningLength = 1;
  bool _aiming = false;
  Vector2 _aim = Vector2.zero();
  int shots = 0;
  bool active = true;
  double _clock = 0;
  final Paint _paint = Paint()..strokeCap = StrokeCap.round;
  final Paint _glow = Paint()..blendMode = BlendMode.plus;

  Vector2 get _origin => context.boss.corePosition;

  double get _charge => (1 - _remaining / _warningLength).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    bolts.removeWhere((b) => b.finished);
    if (!active) return;
    elapsed += dt;
    _remaining -= dt;
    if (_aiming && _charge < lockAt) {
      // Segue o jogador (suave) até travar.
      final target = context.player.position - Vector2(0, 40);
      _aim += (target - _aim) * (1 - math.exp(-14 * dt));
    }
    if (_remaining > 0) return;
    if (!_aiming) {
      _aiming = true;
      _aim = context.player.position - Vector2(0, 40);
      _warningLength = warning(elapsed);
      _remaining = _warningLength;
      return;
    }
    _aiming = false;
    final origin = _origin;
    final bolt = WhileBolt(
      position: origin,
      aim: _aim,
      context: context,
      onHit: onHit,
    );
    bolts.add(bolt);
    context.world
      ..add(bolt)
      ..add(MuzzleFlash(position: origin, direction: bolt.direction));
    context.camera.punch(
      -bolt.direction,
      amount: 2.5 * logicFeedbackScale,
      duration: 0.14,
    );
    context.audio.boltShot();
    shots++;
    onFire?.call(shots);
    _remaining = interval(elapsed);
  }

  /// Para de atirar e estoura os tiros no ar.
  void stop() {
    active = false;
    _aiming = false;
    for (final bolt in bolts) {
      bolt.pop();
    }
    bolts.clear();
  }

  @override
  void render(Canvas canvas) {
    if (!_aiming || !active) return;
    final charge = _charge;
    final locked = charge >= lockAt;
    final o = _origin.toOffset();
    final aim = _aim.toOffset();
    final color = locked ? logicDanger : logicAmberHot;

    // Carga no peito: cresce e esquenta.
    final r = 14 + 26 * charge;
    _glow.shader = Gradient.radial(o, r, [
      logicAmberHot.withValues(alpha: 0.4 + 0.5 * charge),
      logicAmber.withValues(alpha: 0.25 * charge),
      logicAmber.withValues(alpha: 0),
    ], const [0, 0.45, 1]);
    canvas.drawCircle(o, r, _glow);

    // Linha tracejada correndo do peito até a mira.
    final line = aim - o;
    final length = line.distance;
    if (length > 1) {
      final dir = line / length;
      final march = (_clock * 220) % 22;
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = locked ? 2.5 : 1.5
        ..color = color.withValues(alpha: 0.25 + 0.5 * charge);
      for (var d = march; d < length - 18; d += 22) {
        canvas.drawLine(
          o + dir * d,
          o + dir * math.min(d + 10, length - 18),
          _paint,
        );
      }
    }

    // Mira: um anel que se fecha sobre o alvo e quatro marcas que giram
    // até travar.
    final ring = 34 - 16 * charge;
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = locked ? 3 : 2
      ..color = color.withValues(alpha: 0.5 + 0.45 * charge);
    canvas.drawCircle(aim, ring, _paint);
    final spin = locked ? 0.0 : _clock * 4;
    for (var i = 0; i < 4; i++) {
      final a = spin + i * math.pi / 2;
      final u = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(aim + u * (ring + 4), aim + u * (ring + 12), _paint);
    }
    if (locked) {
      final blink = (_clock * 18).floor().isEven ? 0.9 : 0.4;
      _paint
        ..style = PaintingStyle.fill
        ..color = logicDanger.withValues(alpha: blink);
      canvas.drawCircle(aim, 3.5, _paint);
    }
  }

  @override
  void onRemove() {
    stop();
    super.onRemove();
  }
}

/// Ajoelha, ergue o escudo e devolve a arma de tiros.
abstract class _WhileBase extends SentinelAttackRun {
  _WhileBase(super.context);

  BoltGun? gun;
  double _broken = -1;

  void raiseShield() {
    final ctx = context;
    ctx.boss
      ..faceTowards(ctx.player.position.x)
      ..play(SentinelSheet.whileChannel, step: 0.12)
      ..shielded = true;
    ctx.audio.whileWindup();
  }

  /// O laço terminou: o escudo estilhaça e, depois de uma pausa, abre o
  /// contra-ataque.
  void breakLoop(String message) {
    if (_broken >= 0) return;
    _broken = 0;
    final ctx = context;
    gun?.stop();
    ctx.boss
      ..shielded = false
      ..play(SentinelSheet.idle, step: 0.2, loop: true);
    ctx.board
      ..glitch = false
      ..activeLine = null;
    ctx.audio.shieldBreak();
    ctx.announce(message);
    ctx.world
      ..add(
        ctx.clips.make(
          LogicaClip.shieldShatter,
          ctx.boss.bodyCenter,
          scale: 1.9,
          priority: logicPriorityImpactFx,
        ),
      )
      ..add(
        CodeGlyph(
          position: ctx.boss.corePosition - Vector2(0, 110),
          text: 'fim do laco',
          color: logicCyanHot,
        ),
      );
    ctx.time.hitStop(0.06);
    ctx.camera.shake(amplitude: 5 * logicFeedbackScale, duration: 0.3);
  }

  bool get broken => _broken >= 0;

  /// Conta a pausa do estilhaço; termina com o contra-ataque.
  void tickBroken(double dt, double counter) {
    _broken += dt;
    if (_broken >= whileBreakPause) {
      finish(AttackOutcome(counter: counter, hit: wasHit));
    }
  }

  @override
  void cleanUp() {
    gun?.stop();
    gun?.removeFromParent();
    context.boss.shielded = false;
    context.board.glitch = false;
  }
}

class WhileCrystalAttack extends _WhileBase {
  WhileCrystalAttack(super.context);

  static const program = WhileProgram(WhileVariant.crystal);

  /// O destaque do cristal laranja (a condição do laço).
  LoopTargetMarker? marker;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    // A Sentinela reacende o cristal laranja: a condição volta a valer.
    if (!ctx.arena.orangeActive) {
      ctx.arena.orangeActive = true;
      ctx.arena.orangeCrystal.strike();
    }
    ctx.board
      ..show(program.lines, title: 'WHILE', active: 0)
      ..write('cristal_laranja', 'true');
    raiseShield();
    ctx.announce('while (cristal_laranja): golpeie o cristal!');
    final crystal = ctx.arena.orangeCrystal;
    crystal.hint = false;
    marker = LoopTargetMarker(
      target: () => crystal.position - Vector2(0, crystal.size.y / 2),
      source: () => ctx.boss.corePosition,
      camera: ctx.camera.camera,
      label: 'GOLPEIE O CRISTAL',
    );
    await ctx.world.add(marker!);
    gun = BoltGun(
      context: ctx,
      warning: (t) => math.max(
        whileCrystalWarningMin,
        whileCrystalWarning / (1 + t / 12),
      ),
      interval: (t) => math.max(
        whileCrystalIntervalMin,
        whileCrystalInterval / (1 + t / 15),
      ),
      onHit: () => hurt('disparo do while', 0),
      onFire: (_) => ctx.board.activeLine = 1,
    );
    await ctx.world.add(gun!);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (done) return;
    if (!alive) {
      cancel();
      return;
    }
    final ctx = context;
    if (broken) {
      tickBroken(dt, whileCounterWindow);
      return;
    }
    // A linha da condição pisca entre os tiros (o laço testa de novo).
    if (ctx.board.activeLine == 1 && (gun?.elapsed ?? 0) % 0.6 < dt) {
      ctx.board.activeLine = 0;
    }
    if (!ctx.arena.orangeActive) {
      ctx.board.write('cristal_laranja', 'false');
      _dismissMarker();
      breakLoop('cristal_laranja = false: o laco acaba');
    }
  }

  void _dismissMarker() {
    marker?.dismiss();
    marker = null;
    context.arena.orangeCrystal.hint = true;
  }

  @override
  void cleanUp() {
    super.cleanUp();
    _dismissMarker();
  }
}

/// Onde a runa `x = x + 1` pode aparecer (no alcance da espada).
///
/// Só no miolo da arena: durante o `while` a câmera fica na tomada aberta,
/// puxada para o centro, e quase não acompanha o jogador. As pontes
/// suspensas e os degraus de pedra das pontas ficam fora da tela, e uma
/// runa lá não dá para ver nem quando o jogador a golpeia.
const List<(double, double)> runeSpots = [
  (735, 600),
  (930, 465),
  // Nas pontes baixas (o chão central é da Sentinela).
  (925, 685),
  (1475, 685),
  (1470, 465),
  (1670, 600),
];

/// Folga mínima entre a runa e a borda da tela (a arte, o brilho e a
/// legenda).
const double runeScreenMargin = 110;

/// A runa num lugar longe do jogador (e diferente do atual), de preferência
/// um que a câmera esteja mostrando agora.
Vector2 pickRuneSpot(AttackContext ctx, {Vector2? avoid}) {
  final px = ctx.player.position.x;
  final options = [
    for (final (x, y) in runeSpots)
      if ((x - px).abs() > 220 && (avoid == null || (avoid.x - x).abs() > 1))
        Vector2(x, y),
  ];
  if (options.isEmpty) return Vector2(runeSpots.first.$1, runeSpots.first.$2);
  final view = ctx.camera.camera.visibleWorldRect.deflate(runeScreenMargin);
  final onScreen = [
    for (final spot in options)
      if (view.contains(spot.toOffset())) spot,
  ];
  final pool = onScreen.isEmpty ? options : onScreen;
  return pool[ctx.random.nextInt(pool.length)];
}

/// A metade "laço infinito" do while (x < 3): a runa, o x e os tiros. Usada
/// sozinha no Ato III e por baixo da fúria final.
class CounterLoop {
  CounterLoop(this.context, {required this.onSolved});

  final AttackContext context;
  final void Function() onSolved;

  WhileProgram program = const WhileProgram(
    WhileVariant.counter,
    limit: whileCounterLimit,
  );
  CodeRune? rune;
  SpriteAnimationComponent? _glitch;

  /// O destaque da runa `x = x + 1` (segue a runa quando ela muda de
  /// lugar).
  LoopTargetMarker? marker;

  bool get solved => !program.condition;

  Future<void> start() async {
    final ctx = context;
    ctx.board.write('x', program.x);
    rune = CodeRune(
      position: pickRuneSpot(ctx),
      label: 'x = x + 1',
      caption: 'GOLPEIE (x < 3)',
    );
    await ctx.world.add(rune!);
    final r = rune!;
    marker = LoopTargetMarker(
      target: () => r.position,
      source: () => ctx.boss.corePosition,
      camera: ctx.camera.camera,
      label: 'GOLPEIE x = x + 1',
      radius: 44,
    );
    await ctx.world.add(marker!);
    _glitch = ctx.clips.make(
      LogicaClip.glitchLoop,
      ctx.boss.position - Vector2(0, sentinelStandingWorldHeight + 45),
      scale: 2.2,
      priority: logicPriorityBossFx,
    );
    await ctx.world.add(_glitch!);
  }

  /// A espada acertou a runa: x = x + 1.
  bool trySword(PositionComponent target) {
    final r = rune;
    if (r == null || target != r || !r.isActive || r.cooldown > 0) return false;
    final ctx = context;
    program = program.increment();
    ctx.board.write('x', program.x);
    ctx.audio.runeHit();
    ctx.world.add(
      CodeGlyph(
        position: r.position - Vector2(0, 50),
        text: 'x = ${program.x}',
        color: logicAmberHot,
      ),
    );
    if (solved) {
      marker?.dismiss();
      marker = null;
      r.solve(after: 0.6);
      ctx.audio.runeSolved();
      _glitch?.removeFromParent();
      _glitch = null;
      onSolved();
    } else {
      r
        ..strike()
        ..moveTo(pickRuneSpot(ctx, avoid: r.position));
    }
    return true;
  }

  void stop() {
    marker?.dismiss();
    marker = null;
    _glitch?.removeFromParent();
    _glitch = null;
    final r = rune;
    if (r != null && r.isActive) r.leave();
  }
}

class WhileCounterAttack extends _WhileBase {
  WhileCounterAttack(super.context);

  late final CounterLoop loop;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    loop = CounterLoop(ctx, onSolved: () {
      breakLoop('x = 3: x < 3 e falso, o laco acaba');
    });
    ctx.board
      ..show(loop.program.lines, title: 'LACO INFINITO', active: 1)
      ..glitch = true;
    await loop.start();
    raiseShield();
    ctx.announce('o x nunca muda: golpeie x = x + 1');
    gun = BoltGun(
      context: ctx,
      warning: (_) => 0.6,
      interval: (_) => whileCounterInterval,
      onHit: () => hurt('disparo do laco infinito', 0),
      onFire: (shot) => ctx.board.activeLine = shot.isEven ? 1 : 2,
    );
    await ctx.world.add(gun!);
  }

  bool trySword(PositionComponent target) => loop.trySword(target);

  @override
  void update(double dt) {
    super.update(dt);
    if (done) return;
    if (!alive) {
      cancel();
      return;
    }
    if (broken) tickBroken(dt, whileCounterWindow);
  }

  @override
  void cleanUp() {
    super.cleanUp();
    if (isLoaded) loop.stop();
  }
}
