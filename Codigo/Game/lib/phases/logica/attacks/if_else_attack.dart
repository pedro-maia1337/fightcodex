// O if/else (Ato I): a Sentinela ergue o martelo e o Terminal mostra
// `if (ponte >= 2) { esmagar(DIREITA); } else { esmagar(ESQUERDA); }`, com
// o valor da variável na Memória. Nos primeiros [ifElseReadOnly] s só o
// código diz o lado; depois o lado esmagado acende. O martelo cai e a onda
// de choque corre pelo lado escolhido: quem estava do outro lado (ou no
// alto, pulando) ganha o contra-ataque.
//
// O bug do `=` (fim do Ato I) usa o mesmo martelo: `if (ponte = 2)` é
// sempre verdadeiro e os dois lados explodem, a menos que o jogador golpeie
// a runa do operador e troque o `=` pelo `==`.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/text.dart';

import '../boss/sentinel_config.dart';
import '../code/code_programs.dart';
import '../fx/logic_fx.dart';
import '../fx/logica_clips.dart';
import '../fx/projectile_fx.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';
import '../world/bridge_arena.dart';
import '../world/code_rune.dart';
import 'sentinel_attack.dart';

/// Um lado da arena aceso: o martelo vai cair aqui.
class SideDanger extends PositionComponent {
  SideDanger({required this.left, required this.label})
    : super(priority: logicPriorityGroundFx - 1);

  final bool left;
  String label;

  /// 0..1: força do aviso (cresce até o impacto).
  double charge = 0;
  double _clock = 0;
  final Paint _paint = Paint();

  @override
  void update(double dt) {
    super.update(dt);
    _clock += dt;
  }

  Rect get area => Rect.fromLTRB(
    left ? LogicBridgeArena.fightLeft : LogicBridgeArena.centerX,
    470,
    left ? LogicBridgeArena.centerX : LogicBridgeArena.fightRight,
    780,
  );

  @override
  void render(Canvas canvas) {
    final a = area;
    final blink = 0.5 + 0.5 * math.sin(_clock * 14);
    _paint
      ..style = PaintingStyle.fill
      ..shader = Gradient.linear(
        Offset(0, a.top),
        Offset(0, a.bottom),
        [
          logicDanger.withValues(alpha: 0),
          logicDanger.withValues(alpha: 0.12 + 0.12 * charge * blink),
          logicMagma.withValues(alpha: 0.05),
        ],
        const [0, 0.65, 1],
      );
    canvas.drawRect(a, _paint);
    _paint
      ..shader = null
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = logicAmberHot.withValues(alpha: 0.35 + 0.5 * charge * blink);
    canvas.drawLine(
      Offset(a.left, logicFloorTop + 2),
      Offset(a.right, logicFloorTop + 2),
      _paint,
    );
    _paint.style = PaintingStyle.fill;
    TextPaint(
      style: TextStyle(
        fontFamily: 'PressStart2P',
        fontSize: 16,
        color: logicAmberHot.withValues(alpha: 0.6 + 0.4 * blink),
        shadows: const [Shadow(color: Color(0xFF07020D), offset: Offset(2, 2))],
      ),
    ).render(
      canvas,
      label,
      Vector2(a.center.dx + (left ? -40 : 40), a.top + 20),
      anchor: Anchor.center,
    );
  }
}

/// A parte comum do martelo: erguer, virar para o lado, cair, a onda.
abstract class _HammerAttack extends SentinelAttackRun {
  _HammerAttack(super.context);

  final List<SideDanger> _zones = [];
  double clock = 0;
  bool impacted = false;

  /// Acende o lado [side] (com o texto `esmagar(...)`).
  void lightSide(ArenaSide side) {
    if (_zones.any((z) => z.left == (side == ArenaSide.left))) return;
    final zone = SideDanger(
      left: side == ArenaSide.left,
      label: 'esmagar(${side.word})',
    );
    _zones.add(zone);
    context.world.add(zone);
    context.arena.warnSide(left: side == ArenaSide.left, value: true);
  }

  void chargeZones(double k) {
    for (final zone in _zones) {
      zone.charge = k;
    }
  }

  /// O martelo cai em [sides]: a onda de choque sai do pé da Sentinela e
  /// corre até a borda da arena. O dano vem quando a frente passa pelo
  /// jogador (quem pula na hora escapa); as explosões nas pontes acendem
  /// conforme ela chega.
  void smash(List<ArenaSide> sides, String reason) {
    impacted = true;
    _reason = reason;
    final ctx = context;
    final boss = ctx.boss;
    boss
      ..charge = 0
      ..play(SentinelSheet.ifElse, step: 0.09)
      ..hold(SentinelSheet.ifElse, 2);
    ctx.audio.hammerImpact();
    ctx.time.hitStop(0.06);
    ctx.camera
      ..shake(amplitude: 8 * logicFeedbackScale, duration: 0.4)
      ..punch(Vector2(0, 1), amount: 8 * logicFeedbackScale, duration: 0.3)
      ..kickZoom(amount: 0.05, duration: 0.3);
    final foot = Vector2(boss.position.x, logicFloorTop);
    ctx.world
      ..add(GlowPulse(position: foot, color: logicAmberHot, radius: 170, squash: 0.45, duration: 0.35))
      ..add(ShockRing(position: foot, color: logicAmberHot, width: 300, height: 52))
      ..add(DebrisBurst(position: foot - Vector2(0, 4), groundY: logicFloorTop, count: 10));
    for (final side in sides) {
      final dir = side == ArenaSide.left ? -1.0 : 1.0;
      final origin = LogicBridgeArena.centerX + dir * 50;
      final end = side == ArenaSide.left
          ? LogicBridgeArena.fightLeft
          : LogicBridgeArena.fightRight;
      final front = GroundWaveFront(
        originX: origin,
        endX: end,
        floorAt: ctx.arena.mainFloorAt,
        speed: hammerWaveSpeed,
      );
      ctx.world.add(front);
      // Onde a onda estoura no caminho: de 90 em 90 px, em todos os
      // níveis firmes.
      final bursts = <double>[
        for (var x = origin + dir * 40; (end - x) * dir > 20; x += dir * 90) x,
      ];
      _waves.add(_Wave(front, origin, dir, bursts));
    }
    for (final zone in _zones) {
      zone.removeFromParent();
    }
    _zones.clear();
    ctx.arena.clearWarnings();
    ctx.boss.add(
      TimerComponent(
        period: 0.22,
        removeOnFinish: true,
        onTick: () {
          if (ctx.boss.sheet == SentinelSheet.ifElse) {
            ctx.boss.hold(SentinelSheet.ifElse, 3);
          }
        },
      ),
    );
  }

  final List<_Wave> _waves = [];
  String _reason = '';

  /// As ondas já chegaram às bordas.
  bool get wavesDone => _waves.every((w) => w.front.arrived);

  /// Avança as ondas: explosões no caminho e o dano quando a frente passa
  /// pelo jogador.
  void tickWaves() {
    final ctx = context;
    final px = ctx.player.position.x;
    for (final wave in _waves) {
      final reach = (wave.front.frontX - wave.origin) * wave.dir;
      while (wave.bursts.isNotEmpty && (wave.bursts.first - wave.origin) * wave.dir <= reach) {
        final x = wave.bursts.removeAt(0);
        final floors = ctx.arena.floorsAt(x);
        // Nos vãos entre as plataformas não há o que estourar.
        if (floors.isEmpty) continue;
        for (final y in floors) {
          ctx.world.add(
            ctx.clips.make(
              LogicaClip.hammerShockwave,
              Vector2(x, y + 6),
              scale: 0.75,
              priority: logicPriorityImpactFx,
              flip: wave.dir > 0,
            ),
          );
        }
        final floor = ctx.arena.mainFloorAt(x);
        ctx.world.add(
          DebrisBurst(position: Vector2(x, floor - 4), groundY: floor, count: 4, speed: 260),
        );
      }
      if (!wave.checked) {
        final playerReach = (px - wave.origin) * wave.dir;
        final inside = px >= LogicBridgeArena.fightLeft - 20 &&
            px <= LogicBridgeArena.fightRight + 20;
        if (!inside || playerReach < -60) {
          wave.checked = true;
        } else if (playerReach <= reach) {
          wave.checked = true;
          if (ctx.playerHeight < ifElseJumpClearance) {
            hurt(_reason, wave.dir);
          }
        } else if (wave.front.arrived) {
          wave.checked = true;
        }
      }
    }
  }

  @override
  void cleanUp() {
    for (final zone in _zones) {
      zone.removeFromParent();
    }
    _zones.clear();
    context.arena.clearWarnings();
    context.boss.charge = 0;
  }
}

class IfElseAttack extends _HammerAttack {
  IfElseAttack(
    super.context, {
    required this.windup,
    this.ops = CompareOp.values,
    this.title = 'IF / ELSE',
  });

  final double windup;
  final List<CompareOp> ops;
  final String title;

  late final IfElseProgram program;
  bool _revealed = false;
  double _after = 0;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    program = IfElseProgram.random(ctx.random, ops: ops);
    ctx.board
      ..show(program.lines, title: title, active: 0)
      ..write(program.variable, program.value);
    ctx.boss
      ..faceTowards(ctx.player.position.x)
      ..hold(SentinelSheet.ifElse, 0);
    ctx.audio
      ..code()
      ..hammerWindup();
    ctx.announce('if (${program.conditionText}) ?');
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (done) return;
    if (!alive) {
      cancel();
      return;
    }
    clock += dt;
    final ctx = context;
    if (!impacted) {
      ctx.boss.charge = (clock / windup).clamp(0.0, 1.0);
      chargeZones(((clock - ifElseReadOnly) / (windup - ifElseReadOnly)).clamp(0.0, 1.0));
      if (!_revealed && clock >= ifElseReadOnly) {
        _revealed = true;
        ctx.board.activeLine = program.takenLine;
        // O martelo desce atrás do corpo: ela vira as costas para o lado
        // esmagado.
        ctx.boss.facing = program.smashed == ArenaSide.left ? 1 : -1;
        lightSide(program.smashed);
        ctx.audio.reveal();
      }
      if (clock >= windup - 0.28) ctx.boss.hold(SentinelSheet.ifElse, 1);
      if (clock >= windup) smash([program.smashed], 'martelo do if');
      return;
    }
    _after += dt;
    tickWaves();
    if (wavesDone && _after >= 0.35) {
      finish(AttackOutcome(counter: wasHit ? 0 : ifElseCounterWindow, hit: wasHit));
    }
  }
}

/// Fim do Ato I: `if (ponte = 2)`. A runa do operador fica na frente da
/// Sentinela; golpeada, o `=` vira `==` e o if passa a comparar (só o
/// lado do else cai). Sem a runa, os dois lados explodem e o bug volta.
class EqualsBugAttack extends _HammerAttack {
  EqualsBugAttack(super.context);

  late EqualsBugProgram program;
  CodeRune? _rune;
  CodeRune get rune => _rune!;
  double _after = 0;

  bool get fixed => program.fixed;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    var value = ctx.random.nextInt(5);
    if (value == EqualsBugProgram.constant) value = 3;
    program = EqualsBugProgram(value: value);
    ctx.board
      ..show(program.lines, title: 'BUG!', active: 0)
      ..errorLine = 0
      ..write(EqualsBugProgram.variable, value);
    // A runa fica na ponte baixa do lado do jogador (fora do chão central,
    // que está fechado).
    final left = ctx.player.position.x < LogicBridgeArena.centerX;
    final bank = ctx.arena.banks[left ? 0 : 1].platforms.last;
    _rune = CodeRune(
      position: Vector2(bank.centerX, bank.platformTopY - 60),
      label: '=',
      caption: 'GOLPEIE O =',
    );
    await ctx.world.add(rune);
    ctx.boss
      ..faceTowards(ctx.player.position.x)
      ..hold(SentinelSheet.ifElse, 0);
    ctx.audio
      ..bug()
      ..hammerWindup();
    ctx.announce('if (ponte = 2): o = GUARDA, nao compara!');
    lightSide(ArenaSide.left);
    lightSide(ArenaSide.right);
  }

  /// A espada acertou a runa: troca o `=` pelo `==`. O código passa a
  /// comparar na hora — o martelo erguido perde a condição e a Sentinela
  /// leva o tranco; o ato acaba logo em seguida (sem outro martelo).
  bool trySword(PositionComponent target) {
    if (_rune == null || target != rune || fixed || impacted || rune.cooldown > 0) {
      return false;
    }
    final ctx = context;
    program = program.fix();
    _fixedAt = clock;
    rune
      ..strike()
      ..label = '=='
      ..solve(after: 0.5);
    ctx.audio
      ..runeHit()
      ..runeSolved();
    // ponte != 2: a condição é falsa e o ramo do else nem chega a rodar,
    // porque o martelo já não tem o que esmagar.
    ctx.board
      ..show(program.lines, title: 'IF / ELSE', active: program.condition ? 1 : 3)
      ..write(EqualsBugProgram.variable, program.value);
    ctx.announce('UM = GUARDA, DOIS == COMPARAM');
    cleanUp();
    final boss = ctx.boss
      ..charge = 0
      ..hurt(direction: ctx.player.position.x < LogicBridgeArena.centerX ? 1 : -1, heavy: true);
    ctx.world
      ..add(
        CodeGlyph(
          position: rune.position - Vector2(0, 60),
          text: '==',
          color: logicGreen,
          fontSize: 22,
        ),
      )
      ..add(GlowPulse(position: boss.corePosition, color: logicGreen, radius: 180, duration: 0.5))
      ..add(
        SparkBurst(
          position: boss.corePosition,
          color: logicGreen,
          hotColor: logicCyanHot,
          count: 24,
          speed: 380,
          spread: math.pi * 2,
          life: 0.5,
        ),
      );
    ctx.overlay.flash(logicGreen, alpha: 0.25, duration: 0.35);
    ctx.time.hitStop(0.08);
    ctx.camera.shake(amplitude: 5 * logicFeedbackScale, duration: 0.3);
    return true;
  }

  double _fixedAt = -1;

  @override
  void update(double dt) {
    super.update(dt);
    if (done) return;
    if (!alive) {
      cancel();
      return;
    }
    clock += dt;
    final ctx = context;
    if (fixed) {
      if (clock - _fixedAt >= equalsBugFixedPause) {
        finish(AttackOutcome(hit: wasHit, solved: true));
      }
      return;
    }
    if (!impacted) {
      ctx.boss.charge = (clock / equalsBugWindup).clamp(0.0, 1.0);
      chargeZones((clock / equalsBugWindup).clamp(0.0, 1.0));
      if (clock >= equalsBugWindup - 0.28) ctx.boss.hold(SentinelSheet.ifElse, 1);
      if (clock >= equalsBugWindup) {
        // O = guardou o 2: a Memória muda e os dois lados explodem.
        ctx.board
          ..write(EqualsBugProgram.variable, program.memoryAfter)
          ..activeLine = 1;
        smash([ArenaSide.left, ArenaSide.right], 'bug do =');
        rune
          ..caption = ''
          ..leave();
        ctx.audio.bug();
      }
      return;
    }
    _after += dt;
    tickWaves();
    if (wavesDone && _after >= equalsBugRetryPause) {
      finish(AttackOutcome(hit: wasHit));
    }
  }

  @override
  void onRemove() {
    final rune = _rune;
    if (rune != null && !fixed && rune.isMounted) rune.leave();
    super.onRemove();
  }
}

/// Uma onda do martelo em andamento: a frente, para onde corre e as
/// explosões que faltam no caminho.
class _Wave {
  _Wave(this.front, this.origin, this.dir, this.bursts);

  final GroundWaveFront front;
  final double origin;
  final double dir;
  final List<double> bursts;

  /// O dano no jogador já foi decidido.
  bool checked = false;
}
