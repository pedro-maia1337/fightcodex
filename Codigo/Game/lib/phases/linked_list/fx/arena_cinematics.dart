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

/// Opening sequence (Módulo 16): hold on the player at the tail, pan along
/// the list to the boss under the "lista encadeada" banner, then the boss's
/// name card while he gloats.
const double introHoldOnTail = 0.7;
const double introPanDuration = 2.4;
const double introBossCard = 2.4;
const double introCameraZoom = 1.18;

/// Total length of the opening, for anything that waits on it.
const double introDuration = introHoldOnTail + introPanDuration + introBossCard;

const double phaseCardDuration = 2.0;
const double phaseSlowMoDuration = 0.8;
const double phaseSlowMoScale = 0.3;

const double pushImpactHitStop = 0.09;
const double pushImpactShake = 11;
const double pushImpactShakeDuration = 0.45;
const double pushImpactZoomKick = 0.08;

const double bossHitStop = 0.05;
const double bossHitZoomKick = 0.05;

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
  });

  final CinematicOverlay overlay;
  final ArenaDim dim;
  final CinematicTime time;
  final CameraDirector camera;

  /// Bumped by every beat that owns the letterbox, so an older beat's
  /// timed release cannot cut a newer one short.
  int _beat = 0;

  /// Whether a full-screen title card is up (the HUD hides under it).
  bool get showingCard =>
      overlay.isActive && overlay.mode == CinematicTextMode.card;

  bool _introPlaying = false;
  bool get introPlaying => _introPlaying;

  /// Fight opening (Módulo 16).
  ///
  /// 1. Letterbox up, camera on the player at the **tail** of the list,
  ///    banner "LISTA ENCADEADA" explaining the rule.
  /// 2. The camera travels the list towards the head — the direction the
  ///    `next` pointers run backwards, the way the player will have to go.
  /// 3. On the boss: [onBossReveal] (he gloats and whistles), flash, the
  ///    "O VAGONEIRO" card naming him the guardian of the structure.
  ///
  /// Any gameplay key skips it ([skipIntro]).
  Future<void> intro({
    required Vector2 tailFocus,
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
    camera.frame(focus: tailFocus, zoom: introCameraZoom);

    await waitGameTime(introHoldOnTail);
    if (beat != _beat) return;

    _panFrom = tailFocus.clone();
    _panTo = bossFocus.clone();
    _panElapsed = 0;
    await waitGameTime(introPanDuration);
    _panFrom = null;
    if (beat != _beat) return;

    onBossReveal?.call();
    _card('O VAGONEIRO', 'guardiao da lista encadeada');
    overlay.flash(cinematicAccent, alpha: 0.3, duration: 0.45);
    camera
      ..frame(focus: bossFocus, zoom: introCameraZoom + 0.1)
      ..shake(amplitude: 4, duration: 0.4);
    dim.target = 0.45;

    await waitGameTime(introBossCard);
    if (beat != _beat) return;
    _introPlaying = false;
    _clear();
  }

  /// Ends the opening at once (the player pressed a key).
  void skipIntro() {
    if (!_introPlaying) return;
    ++_beat;
    _panFrom = null;
    _introPlaying = false;
    _clear();
  }

  Vector2? _panFrom;
  Vector2 _panTo = Vector2.zero();
  double _panElapsed = 0;

  @override
  void update(double dt) {
    super.update(dt);
    final from = _panFrom;
    if (from == null) return;
    _panElapsed += dt;
    final t = (_panElapsed / introPanDuration).clamp(0.0, 1.0);
    // Ease in-out, so the travel starts and lands softly.
    final k = t * t * (3 - 2 * t);
    camera.frame(
      focus: from + (_panTo - from) * k,
      zoom: introCameraZoom,
    );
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

  /// The whistle before a head insertion: banner, dim, camera leans in on
  /// the head of the list.
  void pushTelegraph({required Vector2 headFocus}) {
    ++_beat;
    overlay
      ..letterbox = true
      ..mode = CinematicTextMode.banner
      ..title = 'INSERIR NA CABECA'
      ..caption = 'insertAtHead(novoVagao)';
    dim.target = 0.5;
    camera
      ..frame(focus: headFocus, weight: 0.45, zoom: 1.08)
      ..shake(amplitude: 1.5, duration: 0.6);
  }

  /// The shove lands: freeze, hard shake, zoom punch, warm flash; the
  /// letterbox lets go once the player has been thrown.
  Future<void> pushImpact({required double flightTime}) async {
    final beat = _beat;
    time.hitStop(pushImpactHitStop);
    camera
      ..shake(amplitude: pushImpactShake, duration: pushImpactShakeDuration)
      ..kickZoom(amount: pushImpactZoomKick, duration: 0.35);
    overlay.flash(cinematicAccentHot, alpha: 0.32, duration: 0.3);
    await waitGameTime(flightTime + 0.35);
    if (beat == _beat) {
      _clear();
    }
  }

  /// The player's sword connected with the exposed boss.
  void bossHit() {
    time.hitStop(bossHitStop);
    camera.kickZoom(amount: bossHitZoomKick, duration: 0.22);
    overlay.flash(cinematicAccentHot, alpha: 0.16, duration: 0.18);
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
    overlay
      ..letterbox = false
      ..title = ''
      ..caption = '';
    dim.target = 0;
    camera.releaseFrame();
  }
}
