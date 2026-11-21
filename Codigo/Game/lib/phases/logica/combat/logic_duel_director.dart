// Conduz a câmera e os efeitos do duelo: abertura, enquadramento de cada
// golpe da Sentinela, fúria na metade da vida, vitória e derrota. Segue o
// roteiro do `FuryDirector`/`StrikeFeedback` da Árvore Binária.

import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/hud/boss_hud.dart';
import '../../../shared/player/player.dart';
import '../duel/logic_guardian.dart';
import '../fx/logic_fx.dart';
import '../fx/temple_atmosphere.dart';
import '../logica_fx_config.dart';

enum DuelStage { intro, playing, defeated, victory }

class LogicDuelDirector extends Component {
  LogicDuelDirector({
    required this.world,
    required this.player,
    required this.boss,
    required this.cameraDirector,
    required this.overlay,
    required this.dim,
    required this.time,
    required this.hud,
    required this.runes,
    required this.floorTop,
    this.onDefeat,
    this.onVictory,
  });

  final World world;
  final Player player;
  final LogicGuardian boss;
  final CameraDirector cameraDirector;
  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final BossHud hud;
  final FloorRunes runes;
  final double floorTop;

  /// Chamado quando a cinemática de derrota termina.
  final void Function()? onDefeat;

  /// Chamado quando a Sentinela termina de cair e a tomada final assenta.
  final void Function()? onVictory;

  final math.Random _random = math.Random();

  DuelStage _stage = DuelStage.playing;
  DuelStage get stage => _stage;

  double _stageClock = 0;
  double _cardRemaining = 0;
  double _bannerRemaining = 0;
  bool _whileActive = false;
  bool _defeatReported = false;
  double? _victoryHold;

  /// Esconde o HUD durante as cinemáticas, como na Árvore.
  bool get inCinematic =>
      _stage == DuelStage.intro || _cardRemaining > 0;

  bool get canHit => _stage == DuelStage.playing;

  String get actLabel => boss.enraged ? 'FASE 2 · FLUXO ACELERADO' : 'FASE 1';

  static const _deathWords = ['break;', 'return;', '}', 'null', 'exit(0)'];

  // -------------------------------------------------------------------------
  // Abertura
  // -------------------------------------------------------------------------

  void startIntro() {
    _stage = DuelStage.intro;
    _stageClock = 0;
    player.controlsLocked = true;
    boss.engaged = false;
    _card(logicBossName, boss.orbSequenceActive
        ? 'acompanhe os pulsos e desvie das explosões'
        : 'if · for · while  —  quebre o fluxo',
        logicIntroDuration);
    overlay.flash(logicCyan, alpha: 0.3, duration: 0.6);
    dim.target = 0.55;
    cameraDirector
      ..frame(
        focus: _bossChest,
        zoom: logicCinematicZoom,
        snap: true,
      )
      ..shake(amplitude: 2 * logicFeedbackScale, duration: 1.2)
      ..kickZoom(amount: 0.05, duration: 0.6);
    world.add(GlowPulse(
      position: boss.corePosition,
      color: logicCyan,
      radius: 220,
      duration: 1.2,
    ));
  }

  /// Pula a abertura depois de um instante mínimo na tela.
  bool skipIntro() {
    if (_stage != DuelStage.intro || _stageClock < logicIntroSkipAfter) {
      return false;
    }
    _endIntro();
    return true;
  }

  void _endIntro() {
    _stage = DuelStage.playing;
    _cardRemaining = 0;
    player.controlsLocked = false;
    boss.engaged = true;
    dim.target = 0;
    cameraDirector.releaseFrame();
    hud.announce('derrote a Sentinela!');
  }

  Vector2 get _bossChest => Vector2(boss.position.x, boss.position.y - 150);

  // -------------------------------------------------------------------------
  // Golpes da Sentinela
  // -------------------------------------------------------------------------

  void onGuardianEvent(GuardianEvent event, Vector2 at) {
    switch (event) {
      case GuardianEvent.ifElseWindup:
        _frameDuel(logicAttackFrameZoom);
        hud.announce(boss.codeAttackLabel ?? 'if (perto) { esmagar(); }');
        _glyph(boss.codeVariableLabel ?? 'if', boss.position + Vector2(0, -300), logicAmberHot);
      case GuardianEvent.ifElseImpact:
        _ifElseImpact(at);
      case GuardianEvent.forWindup:
        _frameDuel(logicAttackFrameZoom);
        hud.announce(boss.codeAttackLabel ?? 'for (i = 0; i < 3; i++) { atirar(); }');
        world.add(GlowPulse(
          position: at,
          color: logicMagma,
          radius: 110,
          duration: 0.6,
          grow: 0.8,
        ));
      case GuardianEvent.forShot:
        _forShot(at);
      case GuardianEvent.forImpact:
        _forImpact(at);
      case GuardianEvent.whileWindup:
        _whileWindup(at);
      case GuardianEvent.whilePulse:
        _whilePulse(at);
      case GuardianEvent.waveImpact:
        world.add(SparkBurst(
          position: at - Vector2(0, 30),
          color: logicCyan,
          hotColor: logicCyanHot,
          count: 16,
          speed: 360,
        ));
      case GuardianEvent.attackEnd:
        _whileActive = false;
        if (_stage == DuelStage.playing) {
          dim.target = 0;
          cameraDirector.releaseFrame();
        }
      case GuardianEvent.enrage:
        _enrage(at);
      case GuardianEvent.deathStart:
        _victory(at);
      case GuardianEvent.deathCrack:
        _deathCrack(at);
      case GuardianEvent.deathFinal:
        _deathFinal(at);
    }
  }

  /// Enquadra boss e jogador juntos enquanto o golpe carrega.
  void _frameDuel(double zoom, {double weight = logicAttackFrameWeight}) {
    if (_stage != DuelStage.playing) return;
    final focus = (_bossChest + player.position - Vector2(0, 60)) / 2;
    cameraDirector.frame(focus: focus, weight: weight, zoom: zoom);
  }

  void _ifElseImpact(Vector2 at) {
    final impactFloor = boss.codeCombatUpdate == null ? floorTop : at.y;
    final ground = Vector2(at.x, impactFloor);
    time.hitStop(0.04);
    cameraDirector
      ..shake(amplitude: 7 * logicFeedbackScale, duration: 0.3)
      ..punch(Vector2(0, 1), amount: 6 * logicFeedbackScale, duration: 0.28)
      ..kickZoom(amount: 0.05, duration: 0.3);
    world
      ..add(LightPillar(position: ground, color: logicAmber))
      ..add(ShockRing(position: ground, color: logicAmberHot, width: 300))
      ..add(GlowPulse(
        position: ground,
        color: logicAmberHot,
        radius: 170,
        squash: 0.45,
        duration: 0.35,
      ))
      ..add(DebrisBurst(position: ground - Vector2(0, 4), groundY: impactFloor))
      ..add(SparkBurst(
        position: ground - Vector2(0, 6),
        color: logicAmber,
        count: 18,
        speed: 420,
        spread: 1.8,
      ));
    runes.energize(at.x, strength: 0.7);
  }

  void _forShot(Vector2 muzzle) {
    final dir = boss.attackDirection.toDouble();
    cameraDirector
      ..shake(amplitude: 2.5 * logicFeedbackScale, duration: 0.15)
      ..punch(Vector2(-dir, 0), amount: 4 * logicFeedbackScale, duration: 0.2);
    world
      ..add(GlowPulse(
        position: muzzle,
        color: logicMagma,
        radius: 120,
        duration: 0.25,
      ))
      ..add(SparkBurst(
        position: muzzle,
        color: logicMagma,
        hotColor: logicAmberHot,
        count: 10,
        speed: 380,
        spread: 0.9,
        angle: dir > 0 ? 0 : math.pi,
        gravity: 400,
        life: 0.3,
      ));
    _glyph(boss.codeVariableLabel ?? 'i=${boss.forShotsFired - 1}', muzzle + Vector2(0, -40), logicAmberHot);
  }

  void _forImpact(Vector2 at) {
    cameraDirector.shake(amplitude: 3 * logicFeedbackScale, duration: 0.2);
    world
      ..add(GlowPulse(position: at, color: logicMagma, radius: 130, duration: 0.3))
      ..add(SparkBurst(
        position: at,
        color: logicMagma,
        hotColor: logicAmberHot,
        count: 14,
        speed: 330,
      ))
      ..add(DebrisBurst(
        position: Vector2(at.x, floorTop - 4),
        groundY: floorTop,
        count: 5,
        speed: 240,
      ));
  }

  void _whileWindup(Vector2 at) {
    _whileActive = true;
    _bannerRemaining = 1.4;
    overlay
      ..mode = CinematicTextMode.banner
      ..title = boss.codeShieldActive ? 'while (cristal_ativo)' : 'while (vivo)'
      ..caption = boss.codeShieldActive ? 'quebre o cristal laranja com J!' : 'pule as ondas!';
    dim.target = 0.35;
    _frameDuel(logicWhileFrameZoom, weight: 0.55);
    world.add(GlowPulse(
      position: at,
      color: boss.codeShieldActive ? logicAmber : logicCyan,
      radius: 170,
      squash: 0.4,
      duration: 0.75,
      grow: 0.9,
    ));
  }

  void _whilePulse(Vector2 origin) {
    final first = boss.whileWavesFired == 1;
    cameraDirector.shake(
      amplitude: (first ? 6 : 3) * logicFeedbackScale,
      duration: first ? 0.3 : 0.16,
    );
    if (first) {
      cameraDirector.kickZoom(amount: 0.04, duration: 0.3);
      overlay.flash(logicCyan, alpha: 0.22, duration: 0.25);
      world.add(DebrisBurst(
        position: origin - Vector2(0, 4),
        groundY: floorTop,
        count: 7,
        direction: boss.attackDirection.toDouble(),
      ));
    }
    world
      ..add(ShockRing(
        position: Vector2(origin.x, floorTop),
        color: logicCyan,
        width: first ? 320 : 200,
        height: first ? 52 : 36,
      ))
      ..add(GlowPulse(
        position: Vector2(origin.x, floorTop - 8),
        color: logicCyanHot,
        radius: first ? 150 : 90,
        squash: 0.5,
        duration: 0.25,
      ));
    runes.energize(origin.x);
  }

  void _enrage(Vector2 core) {
    _card('O FLUXO ACELERA', 'a Sentinela entra em laço infinito',
        logicEnrageDuration);
    time.hitStop(0.1);
    overlay.flash(logicMagma, alpha: 0.4, duration: 0.5);
    cameraDirector
      ..shake(amplitude: 6 * logicFeedbackScale, duration: 0.7)
      ..kickZoom(amount: 0.06, duration: 0.5);
    world
      ..add(GlowPulse(position: core, color: logicMagma, radius: 260, duration: 0.8))
      ..add(ShockRing(
        position: Vector2(boss.position.x, floorTop),
        color: logicMagma,
        width: 520,
        height: 70,
        duration: 0.6,
      ))
      ..add(SparkBurst(
        position: core,
        color: logicMagma,
        hotColor: logicAmberHot,
        count: 26,
        speed: 480,
        spread: math.pi * 2,
        gravity: 300,
        life: 0.6,
      ));
  }

  // -------------------------------------------------------------------------
  // Dano no jogador, vitória e derrota
  // -------------------------------------------------------------------------

  void playerHurt() {
    final chest = player.position - Vector2(0, 48);
    world
      ..add(CombatFlash.hit(chest))
      ..add(SparkBurst(position: chest, color: logicDanger, count: 10, speed: 260));
    overlay.flash(logicDanger, alpha: 0.35, duration: 0.3);
    cameraDirector.shake(amplitude: 8 * logicFeedbackScale, duration: 0.3);
    time.hitStop(0.06);
    if (player.isDefeated) {
      _defeat();
    }
  }

  void _defeat() {
    if (_stage == DuelStage.defeated || _stage == DuelStage.victory) return;
    _stage = DuelStage.defeated;
    _stageClock = 0;
    _whileActive = false;
    boss.engaged = false;
    player.controlsLocked = true;
    _card('DERROTA', 'o laço continua... tente de novo', logicDefeatDuration + 1);
    overlay.flash(logicDanger, alpha: 0.6, duration: 0.6);
    dim.target = 1;
    time
      ..hitStop(0.15)
      ..slowMotion(1.0, 0.3);
    cameraDirector
      ..frame(focus: player.position - Vector2(0, 40), zoom: 1.3)
      ..shake(amplitude: 10 * logicFeedbackScale, duration: 0.6);
  }

  void _victory(Vector2 core) {
    if (_stage == DuelStage.victory) return;
    _stage = DuelStage.victory;
    _whileActive = false;
    player.controlsLocked = true;
    _card('FLUXO ENCERRADO', 'a Sentinela se desliga', 10);
    overlay.flash(logicCyanHot, alpha: 0.6, duration: 0.8);
    dim.target = 0.5;
    time
      ..hitStop(0.12)
      ..slowMotion(0.8, 0.4);
    cameraDirector
      ..frame(focus: _bossChest, zoom: logicCinematicZoom)
      ..shake(amplitude: 8 * logicFeedbackScale, duration: 0.8);
    world.add(GlowPulse(position: core, color: logicCyanHot, radius: 200, duration: 0.6));
  }

  void _deathCrack(Vector2 at) {
    cameraDirector.shake(amplitude: 4 * logicFeedbackScale, duration: 0.2);
    world
      ..add(GlowPulse(position: at, color: logicCyanHot, radius: 90, duration: 0.3))
      ..add(SparkBurst(
        position: at,
        color: logicCyan,
        hotColor: logicCyanHot,
        count: 12,
        speed: 300,
        spread: math.pi * 2,
        gravity: 500,
      ));
    _glyph(_deathWords[_random.nextInt(_deathWords.length)], at, logicCyanHot);
  }

  /// A Sentinela terminou de cair: segura a tomada antes de encerrar.
  void onBossDefeated() => _victoryHold = logicVictoryHold;

  void _deathFinal(Vector2 core) {
    overlay.flash(const Color(0xFFFFFFFF), alpha: 0.8, duration: 0.7);
    cameraDirector
      ..shake(amplitude: 12 * logicFeedbackScale, duration: 0.8)
      ..kickZoom(amount: 0.08, duration: 0.6);
    world
      ..add(GlowPulse(position: core, color: logicCyanHot, radius: 360, duration: 0.9))
      ..add(ShockRing(
        position: Vector2(boss.position.x, floorTop),
        color: logicCyanHot,
        width: 700,
        height: 90,
        duration: 0.7,
      ))
      ..add(DebrisBurst(
        position: Vector2(boss.position.x, floorTop - 40),
        groundY: floorTop,
        count: 18,
        speed: 420,
      ));
  }

  // -------------------------------------------------------------------------

  void _card(String title, String caption, double duration) {
    _cardRemaining = duration;
    overlay
      ..mode = CinematicTextMode.card
      ..title = title
      ..caption = caption;
  }

  void _glyph(String text, Vector2 at, Color color) {
    world.add(CodeGlyph(position: at, text: text, color: color));
  }

  @override
  void update(double dt) {
    super.update(dt);
    _stageClock += dt;
    if (_cardRemaining > 0) {
      _cardRemaining = math.max(0, _cardRemaining - dt);
    }
    if (_bannerRemaining > 0) {
      _bannerRemaining = math.max(0, _bannerRemaining - dt);
    }

    switch (_stage) {
      case DuelStage.intro:
        if (_stageClock >= logicIntroDuration) {
          _endIntro();
        }
      case DuelStage.defeated:
        if (!_defeatReported && _stageClock >= logicDefeatDuration) {
          _defeatReported = true;
          onDefeat?.call();
        }
      case DuelStage.victory:
        final hold = _victoryHold;
        if (hold != null) {
          _victoryHold = hold - dt;
          if (_victoryHold! <= 0) {
            _victoryHold = null;
            onVictory?.call();
          }
        }
      case DuelStage.playing:
        break;
    }

    final cinematic = _cardRemaining > 0;
    final banner = _whileActive && _bannerRemaining > 0;
    overlay.letterbox = cinematic || banner || _whileActive;
    if (!cinematic && !banner && overlay.title.isNotEmpty) {
      overlay
        ..title = ''
        ..caption = '';
    }
  }
}
