// A luta contra a Sentinela do Fluxo em três atos (`sentinel_acts.dart`),
// no mesmo molde do `CartographerDirector` dos Grafos: cartões de ato,
// pisos de vida, janelas de contra-ataque com no máximo três golpes, queda
// custando uma vida, derrota recomeçando do Ato I na própria fase e
// vitória registrando a conquista.
//
// Cada rodada é um ataque (`attacks/`): o ataque escreve o programa no
// Terminal e na Memória e devolve quanto tempo de contra-ataque o jogador
// ganhou. Só nessa janela a espada fere.

import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../hub/phone/hub_shop.dart';
import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/hud/boss_hud.dart';
import '../../../shared/player/player.dart';
import '../attacks/for_attack.dart';
import '../attacks/fury_attack.dart';
import '../attacks/if_else_attack.dart';
import '../attacks/sentinel_attack.dart';
import '../attacks/while_attack.dart';
import '../audio/logica_audio.dart';
import '../code/code_programs.dart';
import '../fx/logic_fx.dart';
import '../fx/logica_clips.dart';
import '../../../shared/hud/code_panels.dart';
import '../logica_assets.dart';
import '../logica_fx_config.dart';
import '../world/bridge_arena.dart';
import '../world/code_rune.dart';
import 'sentinel_acts.dart';
import 'sentinel_boss.dart';
import 'sentinel_config.dart';
import 'sentinel_sword_combat.dart';

enum SentinelStage {
  /// Antes da vinheta de abertura (o primeiro quadro).
  waiting,
  cinematic,
  attack,
  exposed,

  /// Fim do repouso: o golpe que expulsa o jogador da plataforma dela.
  repel,
  recover,
  actBreak,
  defeated,
  victory,
}

class SentinelDirector extends Component {
  SentinelDirector({
    required this.world,
    required this.boss,
    required this.player,
    required this.arena,
    required this.board,
    required this.hud,
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.time,
    required this.audio,
    required this.clips,
    required this.onVictory,
    required this.onRestart,
    this.onAwaitRetry,
    this.onActChanged,
    math.Random? random,
  }) : random = random ?? math.Random();

  final World world;
  final SentinelBoss boss;
  final Player player;
  final LogicBridgeArena arena;
  final CodeBoard board;
  final BossHud hud;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final LogicaAudio audio;
  final LogicaClips clips;
  final void Function() onVictory;

  /// Põe o jogador de volta na arena depois de uma derrota.
  final void Function() onRestart;

  /// Chamado quando o cartão de derrota termina, com a função que recomeça a
  /// luta. Sem ele, a luta recomeça sozinha.
  final void Function(void Function() restart)? onAwaitRetry;

  /// O ato [index] começou (o jogo troca o céu).
  final void Function(int index)? onActChanged;
  final math.Random random;


  late final SentinelSwordCombat sword = SentinelSwordCombat(
    world: world,
    player: player,
    boss: boss,
    cameraDirector: cameraDirector,
    overlay: overlay,
    time: time,
  );

  late final AttackContext context = AttackContext(
    world: world,
    boss: boss,
    player: player,
    arena: arena,
    board: board,
    clips: clips,
    audio: audio,
    camera: cameraDirector,
    overlay: overlay,
    time: time,
    announce: hud.announce,
    hurt: hurtPlayer,
    random: random,
  );

  SentinelStage _stage = SentinelStage.waiting;
  SentinelStage get stage => _stage;
  double _timer = 0;
  double _cardClock = 0;
  bool _bossCard = false;

  int _act = 0;
  int get actIndex => _act;
  SentinelAct get act => sentinelActs[_act];

  int hp = sentinelMaxHp;
  bool get isDefeated => hp <= 0;
  double get hpFraction => hp / sentinelMaxHp;
  bool get actBroken => hp <= act.hpFloor;

  /// Marcas da barra de vida: o piso de cada ato.
  List<double> get thresholds => [
    for (final a in sentinelActs)
      if (a.hpFloor > 0) a.hpFloor / sentinelMaxHp,
  ];

  SentinelAttackRun? _attack;
  SentinelAttackRun? get attack => _attack;
  SentinelAttack? _attackKind;
  SentinelAttack? get attackKind => _attackKind;

  /// Ataques já lançados no ato (escolhe o próximo da lista).
  int _round = 0;

  /// Próximo ataque forçado pela tecla de debug.
  SentinelAttack? _forced;

  /// O bug do `=` está em jogo (fim do Ato I).
  bool _finale = false;
  bool get inFinale => _finale;

  double _exposedTotal = 1;
  int _hitsThisWindow = 0;
  int get hitsThisWindow => _hitsThisWindow;

  double get exposedFraction => _stage == SentinelStage.exposed
      ? (_timer / _exposedTotal).clamp(0.0, 1.0)
      : 0;

  bool get fighting =>
      _stage != SentinelStage.waiting &&
      _stage != SentinelStage.defeated &&
      _stage != SentinelStage.victory;

  bool get started => _stage != SentinelStage.waiting;

  /// O HUD some nas cinemáticas grandes (atos, derrota, vitória).
  bool get hudHidden =>
      _stage == SentinelStage.cinematic ||
      _stage == SentinelStage.defeated ||
      (_stage == SentinelStage.victory && overlay.isActive);

  String get actLabel => switch (_stage) {
    SentinelStage.waiting => sentinelName,
    SentinelStage.cinematic => act.label,
    SentinelStage.victory => 'FLUXO ENCERRADO',
    SentinelStage.defeated => 'LACO INTERROMPIDO',
    SentinelStage.exposed => '${act.numeral} · CONTRA-ATAQUE',
    SentinelStage.attack when _finale => '${act.numeral} · BUG',
    SentinelStage.attack when _attackKind != null =>
      '${act.numeral} · ${_attackKind!.title}',
    _ => act.label,
  };

  // ---------------------------------------------------------------------------
  // Começo, atos e cinemáticas
  // ---------------------------------------------------------------------------

  /// A fase abriu: a luta começa já com a vinheta (cartão do boss e do
  /// Ato I).
  void begin() {
    if (_stage != SentinelStage.waiting) return;
    _beginAct(0, bossCard: true);
  }

  void _beginAct(int index, {bool bossCard = false}) {
    _cancelAttack();
    _act = index;
    _round = 0;
    _finale = false;
    _stage = SentinelStage.cinematic;
    _bossCard = bossCard;
    _timer = sentinelActCardDuration + (bossCard ? sentinelBossCardDuration : 0);
    _cardClock = 0;
    board.clear();
    arena
      ..numbered = act.numbered
      ..orangeActive = true
      ..clearWarnings();
    audio.act(index);
    onActChanged?.call(index);
    player.controlsLocked = true;
    boss
      ..shielded = false
      ..enraged = false
      ..charge = 0
      ..faceTowards(player.position.x)
      ..play(SentinelSheet.actShift, step: 0.2);
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = bossCard ? sentinelName : act.label
      ..caption = bossCard ? 'if · for · while  —  leia o codigo' : act.tagline
      ..flash(index == 2 ? logicMagma : logicCyan, alpha: 0.3 + 0.1 * index, duration: 0.6);
    dim.target = 0.6;
    time.hitStop(0.08);
    _framed = false;
    cameraDirector
      ..releaseFrame()
      ..frame(focus: boss.bodyCenter, zoom: logicCinematicZoom)
      ..shake(amplitude: (2.0 + 2 * index) * logicFeedbackScale, duration: 1.2)
      ..kickZoom(amount: 0.05, duration: 0.6);
    world
      ..add(
        GlowPulse(
          position: boss.corePosition,
          color: index == 2 ? logicMagma : logicCyan,
          radius: 220,
          duration: 1.2,
        ),
      )
      ..add(
        ShockRing(
          position: boss.position.clone(),
          color: logicCyanHot,
          width: 520,
          height: 70,
          duration: 0.7,
        ),
      );
  }

  void _endCinematic() {
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    player.controlsLocked = false;
    _frameArena();
    boss.rest();
    _stage = SentinelStage.recover;
    _timer = sentinelAttackGap;
    hud.announce(_act == 0 ? 'leia o Terminal!' : act.tagline);
  }

  /// Qualquer tecla pula o cartão depois de [sentinelCardSkipAfter] s.
  bool skipCard() {
    if (_stage != SentinelStage.cinematic || _cardClock < sentinelCardSkipAfter) {
      return false;
    }
    _endCinematic();
    return true;
  }

  /// A câmera da luta: segue o jogador puxando um pouco para a Sentinela.
  /// [wide]: abre para mostrar as cinco pontes (o `for` e a fúria).
  void _frameArena({bool wide = false}) {
    if (_wide == wide && _framed) return;
    _wide = wide;
    _framed = true;
    cameraDirector.frame(
      focus: Vector2(LogicBridgeArena.centerX, logicFloorTop - 110),
      weight: wide ? logicArenaWideWeight : logicArenaFrameWeight,
      zoom: wide ? logicArenaWideZoom : logicArenaFrameZoom,
    );
  }

  bool _wide = false;
  bool _framed = false;

  /// Fim do ato: o próximo começa (com 1 de vida de volta ao jogador).
  void _advanceAct() {
    if (_act + 1 >= sentinelActs.length) {
      _enterVictory();
      return;
    }
    player.hp = math.min(player.maxHp, player.hp + 1);
    _beginAct(_act + 1);
  }

  // ---------------------------------------------------------------------------
  // Ataques e janelas
  // ---------------------------------------------------------------------------

  SentinelAttack _nextKind() {
    final forced = _forced;
    if (forced != null) {
      _forced = null;
      return forced;
    }
    if (_act == sentinelActs.length - 1 && hp <= sentinelFuryHp) {
      return SentinelAttack.fury;
    }
    return act.attacks[_round % act.attacks.length];
  }

  SentinelAttackRun _create(SentinelAttack kind) {
    final windup = ifElseWindupByAct[_act.clamp(0, ifElseWindupByAct.length - 1)];
    return switch (kind) {
      // No começo do Ato I só os operadores de ordem; depois, todos.
      SentinelAttack.ifElse => IfElseAttack(
        context,
        windup: windup,
        ops: _act == 0 && _round < 2
            ? const [
                CompareOp.greaterEqual,
                CompareOp.lessEqual,
                CompareOp.greater,
                CompareOp.less,
              ]
            : CompareOp.values,
      ),
      // O primeiro for do Ato II é o contado; depois, as variações.
      SentinelAttack.forLoop => ForAttack(
        context,
        variants: _act == 1 && _round == 0
            ? const [ForVariant.counted]
            : ForVariant.values,
      ),
      SentinelAttack.whileCrystal => WhileCrystalAttack(context),
      SentinelAttack.whileCounter => WhileCounterAttack(context),
      SentinelAttack.fury => FuryAttack(context),
    };
  }

  void _startAttack() {
    final kind = _nextKind();
    _startRun(_create(kind), kind);
    _round++;
  }

  void _startRun(SentinelAttackRun run, SentinelAttack? kind) {
    // Cada programa começa com a Memória limpa (só as variáveis dele).
    board.clear();
    _attackKind = kind;
    // Tomada aberta quando o jogador precisa ver a arena inteira: as cinco
    // pontes do `for` e o alvo que quebra o `while` (cristal, runa).
    _frameArena(wide: kind != null && kind != SentinelAttack.ifElse);
    _attack = run..onFinished = _onAttackFinished;
    _shieldHintShown = false;
    _stage = SentinelStage.attack;
    world.add(run);
  }

  void _startFinale() {
    _finale = true;
    _startRun(EqualsBugAttack(context), null);
  }

  void _onAttackFinished(AttackOutcome outcome) {
    _attack = null;
    if (_stage != SentinelStage.attack) return;
    if (_finale) {
      if (outcome.solved) {
        _finale = false;
        _advanceAct();
      } else {
        _recover(equalsBugRetryPause * 0.5);
      }
      return;
    }
    if (actBroken) {
      _onActBroken();
      return;
    }
    if (outcome.counter > 0) {
      _expose(outcome.counter);
    } else {
      _recover(sentinelAttackGap);
    }
  }

  void _expose(double seconds) {
    _stage = SentinelStage.exposed;
    _timer = seconds;
    _exposedTotal = seconds;
    _hitsThisWindow = 0;
    board
      ..clearCode()
      ..title = 'TERMINAL';
    boss.stun();
    _frameArena();
    audio.exposed();
    hud.announce('CONTRA-ATAQUE!');
    world.add(
      GlowPulse(
        position: boss.corePosition,
        color: logicAmberHot,
        radius: 120,
        duration: 0.4,
      ),
    );
  }

  void _recover(double seconds) {
    _stage = SentinelStage.recover;
    _timer = seconds;
    _attackKind = null;
    boss.rest();
    if (_stage != SentinelStage.cinematic) _frameArena();
  }

  void _cancelAttack() {
    _attack?.cancel();
    _attack = null;
    _attackKind = null;
    boss
      ..shielded = false
      ..charge = 0;
  }

  /// A vida chegou ao piso: o golpe em andamento para e, depois de uma
  /// pausa, vem o fim do ato.
  void _onActBroken() {
    _cancelAttack();
    _pushOffPlatform();
    _stage = SentinelStage.actBreak;
    _timer = sentinelActBreakPause;
    board.clearCode();
    boss.play(SentinelSheet.hurt, step: 0.1);
    audio.enrage();
    hud.announce(act.finale == SentinelFinale.equalsBug ? 'O FLUXO TRAVA...' : 'O FLUXO MUDA!');
    overlay.flash(logicAmberHot, alpha: 0.4, duration: 0.5);
    time.hitStop(0.1);
    cameraDirector.shake(amplitude: 8 * logicFeedbackScale, duration: 0.5);
    world.add(
      ShockRing(
        position: boss.position.clone(),
        color: logicAmberHot,
        width: 460,
        height: 64,
      ),
    );
  }

  void _afterActBreak() {
    if (act.finale == SentinelFinale.equalsBug) {
      _startFinale();
    } else {
      _advanceAct();
    }
  }

  // ---------------------------------------------------------------------------
  // Espada, cristais, runas
  // ---------------------------------------------------------------------------

  /// A espada encostou em algo.
  void onSwordContact(PositionComponent target) {
    if (player.controlsLocked) return;
    if (target is BridgeCrystal) {
      if (arena.activate(target)) {
        audio.crystal();
        world.add(
          GlowPulse(
            position: target.position - Vector2(0, 40),
            color: target.orange ? logicAmber : logicCyan,
            radius: 95,
            duration: 0.4,
          ),
        );
      }
      return;
    }
    if (target is CodeRune) {
      final run = _attack;
      final used = switch (run) {
        EqualsBugAttack() => run.trySword(target),
        WhileCounterAttack() => run.trySword(target),
        FuryAttack() => run.trySword(target),
        _ => false,
      };
      if (used) {
        world.add(CombatFlash.hit(target.position.clone()));
        cameraDirector.shake(amplitude: 3 * logicFeedbackScale, duration: 0.15);
      }
      return;
    }
    if (target is! SentinelBoss || isDefeated || !fighting) return;
    if (_stage != SentinelStage.exposed ||
        boss.shielded ||
        actBroken ||
        _hitsThisWindow >= sentinelMaxHitsPerWindow) {
      boss.deflect();
      sword.deflect();
      audio.deflect();
      final away = player.position.x < boss.position.x ? -1.0 : 1.0;
      // O tranco não pode jogar o jogador para fora da arena fechada.
      player.position.x = (player.position.x + away * sentinelDeflectRecoil)
          .clamp(LogicBridgeArena.fightLeft + 20, LogicBridgeArena.fightRight - 20);
      if (_stage == SentinelStage.attack && !_shieldHintShown) {
        _shieldHintShown = true;
        hud.announce(_deflectHint());
      }
      return;
    }
    final heavy = player.attack.swing == SwordSwing.second;
    final damage = (heavy ? sentinelFinisherDamage : sentinelSwingDamage) +
        PlayerCombatBonuses.instance.bonusDamage;
    hp = math.max(act.hpFloor, hp - damage);
    _hitsThisWindow++;
    if (_hitsThisWindow >= sentinelMaxHitsPerWindow) {
      _timer = math.min(_timer, sentinelRecoverAfterLastHit);
    }
    boss.hurt(direction: player.position.x < boss.position.x ? 1 : -1, heavy: heavy);
    sword.hit(damage: damage, heavy: heavy);
    audio.bossHit();
    if (isDefeated) {
      _enterVictory();
    } else if (actBroken) {
      _onActBroken();
    }
  }

  bool _shieldHintShown = false;

  // ---------------------------------------------------------------------------
  // Repulsão: o fim do repouso
  // ---------------------------------------------------------------------------

  double _repelClock = 0;
  bool _repelled = false;

  /// O repouso acabou: ela ergue o martelo e retoma a plataforma.
  void _startRepel() {
    _stage = SentinelStage.repel;
    _repelClock = 0;
    _repelled = false;
    _attackKind = null;
    board
      ..clearCode()
      ..title = 'TERMINAL';
    boss
      ..faceTowards(player.position.x)
      ..hold(SentinelSheet.ifElse, 0);
    audio.hammerWindup();
    if (playerOnBossFloor) {
      hud.announce('SAIA DA PLATAFORMA!');
    }
    world.add(
      ShockRing(
        position: Vector2(boss.position.x, logicFloorTop),
        color: logicCyan,
        width: LogicBridgeArena.centerWidth,
        height: 40,
        duration: sentinelRepelWindup,
      ),
    );
  }

  void _tickRepel(double dt) {
    _repelClock += dt;
    if (!_repelled) {
      boss.charge = (_repelClock / sentinelRepelWindup).clamp(0.0, 1.0);
      if (_repelClock >= sentinelRepelWindup - 0.18) {
        boss.hold(SentinelSheet.ifElse, 1);
      }
      if (_repelClock >= sentinelRepelWindup) _repelSlam();
      return;
    }
    if (_repelClock >= sentinelRepelWindup + sentinelRepelAfter) {
      _recover(sentinelAttackGap * 0.6);
    }
  }

  /// O martelo bate no chão dela: uma onda que só empurra (sem dano).
  void _repelSlam() {
    _repelled = true;
    boss
      ..charge = 0
      ..hold(SentinelSheet.ifElse, 2);
    audio.hammerImpact();
    time.hitStop(0.05);
    cameraDirector
      ..shake(amplitude: 6 * logicFeedbackScale, duration: 0.35)
      ..punch(Vector2(0, 1), amount: 6 * logicFeedbackScale, duration: 0.25);
    final foot = Vector2(boss.position.x, logicFloorTop);
    world
      ..add(GlowPulse(position: foot, color: logicCyanHot, radius: 190, squash: 0.45, duration: 0.35))
      ..add(
        ShockRing(
          position: foot,
          color: logicCyanHot,
          width: LogicBridgeArena.centerWidth + 80,
          height: 56,
          duration: 0.45,
        ),
      )
      ..add(DebrisBurst(position: foot - Vector2(0, 4), groundY: logicFloorTop, count: 10));
    boss.add(
      TimerComponent(
        period: 0.2,
        removeOnFinish: true,
        onTick: () {
          if (boss.sheet == SentinelSheet.ifElse) boss.hold(SentinelSheet.ifElse, 3);
        },
      ),
    );
    _pushOffPlatform();
  }

  /// O jogador está no chão central (de pé ou no ar logo acima dele).
  bool get playerOnBossFloor {
    final p = player.position;
    return (p.x - LogicBridgeArena.centerX).abs() <=
            LogicBridgeArena.centerWidth / 2 &&
        p.y <= logicFloorTop + 30;
  }

  /// Arremessa o jogador do chão dela para longe: o refúgio do lado em
  /// que ele está (ou a ponte, se o refúgio tiver caído). Não fere: é o
  /// empurrão da onda da Árvore, mas num arco alto que sempre pousa em
  /// chão firme. Devolve se arremessou.
  bool _pushOffPlatform() {
    if (!playerOnBossFloor || player.isDefeated || player.isRespawning) {
      return false;
    }
    final left = player.position.x < LogicBridgeArena.centerX;
    final side = left ? 0 : 1;
    final landing = [
      arena.refuges[side],
      ...arena.banks[side].platforms.reversed,
    ].firstWhere((p) => p.isSolid, orElse: () => arena.refuges[side]);
    player.launchTo(
      Vector2(landing.centerX, landing.platformTopY),
      rise: sentinelRepelRise,
    );
    world.add(
      SparkBurst(
        position: player.position - Vector2(0, 40),
        color: logicCyan,
        hotColor: logicCyanHot,
        count: 12,
        speed: 240,
      ),
    );
    return true;
  }

  String _deflectHint() => switch (_attackKind) {
    SentinelAttack.whileCrystal => 'golpeie o cristal laranja',
    SentinelAttack.whileCounter ||
    SentinelAttack.fury => 'golpeie a runa x = x + 1',
    SentinelAttack.forLoop => 'espere o fim do laco',
    _ => 'desvie do golpe para contra-atacar',
  };

  // ---------------------------------------------------------------------------
  // Dano no jogador, derrota e vitória
  // ---------------------------------------------------------------------------

  /// Dano no jogador vindo de [direction]; se ele cair, a luta recomeça.
  bool hurtPlayer(int damage, String reason, double direction) {
    if (_stage == SentinelStage.defeated ||
        _stage == SentinelStage.victory ||
        _stage == SentinelStage.cinematic) {
      return false;
    }
    if (!player.takeCombatDamage(damage, reason: reason)) return false;
    if (direction != 0) {
      player.knockback(direction: direction, speedX: 160, speedY: 220);
    } else {
      player.stagger(direction: player.position.x < boss.position.x ? -1 : 1);
    }
    _onPlayerHurt();
    return true;
  }

  void _onPlayerHurt() {
    final chest = player.position - Vector2(0, 48);
    world
      ..add(CombatFlash.hit(chest))
      ..add(SparkBurst(position: chest, color: logicDanger, count: 10, speed: 260));
    overlay.flash(logicDanger, alpha: 0.3, duration: 0.3);
    cameraDirector.shake(amplitude: 7 * logicFeedbackScale, duration: 0.3);
    time.hitStop(0.06);
    if (player.isDefeated) _enterDefeated();
  }

  /// O jogador caiu das pontes: perde [sentinelFallDamage] vida (e, se
  /// zerar, a luta recomeça). Depois da vitória a queda não custa nada.
  void onPlayerFell() {
    if (_stage == SentinelStage.defeated || _stage == SentinelStage.victory) {
      return;
    }
    if (!player.takeCombatDamage(sentinelFallDamage, reason: 'queda')) return;
    cameraDirector.shake(amplitude: 6, duration: 0.25);
    if (player.isDefeated) _enterDefeated();
  }

  void _enterDefeated() {
    _cancelAttack();
    _finale = false;
    _stage = SentinelStage.defeated;
    _timer = sentinelDefeatDuration;
    board.clear();
    arena.clearWarnings();
    player.controlsLocked = true;
    boss.rest();
    audio.defeat();
    hud.announce('DERROTA');
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'DERROTA'
      ..caption = 'o laco continua... tente de novo'
      ..flash(logicDanger, alpha: 0.5, duration: 0.6);
    dim.target = 1;
    _framed = false;
    time
      ..hitStop(0.15)
      ..slowMotion(1.0, 0.3);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: player.position - Vector2(0, 40), zoom: 1.2)
      ..shake(amplitude: 8 * logicFeedbackScale, duration: 0.5);
  }

  /// Recomeça do Ato I na própria fase.
  /// O cartão de derrota acabou: pergunta ao jogo (janela de derrota) ou
  /// recomeça direto.
  void _awaitRetry() {
    final ask = onAwaitRetry;
    if (ask == null) {
      _restart();
    } else {
      ask(_restart);
    }
  }

  void _restart() {
    hp = sentinelMaxHp;
    player.resetCombat();
    onRestart();
    _beginAct(0);
  }

  void _enterVictory() {
    _cancelAttack();
    _finale = false;
    _stage = SentinelStage.victory;
    _timer = sentinelVictoryCardDuration;
    board.clear();
    arena.stabilize();
    player.controlsLocked = true;
    boss
      ..charge = 0
      ..play(SentinelSheet.defeat, step: 0.26);
    audio
      ..deathCrack()
      ..victory();
    hud.announce('FLUXO ENCERRADO');
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = 'FLUXO ENCERRADO'
      ..caption = 'a Sentinela se desliga'
      ..flash(logicCyanHot, alpha: 0.6, duration: 1.0);
    dim.target = 0.5;
    _framed = false;
    time
      ..hitStop(0.2)
      ..slowMotion(1.6, 0.3);
    cameraDirector
      ..releaseFrame()
      ..frame(focus: boss.bodyCenter, zoom: logicCinematicZoom)
      ..shake(amplitude: 10 * logicFeedbackScale, duration: 0.8);
    world
      ..add(GlowPulse(position: boss.corePosition, color: logicCyanHot, radius: 320, duration: 0.9))
      ..add(
        ShockRing(
          position: boss.position.clone(),
          color: logicCyanHot,
          width: 700,
          height: 90,
          duration: 0.7,
        ),
      );
    _victoryCracks = 0;
    onVictory();
  }

  int _victoryCracks = 0;

  static const _deathWords = ['break;', 'return;', '}', 'exit(0)', 'fim'];

  // ---------------------------------------------------------------------------
  // Quadro a quadro
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    _watchdog();
    if (_stage != SentinelStage.waiting &&
        _stage != SentinelStage.victory &&
        _stage != SentinelStage.attack) {
      boss.faceTowards(player.position.x);
    }
    switch (_stage) {
      case SentinelStage.waiting:
        break;
      case SentinelStage.cinematic:
        _timer -= dt;
        _cardClock += dt;
        if (_bossCard && _timer <= sentinelActCardDuration) {
          _bossCard = false;
          _cardClock = sentinelCardSkipAfter;
          overlay
            ..title = act.label
            ..caption = act.tagline
            ..flash(logicCyan, alpha: 0.3, duration: 0.5);
          audio.announce();
        }
        if (_timer <= 0) _endCinematic();
      case SentinelStage.attack:
        break;
      case SentinelStage.exposed:
        _timer -= dt;
        if (_timer <= 0) _startRepel();
      case SentinelStage.repel:
        _tickRepel(dt);
      case SentinelStage.recover:
        _timer -= dt;
        if (_timer <= 0) {
          if (_finale) {
            _startFinale();
          } else {
            _startAttack();
          }
        }
      case SentinelStage.actBreak:
        _timer -= dt;
        if (_timer <= 0) _afterActBreak();
      case SentinelStage.defeated:
        if (_timer > 0) {
          _timer -= dt;
          if (_timer <= 0) _awaitRetry();
        }
      case SentinelStage.victory:
        _tickVictory(dt);
    }
  }

  /// Rede de segurança contra a luta travada:
  /// - o jogador pode zerar a vida por fora do diretor (os mobs batem
  ///   direto no Player): sem isso o ataque se cancela sozinho, ninguém
  ///   avisa o diretor e a Sentinela fica parada na pose do golpe;
  /// - um ataque que terminou sem chamar [onFinished] (cancelado por
  ///   dentro) não pode deixar o diretor esperando para sempre.
  void _watchdog() {
    if (fighting && _stage != SentinelStage.cinematic && player.isDefeated) {
      _enterDefeated();
      return;
    }
    if (_stage == SentinelStage.attack) {
      final run = _attack;
      if (run == null || run.done) {
        _attack = null;
        if (_finale) {
          _recover(equalsBugRetryPause * 0.5);
        } else if (actBroken) {
          _onActBroken();
        } else {
          _recover(sentinelAttackGap);
        }
      }
    }
  }

  void _tickVictory(double dt) {
    final before = _timer;
    _timer -= dt;
    // Rachaduras de luz enquanto ela desmorona.
    final elapsed = sentinelVictoryCardDuration - _timer;
    if (_victoryCracks < 5 && elapsed >= 0.3 + _victoryCracks * 0.28) {
      _victoryCracks++;
      final at = boss.corePosition +
          Vector2((_victoryCracks.isEven ? 1 : -1) * (14.0 + _victoryCracks * 10), -30.0 + _victoryCracks * 16);
      world
        ..add(GlowPulse(position: at, color: logicCyanHot, radius: 90, duration: 0.3))
        ..add(CodeGlyph(position: at, text: _deathWords[_victoryCracks - 1], color: logicCyanHot));
      audio.deathCrack();
      cameraDirector.shake(amplitude: 4 * logicFeedbackScale, duration: 0.2);
      if (_victoryCracks == 5) {
        audio.deathFinal();
        overlay.flash(logicCyanHot, alpha: 0.7, duration: 0.7);
      }
    }
    if (before > 0 && _timer <= 0) {
      overlay
        ..letterbox = false
        ..title = ''
        ..caption = '';
      dim.target = 0;
      player.controlsLocked = false;
      cameraDirector.releaseFrame();
    }
    if (_timer <= 0) boss.fade = math.min(0.5, boss.fade + dt * 0.3);
  }

  // ---------------------------------------------------------------------------
  // Debug
  // ---------------------------------------------------------------------------

  /// Leva a vida ao piso do ato (no Ato III, vence).
  void skipAct() {
    if (!fighting || _stage == SentinelStage.cinematic) return;
    hp = act.hpFloor;
    if (isDefeated) {
      _enterVictory();
    } else if (_stage != SentinelStage.actBreak && !_finale) {
      _onActBroken();
    }
  }

  /// Tira [amount] de vida, respeitando o piso do ato.
  void debugDamage(int amount) {
    if (!fighting || isDefeated) return;
    hp = math.max(act.hpFloor, hp - amount);
    if (isDefeated) {
      _enterVictory();
    } else if (actBroken && _stage != SentinelStage.actBreak && !_finale) {
      _onActBroken();
    }
  }

  /// O próximo ataque é [kind] (começa já se ela estiver esperando).
  void debugNextAttack(SentinelAttack kind) {
    if (!fighting || _finale) return;
    _forced = kind;
    if (_stage == SentinelStage.exposed || _stage == SentinelStage.repel) {
      _pushOffPlatform();
    }
    if (_stage == SentinelStage.recover ||
        _stage == SentinelStage.exposed ||
        _stage == SentinelStage.repel) {
      _timer = 0;
      _stage = SentinelStage.recover;
    }
  }
}
