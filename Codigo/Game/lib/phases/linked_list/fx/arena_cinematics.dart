import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../../../shared/fx/camera_director.dart';
import '../../../shared/fx/cinematic/arena_dim.dart';
import '../../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../../shared/fx/cinematic/cinematic_time.dart';
import '../../../shared/time/game_time_waits.dart';
import '../boss/boss_combat.dart';

// --- Palette (lava + brass, the phase's colours) ------------------------------

const Color cinematicAccent = Color(0xFFFF7A2E);
const Color cinematicAccentHot = Color(0xFFFFD08A);
const Color cinematicCaption = Color(0xFFFFF2E0);
const Color cinematicDanger = Color(0xFFFF4A3D);

// --- Beats --------------------------------------------------------------------

/// Opening sequence: the camera opens already on the boss and slowly
/// pushes in under the "lista encadeada" banner, then cuts tighter for his
/// name card while he gloats. The player cannot move until it ends.
const double introHoldOnBoss = 2.0;
const double introBossCard = 2.4;
const double introOpeningZoom = 1.02;
const double introCameraZoom = 1.18;
const double introRevealZoom = 1.3;

/// Total length of the opening, for anything that waits on it.
const double introDuration = introHoldOnBoss + introBossCard;

const double phaseCardDuration = bossPhaseTransitionDuration;
const double phaseSlowMoDuration = 0.8;
const double phaseSlowMoScale = 0.3;

const double pushImpactHitStop = 0.09;
const double pushImpactShake = 9;
const double pushImpactShakeDuration = 0.45;
const double pushImpactZoomKick = 0.08;


const double bossHitStop = 0.035;
const double bossHitStopHeavy = 0.08;
const double bossHitZoomKick = 0.05;
const double bossHitPunch = 8;

/// RemoverNo: o tremor quando a corrente morde e quando o elo arrebenta
/// (escalados pela distância ao player — ver [ArenaCinematics.nearness]).
const double chainHookShake = 3;
const double chainHookHitStop = 0.03;
const double wagonBreakHitStop = 0.06;
const double wagonBreakShake = 7;
const double wagonSplashShake = 4;
const double emberImpactShake = 5;

// --- Câmera durante a luta (como a Árvore Binária) ----------------------------
//
// Nos ataques do boss a câmera **abre** para mostrar a ameaça junto do
// player, nunca se afasta dele: o player fica sempre a pelo menos
// [combatFramePlayerMargin] da largura da tela longe da borda. O foco só vai para o boss nos
// momentos sem jogo (abertura, troca de fase, derrota).

/// Folga em volta do que precisa caber no quadro do apito.
const double combatFrameMarginSide = 110;
const double combatFrameMarginTop = 40;
const double combatFrameMarginBottom = 60;

/// Distância mínima do player à borda horizontal da tela durante o apito,
/// em fração da largura visível: a câmera se inclina para a ameaça só até
/// aí — o player continua sendo o centro da cena.
const double combatFramePlayerMargin = 0.25;

/// Fração da altura coberta por cada barra do letterbox (a do overlay).
const double combatLetterboxFraction = 0.05;

/// Tremor dos impactos do boss: cheio até [shakeNearDistance] px do
/// player, caindo até [shakeFarFloor] a [shakeFarDistance] px — como a
/// erupção das raízes da Árvore (forte perto, fraco longe), mas contínuo.
const double shakeNearDistance = 260;
const double shakeFarDistance = 900;
const double shakeFarFloor = 0.3;

const double defeatSlowMoDuration = 1.4;
const double defeatSlowMoScale = 0.25;

const double playerHurtHitStop = 0.06;

/// Every cinematic beat of the Vagoneiro fight, in one place (Módulo 16).
///
/// The same toolkit binary_tree uses for its Golpe da Raiz — letterbox,
/// title card / banner, hit-stop, slow motion, screen flash, arena dim and
/// camera framing (`lib/shared/fx/cinematic/`) — driven by this fight's
/// moments: the intro, each phase change, the whistle and the shove of an
/// insertion, hits landing on either side, and the defeat.
///
/// Only presentation. It reads the fight through the calls the arena and
/// the attack director make; it never decides anything about the list.
class ArenaCinematics extends Component with GameTimeWaits {
  ArenaCinematics({
    required this.overlay,
    required this.dim,
    required this.time,
    required this.camera,
    this.playerPosition,
  });

  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final CameraDirector camera;

  /// Onde está o player (o pé), para o enquadramento do apito e para
  /// escalar os tremores pela distância. Nulo = trata tudo como perto.
  final Vector2 Function()? playerPosition;

  /// A ameaça que o quadro do apito precisa mostrar junto do player.
  Rect? _threat;

  /// 1 perto do player, caindo até [shakeFarFloor] longe dele.
  double nearness(Vector2 at) {
    final player = playerPosition?.call();
    if (player == null) return 1;
    final d = (at - player).length;
    final t = ((d - shakeNearDistance) / (shakeFarDistance - shakeNearDistance))
        .clamp(0.0, 1.0);
    return 1 - (1 - shakeFarFloor) * t;
  }

  /// Bumped by every beat that owns the letterbox, so an older beat's
  /// timed release cannot cut a newer one short.
  int _beat = 0;

  /// Whether a full-screen title card is up (the HUD hides under it).
  bool get showingCard =>
      overlay.isActive && overlay.mode == CinematicTextMode.card;

  bool _introPlaying = false;
  bool get introPlaying => _introPlaying;

  /// Fight opening.
  ///
  /// 1. Letterbox up and the camera **cut** straight onto the boss (no pan
  ///    from the player), banner "LISTA ENCADEADA" explaining the rule,
  ///    while the shot slowly pushes in on him.
  /// 2. [onBossReveal] (he gloats and whistles), flash, a tighter cut with
  ///    a downward kick, and the "O VAGONEIRO" card.
  ///
  /// The arena keeps the player still while [introPlaying]; only the
  /// interact action skips it ([skipIntro]).
  Future<void> intro({
    required Vector2 bossFocus,
    void Function()? onBossReveal,
  }) async {
    _introPlaying = true;
    final beat = ++_beat;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.banner
      ..title = 'LISTA ENCADEADA'
      ..caption = 'cada vagao e um no  -  o next liga ao proximo';
    camera.frame(focus: bossFocus, zoom: introOpeningZoom, snap: true);
    dim.target = 0.25;
    _pushFocus = bossFocus.clone();
    _pushElapsed = 0;

    await waitGameTime(introHoldOnBoss);
    _pushFocus = null;
    if (beat != _beat) return;

    onBossReveal?.call();
    _card('O VAGONEIRO', 'guardiao da lista encadeada');
    overlay.flash(cinematicAccent, alpha: 0.3, duration: 0.45);
    camera
      ..frame(focus: bossFocus, zoom: introRevealZoom)
      ..shake(amplitude: 4, duration: 0.4)
      ..punch(Vector2(0, 1), amount: 10, duration: 0.45);
    dim.target = 0.45;

    await waitGameTime(introBossCard);
    if (beat != _beat) return;
    _introPlaying = false;
    _clear();
  }

  /// Ends the opening at once (the player asked to skip).
  void skipIntro() {
    if (!_introPlaying) return;
    ++_beat;
    _pushFocus = null;
    _introPlaying = false;
    _clear();
  }

  /// The opening's slow push-in on the boss.
  Vector2? _pushFocus;
  double _pushElapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    final threat = _threat;
    if (threat != null) {
      _frameThreat(threat);
    }
    final focus = _pushFocus;
    if (focus == null) return;
    _pushElapsed += dt;
    final t = (_pushElapsed / introHoldOnBoss).clamp(0.0, 1.0);
    // Ease in-out, so the push starts and lands softly.
    final k = t * t * (3 - 2 * t);
    camera.frame(
      focus: focus,
      zoom: introOpeningZoom + (introCameraZoom - introOpeningZoom) * k,
    );
  }

  // --- RemoverNo ----------------------------------------------------------------

  /// The boss's chain bites into the wagon: a short freeze and a kick in
  /// the direction it was thrown.
  void chainHook({required Vector2 from, required Vector2 at}) {
    final near = nearness(at);
    if (near > 0.6) {
      time.hitStop(chainHookHitStop);
    }
    camera.shake(amplitude: chainHookShake * near, duration: 0.2);
  }

  /// Uma Brasa da Locomotiva explode no teto de um vagão.
  void emberImpact({required Vector2 at}) {
    camera.shake(amplitude: emberImpactShake * nearness(at), duration: 0.22);
  }

  /// A espada rebate o Ponteiro Solto: um quadro congelado e o tranco na
  /// direção em que ele volta.
  void pointerDeflect({required Vector2 direction}) {
    time.hitStop(0.05);
    camera.punch(direction, amount: 7, duration: 0.2);
    overlay.flash(const Color(0xFFBFE0FF), alpha: 0.1, duration: 0.12);
  }

  /// The link snaps and the wagon drops. Congela só se for perto do
  /// player — um vagão caindo do outro lado não para a luta dele.
  void wagonBreak({required Vector2 at}) {
    final near = nearness(at);
    if (near > 0.6) {
      time.hitStop(wagonBreakHitStop);
    }
    camera.shake(amplitude: wagonBreakShake * near, duration: 0.35);
  }

  /// The wagon hits the lava.
  void wagonSplash({required Vector2 at}) {
    camera.shake(amplitude: wagonSplashShake * nearness(at), duration: 0.3);
  }

  /// Boss crossed into a new phase.
  Future<void> phaseChange(BossPhase phase, {required Vector2 bossFocus}) async {
    final beat = ++_beat;
    final (title, caption) = switch (phase) {
      BossPhase.fase1 => ('FASE 1', 'um no por vez'),
      BossPhase.fase2 => ('FASE 2', 'cadencia acelerada'),
      BossPhase.fase3 => ('FASE 3', 'remove e insere em sequencia'),
    };
    _card(title, caption);
    time.slowMotion(phaseSlowMoDuration, phaseSlowMoScale);
    overlay.flash(cinematicAccent, alpha: 0.28, duration: 0.4);
    camera
      ..frame(focus: bossFocus, weight: 0.7, zoom: 1.12)
      ..shake(amplitude: 6, duration: 0.5);
    dim.target = 0.6;
    await waitGameTime(phaseCardDuration);
    if (beat == _beat) {
      _clear();
    }
  }

  /// The whistle before a head insertion: banner, dim and a **wide** shot.
  ///
  /// Como o `StrikeCameraFraming` da Árvore: a câmera abre (zoom <= 1) para
  /// mostrar [threat] — o boss e a cabeça da lista — junto do player, e
  /// recalcula a cada frame enquanto ele se mexe. Quando os dois não cabem
  /// juntos (player lá na cauda), ela mostra o quanto der da ameaça sem
  /// nunca empurrar o player para fora da tela.
  void pushTelegraph({required Rect threat}) {
    ++_beat;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.banner
      ..title = 'INSERIR NA CABECA'
      ..caption = 'insertAtHead(novoVagao)';
    dim.target = 0.5;
    _threat = threat;
    _frameThreat(threat);
    camera.shake(amplitude: 1.5, duration: 0.6);
  }

  /// O quadro amplo do apito: tudo de [threat] + o player, o mais aberto
  /// que a arena deixa, com o player sempre longe da borda.
  void _frameThreat(Rect threat) {
    final base = camera.baseVisibleWorldSize;
    final player = playerPosition?.call();
    if (base == null || player == null) {
      return;
    }
    final box = threat.expandToInclude(
      Rect.fromLTRB(player.x, player.y - 110, player.x, player.y),
    );
    final left = box.left - combatFrameMarginSide;
    final right = box.right + combatFrameMarginSide;
    final top = box.top - combatFrameMarginTop;
    final bottom = box.bottom + combatFrameMarginBottom;

    // Abrir além da altura da arena mostraria o vazio fora dela.
    final widest = math.min(1.0, base.y / camera.worldHeight);
    final usableHeight = base.y * (1 - 2 * combatLetterboxFraction);
    final zoom = math
        .min(usableHeight / (bottom - top), base.x / (right - left))
        .clamp(widest, 1.0);

    // Centro do quadro, puxado de volta até o player caber com folga.
    final halfW = base.x / zoom / 2;
    final reach = math.max(0.0, halfW * (1 - 2 * combatFramePlayerMargin));
    final cx = ((left + right) / 2).clamp(player.x - reach, player.x + reach);
    camera.frame(focus: Vector2(cx, (top + bottom) / 2), zoom: zoom);
  }

  /// The shove lands: freeze, hard shake, zoom punch, warm flash; the
  /// letterbox lets go once the player has been thrown.
  Future<void> pushImpact({required double flightTime}) async {
    final beat = _beat;
    time.hitStop(pushImpactHitStop);
    // Como o impacto do Golpe da Raiz: tremor e zoom, sem empurrar nem
    // girar o quadro.
    camera
      ..shake(amplitude: pushImpactShake, duration: pushImpactShakeDuration)
      ..kickZoom(amount: pushImpactZoomKick, duration: 0.35);
    overlay.flash(cinematicAccentHot, alpha: 0.32, duration: 0.3);
    await waitGameTime(flightTime + 0.35);
    if (beat == _beat) {
      _clear();
    }
  }

  /// The player's sword connected with the exposed boss; [direction] is
  /// the way the blow travelled.
  ///
  /// [heavy] is the combo finisher: a longer freeze and a bigger kick, so
  /// the light hit stays snappy and the second one lands with weight.
  void bossHit({Vector2? direction, bool heavy = false}) {
    time.hitStop(heavy ? bossHitStopHeavy : bossHitStop);
    camera.kickZoom(
      amount: heavy ? bossHitZoomKick * 1.6 : bossHitZoomKick,
      duration: 0.22,
    );
    if (direction != null) {
      camera.punch(
        direction,
        amount: heavy ? bossHitPunch * 1.5 : bossHitPunch,
        duration: 0.25,
      );
    }
    overlay.flash(
      cinematicAccentHot,
      alpha: heavy ? 0.22 : 0.12,
      duration: 0.18,
    );
  }

  /// The last hit.
  void bossDefeated({required Vector2 bossFocus}) {
    ++_beat;
    _card('VAGONEIRO DERROTADO', 'lista estabilizada');
    time.slowMotion(defeatSlowMoDuration, defeatSlowMoScale);
    overlay.flash(const Color(0xFFFFFFFF), alpha: 0.4, duration: 0.5);
    dim.target = 0.5;
    camera.frame(focus: bossFocus, zoom: 1.25);
  }

  /// A hit landed on the player.
  void playerHurt() {
    // O tremor fica com a arena (`onDamaged`); aqui só o congelamento e
    // o flash, como o `playerHit` da Árvore.
    time.hitStop(playerHurtHitStop);
    overlay.flash(cinematicDanger, alpha: 0.22, duration: 0.25);
  }

  /// The player ran out of HP; the fight restarts underneath the card.
  Future<void> playerDefeated() async {
    final beat = ++_beat;
    _card('MAQUINISTA CAIU', 'a lista recomeca');
    overlay.flash(cinematicDanger, alpha: 0.35, duration: 0.6);
    time.slowMotion(0.6, 0.3);
    await waitGameTime(2.2);
    if (beat == _beat) {
      _clear();
    }
  }

  void _card(String title, String caption) {
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.card
      ..title = title
      ..caption = caption;
  }

  void _clear() {
    _threat = null;
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    camera.releaseFrame();
  }
}
