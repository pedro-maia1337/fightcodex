// O for (Ato II): as cinco pontes têm número (0 a 4) e um orbe apagado
// paira sobre cada uma. O Terminal mostra o laço — `for (i = 0; i < n;
// i++)`, `i += 2`, `i <= n` (o "um a mais") — e a Memória mostra o `n`.
// Cada volta acende o orbe da ponte `i` só [forOrbLight] s antes de ele
// explodir: quem calculou os índices já está numa ponte segura. A janela
// de contra-ataque abre no fim do laço.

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
import '../world/flat_ground.dart';
import 'sentinel_attack.dart';

class ForAttack extends SentinelAttackRun {
  ForAttack(
    super.context, {
    this.lead = forReadLead,
    this.variants = ForVariant.values,
    this.counter = forCounterWindow,
    this.title = 'FOR',
  });

  /// Título do Terminal.
  final String title;

  /// Do código à primeira explosão.
  final double lead;
  final List<ForVariant> variants;

  /// Contra-ataque no fim (0 dentro da fúria).
  final double counter;

  late final ForProgram program;
  late final List<int> indices;
  double _clock = 0;
  int _lit = 0;
  int _exploded = 0;
  double _after = -1;

  /// Um orbe por ponte; o da ponte `i` acende na volta `i`.
  final List<ForOrb?> _orbs = List.filled(5, null);

  /// A zona de perigo de cada ponte acesa (some na explosão).
  final List<BridgeDangerZone?> _zones = List.filled(5, null);

  /// Tempo de voo do tiro do canhão até o orbe.
  static const double _shotFlight = 0.14;

  Vector2 _orbAt(int bridge) => context.arena.bridges[bridge].orbPosition;

  double _explodeAt(int k) => lead + k * forBeat;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    program = ForProgram.random(ctx.random, variants: variants);
    indices = program.indices;
    ctx.board
      ..show(program.lines, title: title, active: 0)
      ..write('n', program.n)
      ..write('i', '-');
    ctx.arena.numbered = true;
    // Os orbes entram da esquerda para a direita (o "vetor" de pontes).
    for (var b = 0; b < 5; b++) {
      final orb = ForOrb(position: _orbAt(b), clips: ctx.clips, delay: b * 0.07);
      _orbs[b] = orb;
      await ctx.world.add(orb);
    }
    ctx.boss
      ..faceTowards(ctx.player.position.x)
      ..hold(SentinelSheet.forCast, 0);
    ctx.audio.code();
    ctx.announce(program.lines.first);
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
    _clock += dt;
    ctx.boss.charge = _lit < indices.length
        ? (_clock / _explodeAt(0)).clamp(0.0, 1.0)
        : 0;
    // Cada volta: o i muda na Memória e o orbe da ponte i acende.
    while (_lit < indices.length && _clock >= _explodeAt(_lit) - forOrbLight) {
      _light(_lit);
      _lit++;
    }
    while (_exploded < indices.length && _clock >= _explodeAt(_exploded)) {
      _explode(_exploded);
      _exploded++;
    }
    if (_exploded == indices.length && _after < 0) {
      _after = 0;
      // O laço testou a condição uma última vez e parou.
      final last = indices.last + program.step;
      ctx.board
        ..write('i', last)
        ..activeLine = 2;
      ctx.boss.play(SentinelSheet.forCast, step: 0.12);
      ctx.boss.hold(SentinelSheet.forCast, 3);
    }
    if (_after >= 0) {
      _after += dt;
      if (_after >= 0.45) {
        finish(AttackOutcome(counter: counter, hit: wasHit));
      }
    }
  }

  void _light(int k) {
    final ctx = context;
    final bridge = indices[k];
    ctx.board
      ..write('i', bridge)
      ..activeLine = 1;
    ctx.arena.numbers[bridge].highlight = 1;
    ctx.arena.warnBridges([bridge], true);
    ctx.audio.forTick(k);
    // A Sentinela dispara o canhão na direção da ponte da vez: o tiro voa
    // até o orbe e só então ele acende.
    ctx.boss
      ..faceTowards(_orbAt(bridge).x)
      ..hold(SentinelSheet.forCast, 2);
    final cannon = ctx.boss.cannonPosition;
    final orbAt = _orbAt(bridge);
    ctx.camera.punch(
      -(orbAt - cannon).normalized(),
      amount: 3 * logicFeedbackScale,
      duration: 0.12,
    );
    final fight = ctx.arena.bridges[bridge];
    final zone = BridgeDangerZone(
      area: fight.blastArea,
      floors: _floorsAt(fight.centerX),
      duration: forOrbLight,
      labelX: orbAt.x,
      barY: orbAt.y + 46,
    );
    _zones[bridge] = zone;
    ctx.world
      ..add(
        MuzzleFlash(
          position: cannon,
          direction: orbAt - cannon,
          color: logicCyan,
          radius: 40,
        ),
      )
      ..add(zone)
      ..add(
        CannonShot(
          from: cannon,
          to: orbAt,
          flight: _shotFlight,
          onArrive: () {
            if (done) return;
            _orbs[bridge]?.light(forOrbLight - _shotFlight);
            ctx.audio.orbIgnite();
            ctx.world
              ..add(GlowPulse(position: orbAt, color: logicCyanHot, radius: 70, duration: 0.25))
              ..add(
                CodeGlyph(
                  position: orbAt - Vector2(0, 30),
                  text: 'i = $bridge',
                  color: logicAmberHot,
                  fontSize: 14,
                  rise: 34,
                  duration: 0.6,
                ),
              );
          },
        ),
      );
    ctx.boss.add(
      TimerComponent(
        period: 0.2,
        removeOnFinish: true,
        onTick: () {
          if (!done) ctx.boss.hold(SentinelSheet.forCast, 1);
        },
      ),
    );
  }

  void _explode(int k) {
    final ctx = context;
    final bridge = indices[k];
    final fight = ctx.arena.bridges[bridge];
    _orbs[bridge]?.explode();
    _orbs[bridge] = null;
    _zones[bridge]?.removeFromParent();
    _zones[bridge] = null;
    ctx.arena.warnBridges([bridge], false);
    ctx.audio.orbExplode();
    ctx.time.hitStop(0.03);
    ctx.camera
      ..shake(amplitude: 6 * logicFeedbackScale, duration: 0.28)
      ..punch(Vector2(0, 1), amount: 5 * logicFeedbackScale, duration: 0.2)
      ..kickZoom(amount: 0.02, duration: 0.22);
    // O orbe mergulha na ponte (um feixe até o chão) e colunas de luz
    // sobem ao longo dela inteira, nas duas rotas, do centro para as
    // pontas, com tamanhos e lados variados para não parecer carimbo.
    final area = fight.blastArea;
    final columns = (area.width / 100).ceil().clamp(1, 5);
    final orbAt = _orbAt(bridge);
    for (var c = 0; c < columns; c++) {
      final x = area.left + area.width * (c + 0.5) / columns;
      final fromCenter = (x - area.center.dx).abs() / (area.width / 2 + 1);
      for (final y in _floorsAt(x)) {
        final floor = Vector2(x, y + 4);
        ctx.world.add(
          ctx.clips.make(
            LogicaClip.orbPillar,
            floor,
            scale: 1.05 - 0.25 * fromCenter + 0.08 * ((c * 7) % 3 - 1),
            priority: logicPriorityImpactFx,
            flip: c.isOdd,
          ),
        );
        ctx.world.add(
          ShockRing(
            position: floor,
            color: logicAmber,
            width: 120,
            height: 22,
            duration: 0.35,
          ),
        );
      }
    }
    // O orbe mergulha: um feixe do orbe até o piso mais baixo da ponte e
    // uma onda de choque que corre pela ponte inteira.
    final floors = _floorsAt(area.center.dx);
    final lowest = floors.reduce(math.max);
    ctx.world
      ..add(OrbStrikeBeam(x: orbAt.x, top: orbAt.y, bottom: lowest + 4))
      ..add(
        GlowPulse(position: orbAt, color: logicAmberHot, radius: 150, duration: 0.4),
      )
      ..add(
        DebrisBurst(
          position: Vector2(area.center.dx, _floorsAt(area.center.dx).first - 4),
          groundY: _floorsAt(area.center.dx).first,
          count: 9,
          speed: 340,
        ),
      );
    for (final y in floors) {
      ctx.world.add(
        ShockRing(
          position: Vector2(area.center.dx, y + 2),
          color: logicAmberHot,
          width: area.width + 60,
          height: 34,
          duration: 0.4,
        ),
      );
    }
    if (area.overlaps(ctx.playerBody)) {
      hurt('orbe do for', ctx.player.position.x < fight.centerX ? -1 : 1);
    }
  }

  /// As alturas das superfícies firmes em [x] (as duas rotas de um banco).
  List<double> _floorsAt(double x) {
    final out = <double>[];
    for (final bridge in context.arena.bridges) {
      for (final surface in bridge.surfaces) {
        // O chão central é desenhado em volta do centro; as pontes, da
        // borda esquerda.
        final (l, r) = surface is FlatGround
            ? (
                surface.position.x - surface.groundWidth / 2,
                surface.position.x + surface.groundWidth / 2,
              )
            : (surface.position.x, surface.position.x + surface.size.x);
        if (x >= l && x <= r) out.add(surface.position.y);
      }
    }
    return out.isEmpty ? [logicFloorTop] : out;
  }

  @override
  void cleanUp() {
    for (final orb in _orbs) {
      orb?.vanish();
    }
    _orbs.fillRange(0, 5, null);
    for (final zone in _zones) {
      zone?.removeFromParent();
    }
    _zones.fillRange(0, 5, null);
    context.arena.clearWarnings();
    context.boss.charge = 0;
  }

  /// Para os testes: em que instante (s) cada ponte explode.
  Map<int, double> get schedule => {
    for (var k = 0; k < indices.length; k++) indices[k]: _explodeAt(k),
  };

  Rect blastOf(int bridge) => context.arena.bridges[bridge].blastArea;
}

/// O orbe de uma ponte: entra com um pulo de escala, flutua apagado e,
/// na volta dele, acende (laranja), pulsa e fecha um anel de contagem até
/// a explosão; então estoura.
class ForOrb extends PositionComponent {
  ForOrb({required Vector2 position, required this.clips, this.delay = 0})
    : _base = position.clone(),
      super(
        position: position,
        anchor: Anchor.center,
        priority: logicPriorityProjectile,
      );

  final LogicaClips clips;
  final double delay;
  final Vector2 _base;

  late final SpriteAnimationComponent _dim;
  late final SpriteAnimationComponent _lit;
  double _clock = 0;
  double _litFor = 0;
  double _litAge = -1;
  double _pop = -1;
  bool _vanishing = false;
  final Paint _paint = Paint()..blendMode = BlendMode.plus;
  final Paint _ring = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static const double _size = 64;

  bool get lit => _litAge >= 0;

  @override
  Future<void> onLoad() async {
    size = Vector2.all(_size);
    _dim = clips.make(LogicaClip.orbDim, size / 2, scale: 1.6);
    _lit = clips.make(LogicaClip.orbLit, size / 2, scale: 1.9)..opacity = 0;
    await addAll([_dim, _lit]);
    scale = Vector2.zero();
  }

  /// Acende: explode daqui a [seconds] s.
  void light(double seconds) {
    _litFor = seconds;
    _litAge = 0;
  }

  /// Estoura (a explosão em si é do ataque).
  void explode() => _pop = 0;

  /// Some sem explodir (o ataque foi cancelado).
  void vanish() => _vanishing = true;

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
    if (_pop >= 0) {
      _pop += dt;
      final k = (_pop / 0.12).clamp(0.0, 1.0);
      scale = Vector2.all(1.3 + 0.6 * k);
      _lit.opacity = 1 - k;
      if (k >= 1) removeFromParent();
      return;
    }
    if (_vanishing) {
      scale = scale * math.max(0, 1 - dt * 8);
      if (scale.x < 0.05) removeFromParent();
      return;
    }
    // Entrada: pulo de escala (passa de 1 e volta).
    final t = ((_clock - delay) / 0.3).clamp(0.0, 1.0);
    final back = 1 + 2.7 * math.pow(t - 1, 3) + 1.7 * math.pow(t - 1, 2);
    var s = t <= 0 ? 0.0 : back.toDouble();
    if (lit) {
      _litAge += dt;
      final k = (_litAge / _litFor).clamp(0.0, 1.0);
      _dim.opacity = math.max(0, 1 - _litAge / 0.08);
      _lit.opacity = math.min(1, _litAge / 0.06);
      // Pulsa cada vez mais rápido até estourar.
      s *= 1.08 + 0.12 * k + 0.07 * math.sin(_litAge * (20 + 40 * k));
    }
    scale = Vector2.all(s);
    // Flutua (apagado) ou treme (aceso).
    final bob = lit
        ? Vector2(math.sin(_clock * 61) * 1.5, math.cos(_clock * 47) * 1.5)
        : Vector2(0, math.sin(_clock * 2.4 + delay * 9) * 6);
    position.setFrom(_base + bob);
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final k = lit ? (_litAge / _litFor).clamp(0.0, 1.0) : 0.0;
    final color = lit ? logicAmber : logicCyan;
    final r = lit ? 46 + 18 * k : 34 + 3 * math.sin(_clock * 3);
    _paint.shader = Gradient.radial(c, r, [
      (lit ? logicAmberHot : logicCyanHot).withValues(alpha: lit ? 0.55 + 0.3 * k : 0.22),
      color.withValues(alpha: lit ? 0.25 : 0.1),
      color.withValues(alpha: 0),
    ], const [0, 0.45, 1]);
    canvas.drawCircle(c, r, _paint);
    if (lit && _pop < 0) {
      // Anel de contagem: fecha até a explosão.
      _ring
        ..strokeWidth = 3
        ..color = logicDanger.withValues(alpha: 0.85);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 30),
        -math.pi / 2,
        math.pi * 2 * (1 - k),
        false,
        _ring,
      );
    }
  }
}
