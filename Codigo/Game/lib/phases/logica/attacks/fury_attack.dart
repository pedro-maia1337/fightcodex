// A fúria final (Ato III, vida baixa): os três ataques juntos. A Sentinela
// entra no `while (x < 3)` sem incremento (escudo, tiros, a runa
// `x = x + 1`) e, dentro do laço, alterna o martelo do if/else e os orbes
// do for. Só a runa acaba com o laço; aí vem a janela mais longa.

import 'package:flame/components.dart';

import '../boss/sentinel_config.dart';
import '../fx/logica_clips.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';
import 'for_attack.dart';
import 'if_else_attack.dart';
import 'sentinel_attack.dart';
import 'while_attack.dart';

class FuryAttack extends SentinelAttackRun {
  FuryAttack(super.context);

  late final CounterLoop loop;
  BoltGun? _gun;
  SpriteAnimationComponent? _dome;
  SentinelAttackRun? _inner;
  int _round = 0;
  double _gap = 0.8;
  double _broken = -1;

  @override
  Future<void> onLoad() async {
    final ctx = context;
    ctx.boss
      ..enraged = true
      ..shielded = true;
    loop = CounterLoop(ctx, onSolved: _onSolved);
    ctx.board
      ..show(loop.program.lines, title: 'FURIA', active: 1)
      ..glitch = true;
    await loop.start();
    _dome = ctx.clips.make(
      LogicaClip.shieldDome,
      ctx.boss.position + Vector2(0, 6),
      scale: 2.2,
      priority: logicPriorityBossFx,
      opacity: 0.55,
    );
    await ctx.world.add(_dome!);
    _gun = BoltGun(
      context: ctx,
      warning: (_) => 0.7,
      interval: (_) => whileCounterFuryInterval,
      onHit: () => hurt('disparo da furia', 0),
    );
    await ctx.world.add(_gun!);
    ctx.audio.enrage();
    ctx.announce('FURIA: while (x < 3) { if... for... }');
  }

  bool trySword(PositionComponent target) {
    if (loop.trySword(target)) return true;
    final inner = _inner;
    if (inner is EqualsBugAttack) return inner.trySword(target);
    return false;
  }

  void _onSolved() {
    _broken = 0;
    final ctx = context;
    _inner?.cancel();
    _inner = null;
    _gun?.stop();
    _dome?.removeFromParent();
    _dome = null;
    ctx.boss
      ..shielded = false
      ..play(SentinelSheet.idle, step: 0.2, loop: true);
    ctx.board
      ..show(loop.program.lines, title: 'FURIA')
      ..glitch = false;
    ctx.audio.shieldBreak();
    ctx.announce('x = 3: o laco da furia acaba!');
    ctx.world.add(
      ctx.clips.make(
        LogicaClip.shieldShatter,
        ctx.boss.bodyCenter,
        scale: 2.2,
        priority: logicPriorityImpactFx,
      ),
    );
    ctx.time.hitStop(0.08);
    ctx.camera.shake(amplitude: 7 * logicFeedbackScale, duration: 0.4);
  }

  void _nextInner() {
    final ctx = context;
    _round++;
    final SentinelAttackRun inner = _round.isOdd
        ? IfElseAttack(ctx, windup: ifElseFuryWindup, title: 'FURIA · IF')
        : ForAttack(
            ctx,
            lead: forFuryReadLead,
            counter: 0,
            title: 'FURIA · FOR',
          );
    inner.onFinished = (_) {
      _inner = null;
      _gap = 0.6;
      if (!done && _broken < 0) {
        ctx.board.glitch = true;
        ctx.boss.hold(SentinelSheet.whileChannel, 3);
      }
    };
    _inner = inner;
    ctx.world.add(inner);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (done) return;
    if (!alive) {
      cancel();
      return;
    }
    if (_broken >= 0) {
      _broken += dt;
      if (_broken >= whileBreakPause) {
        finish(AttackOutcome(counter: whileCounterWindow + 0.8, hit: wasHit));
      }
      return;
    }
    // O tiro do laço vem do peito, qualquer que seja a pose.
    if (_inner == null) {
      _gap -= dt;
      if (_gap <= 0) _nextInner();
    }
    // A fúria pega os acertos dos golpes de dentro também.
    if (_inner?.wasHit ?? false) wasHit = true;
  }

  @override
  void cleanUp() {
    _inner?.cancel();
    _inner = null;
    _gun?.stop();
    _gun?.removeFromParent();
    _dome?.removeFromParent();
    _dome = null;
    if (isLoaded) loop.stop();
    context.boss
      ..shielded = false
      ..enraged = false;
    context.board.glitch = false;
  }
}
