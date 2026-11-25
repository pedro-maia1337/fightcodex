import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/input.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, Rect;

import '../../shared/debug/debug_marker.dart';
import '../../shared/debug/height_ruler.dart';
import '../../shared/fx/camera_director.dart';
import '../../shared/fx/cinematic/arena_dim.dart';
import '../../shared/fx/cinematic/cinematic_overlay.dart';
import '../../shared/fx/cinematic/cinematic_time.dart';
import '../../shared/hud/boss_hud.dart';
import '../../shared/fx/contact_shadow.dart';
import '../../shared/fx/fx_config.dart';
import '../../shared/fx/glow_light.dart';
import '../../shared/fx/parallax_backdrop.dart';
import '../../shared/fx/sprite_burst.dart';
import '../../shared/hud/code_panels.dart';
import '../../shared/hud/combat_hud.dart';
import '../../shared/phases/phase_definition.dart';
import '../../shared/phases/phase_game.dart';
import '../../shared/physics/arena_wall.dart';
import '../../shared/player/player.dart';
import '../../shared/input/touch_input.dart';
import '../../shared/settings/game_settings.dart';
import '../../shared/settings/held_keys.dart';
import 'audio/linked_list_audio.dart';
import 'boss/attack_director.dart';
import 'fx/texture_smoothing.dart';
import 'boss/boss_combat.dart';
import 'boss/vagoneiro_boss.dart';
import 'config/arena_config.dart';
import 'fx/ambient_light.dart';
import 'fx/arena_cinematics.dart';
import 'fx/boss_dock.dart';
import 'fx/dock_barrier.dart';
import 'fx/lava_floor.dart';
import 'fx/overhead_rail.dart';
import 'fx/boss_overheat_fx.dart';
import 'fx/attack_fx.dart';
import 'fx/boss_rim_light.dart';
import 'fx/cave_atmosphere.dart';
import 'fx/linked_list_effects.dart';
import 'fx/linked_list_fx_config.dart';
import 'fx/list_plaques.dart';
import 'fx/linked_list_particles.dart';
import 'fx/wagon_fx_observer.dart';
import 'linked_list_phase.dart';
import 'linked_list_preload.dart';
import 'player_tuning.dart';
import 'track/linear_track.dart';
import 'track/slot.dart';
import 'wagon/chain_anchor.dart';
import 'wagon/chain_segment.dart';
import 'wagon/vagao.dart';

/// Maps digit keys 0-7 to their slot index, for the debug occupy/clear
/// controls requested for this etapa (0-7 = occupySlot, Shift+0-7 =
/// clearSlot).
final Map<LogicalKeyboardKey, int> _debugSlotKeys = {
  LogicalKeyboardKey.digit0: 0,
  LogicalKeyboardKey.digit1: 1,
  LogicalKeyboardKey.digit2: 2,
  LogicalKeyboardKey.digit3: 3,
  LogicalKeyboardKey.digit4: 4,
  LogicalKeyboardKey.digit5: 5,
  LogicalKeyboardKey.digit6: 6,
  LogicalKeyboardKey.digit7: 7,
};

/// Width of the reference screen the camera frames (Módulo 16): the
/// original single-screen canvas width. Height is the canvas height, which
/// did not change.
const double arenaViewWidth = 1672;

/// How much the camera magnifies that reference screen. Was the shared
/// `cameraZoomFactor` (1.3, a 1286x724 view); the backdrop redo pulls it
/// back to 1.1 (1520x855): the player, the wagons and the boss take a
/// smaller share of the screen and the layered cave around them gets room
/// to read as depth instead of as a wall right behind the track.
const double arenaCameraZoom = 1.1;

/// Módulo 16: how close to the top of the view the player may get before
/// the (otherwise bottom-pinned) camera rises to keep him in frame.
const double cameraKeepPlayerBelowTop = 190;

/// Render order of the Módulo 16 layers.
/// The dim sits above the wagons (1) and the foreground (2), so it darkens
/// the whole scene, and below the phase effects (4), which stay bright.
const int linkedListPriorityDim = 3;
const int linkedListPriorityHud = 6;
const int linkedListPriorityCinematic = 12;

/// The fight HUD in the phase's lava/brass palette.
const BossHudPalette linkedListHudPalette = BossHudPalette(
  text: Color(0xFFFFF0DC),
  life: Color(0xFFFFB347),
  dim: Color(0xFF3A2A30),
  bossFill: Color(0xFFFF6A28),
  danger: Color(0xFFFF4A3D),
);

/// Os painéis Terminal e Memória nas cores da caldeira.
const CodePanelStyle linkedListCodeStyle = CodePanelStyle(
  accent: Color(0xFFFFC56B),
  danger: Color(0xFFFF4A3D),
  flash: Color(0xFFFF6A28),
  flashHot: Color(0xFFFFE0A8),
  keyword: Color(0xFFFF8A3D),
  number: Color(0xFF8CF5FF),
  text: Color(0xFFFFF0DC),
  dim: Color(0xFFA08A7C),
  keywords: {'new', 'if', 'else', 'while', 'for'},
  literals: {'null'},
);

/// How far above the chosen wagon a respawned player appears; gravity
/// drops them onto it, the same way the very first spawn works.
const double respawnDropHeight = 150;

/// Pausa entre cair na lava e reaparecer no fim da lista: dá tempo de ver
/// o splash e entender o que aconteceu, em vez de um corte seco.
const double playerRespawnDelay = 0.9;

/// Initial arena for the boss "O Vagoneiro".
///
/// Scope for this step (see docs/boss-vagoneiro-design.md, sections 3, 4.3,
/// 8.1 and 9): the parallax backdrop (Módulo 12, replacing the single
/// canvas-sized background sprite of Módulos 0-11), the [LinearTrack]
/// linked list of [Slot]s built from slots_config.json, [VagoneiroBoss]
/// standing at its fixed position playing `idle`, its real
/// `occupySlot`/`clearSlot` wired to spawn/remove [Vagao]s, and [Player]
/// with gravity/jump landing on wagons via Flame's own collision engine
/// ([HasCollisionDetection] — no hand-rolled overlap detection).
class VagoneiroArenaGame extends PhaseGame
    with KeyboardEvents, HasCollisionDetection
    implements HeldKeysOwner, TouchActionTarget {
  VagoneiroArenaGame({super.onExit});

  @override
  PhaseDefinition get definition => linkedListPhase;

  /// Above slot 0, so gravity drops the player straight onto its wagon.
  @override
  Vector2 get spawnPoint => _spawnPoint.clone();
  late final Vector2 _spawnPoint;

  /// Victory condition: the Vagoneiro is defeated.
  @override
  bool get isCompleted => boss.isDefeated;

  late final ArenaConfig arenaConfig;
  late final LinearTrack track;
  late final VagoneiroBoss boss;
  late final Player player;

  /// Módulo 12: eased horizontal follow + screen shake. Also the single
  /// thing driving the parallax layers, which read the camera's position
  /// (not the player's) every frame.
  late final CameraDirector cameraDirector;

  /// Módulo 14 — the fight. [combatHud] is the read-out, [attackDirector]
  /// the scheduler; both are added in [onLoad] after the boss and the
  /// player exist, since they read (and only read) both.
  late final CombatHud combatHud;
  late final AttackDirector attackDirector;

  /// Módulo 16 — the cinematic toolkit shared with binary_tree: the game
  /// clock (hit-stop / slow motion), the screen overlay (letterbox, cards,
  /// banners, flash), the arena dim, and the director that plays them.
  final CinematicTime cinematicTime = CinematicTime();
  late final CinematicOverlay cinematicOverlay;
  late final ArenaDim arenaDim;
  late final ArenaCinematics cinematics;

  /// Módulo 16: the dock, kept so the exposed window can heat it up.
  late final BossDock bossDock;

  /// Trilha, ambiente e efeitos sonoros da fase.
  final LinkedListAudio audio = LinkedListAudio();

  /// Every decorative chain segment in the arena, kept so phase 2 can turn
  /// them all gold in one call (Módulo 14, section 4.2 ④). The list is
  /// write-once at load and read-only afterwards.
  final List<ChainSegment> _chainSegments = [];

  /// Off by default: the markers are a calibration aid, not part of the
  /// scene. `M` toggles them.
  bool _debugMarkersVisible = false;
  final List<DebugMarker> _debugMarkers = [];

  bool _heightRulersVisible = false;
  final List<HeightRuler> _heightRulers = [];

  Set<LogicalKeyboardKey> _pressedKeys = {};

  /// Test/debug hook: holds or releases the jump key without a real key
  /// event.
  ///
  /// Mudança 3's double jump is defined on the *edge* of the key (press,
  /// release, press), so verifying it needs control of the held state
  /// across frames — which `onKeyEvent` cannot give a headless test.
  /// Deliberately writes the same [_pressedKeys] set the real handler
  /// writes, so the test drives production input rather than a parallel
  /// path.
  void debugHoldJumpForTest(bool held) {
    _pressedKeys = held ? {LogicalKeyboardKey.space} : <LogicalKeyboardKey>{};
  }

  /// Test/debug hook: replaces the whole held-key set, for inputs other
  /// than the jump (dash `C`, attack `J`, directions). Same set the real
  /// key handler writes.
  @override
  void releaseHeldKeys() => _pressedKeys = {};

  bool _interact() {
    if (!handleInteract()) return false;
    _pressedKeys = {};
    return true;
  }

  @override
  void onTouchAction(GameAction action) {
    if (action != GameAction.interact) return;
    // Only the interact button skips the opening; movement stays locked.
    if (cinematics.introPlaying) {
      cinematics.skipIntro();
      return;
    }
    _interact();
  }

  void debugSetPressedKeysForTest(Set<LogicalKeyboardKey> keys) {
    _pressedKeys = Set.of(keys);
  }

  @override
  Future<void> onLoad() async {
    images.prefix = 'assets/';
    arenaConfig = await ArenaConfig.load();
    // Decodifica já as imagens que a luta só usaria depois de começar
    // (tremor/queda dos vagões, brasas, elo solto, partículas), em paralelo
    // com o áudio, para o primeiro ataque de cada tipo não travar o frame.
    await Future.wait([audio.load(), preloadLinkedListImages()]);

    // Módulo 12, item 5 ("leve zoom"): frame `view / arenaCameraZoom`.
    // Kept as `visibleGameSize` rather than a raw `zoom` value so Flame
    // keeps recomputing the right zoom on every window resize.
    //
    // Módulo 16: the view is a fixed reference screen, no longer the
    // canvas — with the arena 2960px wide, `canvas / zoom` would have
    // framed 2277px at once and shrunk everything back down. The camera
    // now pans across the arena instead.
    camera.viewfinder.visibleGameSize = Vector2(
      arenaViewWidth / arenaCameraZoom,
      arenaConfig.canvas.height / arenaCameraZoom,
    );
    camera.viewfinder.position =
        Vector2(arenaConfig.canvas.width / 2, arenaConfig.canvas.height / 2);
    camera.viewfinder.anchor = Anchor.center;

    await _addParallaxBackdrop();

    // Created before the boss, because the boss's `onOperation` callback
    // starts firing as soon as `debugSpawnTestTrack()` populates the track.
    // Viewport-space, like the debug legend and the vignette.
    combatHud = CombatHud(
      bossHp: () => boss.hp,
      bossExposedFraction: () => boss.exposedFraction,
      playerHp: () => player.hp,
      bossName: 'O VAGONEIRO',
      bossMaxHp: bossMaxHp,
      phaseThresholds: const [bossPhase1LowerBound, bossPhase2LowerBound],
      phaseLabel: () => boss.phase.label,
      palette: linkedListHudPalette,
      exposedLabel: 'CALDEIRA EXPOSTA',
      // Out of the way whenever the letterbox is up (cards and banners),
      // exactly like binary_tree's HUD.
      hidden: () => cinematicOverlay.isActive,
      priority: linkedListPriorityHud,
    );
    await camera.viewport.add(combatHud);

    track = LinearTrack.fromConfig(arenaConfig.slots);
    track.debugLogTraversal();

    boss = VagoneiroBoss(
      position: _bossPosition(),
      facing: arenaConfig.boss.facing,
      track: track,
      container: world,
      // Módulo 14: every list operation the fight performs is echoed to
      // the HUD, so `occupySlot(3)` / `slot[7].next = null` are things the
      // player reads while they happen.
      onOperation: (operation) => combatHud.showOperation(operation),
      onPhaseChanged: (phase) {
        audio.phase(phase);
        attackDirector.onPhaseChanged(phase);
        cinematics.phaseChange(phase, bossFocus: _bossFocus());
      },
      onDefeated: _onBossDefeated,
    );
    world.add(boss);

    // Módulo 14, Frente 1: the dock and the contact shadow that put the
    // boss *in* the scene instead of on top of it. Both are registered
    // against `boss.visibleFootY`, and neither writes anything on the boss.
    await _addBossDock();

    await _addBossHighlightFx();
    await _addLanternGlows();

    await _addChainSegments();
    await _addRailAndLava();

    // DEBUG-ONLY: occupies every slot at once so multi-slot jump sequences
    // can be tested before Módulo 5 implements real progressive spawn/fall
    // gameplay. Remove/replace this call once that module exists — see
    // debugSpawnTestTrack() below.
    debugSpawnTestTrack();

    await _addDebugMarkers();

    // Módulo 16: the player starts at the **tail** of the list (the last
    // wagon) and has to travel the `next`s up to the head, where the boss
    // is — the fight opens with the structure's own rule. Dropped from
    // above so gravity lands him on the wagon.
    final tail = arenaConfig.slots.last;
    final respawnPosition = Vector2(tail.x, tail.y - respawnDropHeight);
    _spawnPoint = respawnPosition.clone();
    player = Player(
      position: respawnPosition.clone(),
      getPressedKeys: () => _pressedKeys,
      deathZoneY: arenaConfig.deathZone.y,
      respawnPosition: respawnPosition,
      respawnPointProvider: _safeRespawnPoint,
      respawnDelay: playerRespawnDelay,
      platformIndexOf: _slotIndexOf,
      // Módulo 12, item 4: dust on landing, at the foot contact point the
      // player itself reports (the anchor recalculated in Módulo 11) —
      // this game class never re-derives that point.
      onLanded: (footPosition, impactSpeed) {
        _spawnLandingDust(footPosition);
        audio.land(impactSpeed);
        _rockLandedWagon(footPosition, impactSpeed);
      },
      onJumped: (air) => audio.jump(air: air),
      onDashStarted: audio.dash,
      onSwing: audio.swing,
      // Módulo 14/15, RemoverNo — the removal is not cosmetic. Two
      // separate moments, both charged as combat damage and both protected
      // from double-charging by the player's own invulnerability window:
      // losing the floor, and (only if the fall is not recovered) crossing
      // the death line through the pre-existing `onDeath` extension point.
      // Mudança 1 (a) is explicit that this is the hook to reuse, and no
      // new hitbox exists anywhere for it.
      onSupportLost: (_) {
        // Depois da vitória a luta acabou: nada mais custa HP.
        if (boss.isDefeated) return;
        combatHud.showCaption('Nó removido: suporte perdido.');
        player.takeCombatDamage(removerNoDamage, reason: 'RemoverNo');
      },
      onDeath: () {
        _spawnLavaSplash(player.position.x);
        if (boss.isDefeated) return;
        player.takeCombatDamage(quedaDamage, reason: 'queda');
      },
      // Deliberately the ticker and not the caption: the caption is where
      // the *lesson* goes ("Nó removido.", "Fim da linha."), and a generic
      // damage notice firing a frame later would overwrite it every time.
      // The HP pips already show the loss.
      //
      // This is also the single place the defeat check hangs off, rather
      // than each damage site calling it: `onDamaged` fires for every
      // source that actually lands (chain, phantom wagon, head-push,
      // fall), so no source can reach 0 HP without the fight noticing.
      onDamaged: (reason, hp) {
        audio.playerHurt();
        boss.taunt();
        cinematics.playerHurt();
        cameraDirector.shake(amplitude: 6, duration: 0.25);
        combatHud
            .showOperation('-1 HP ($reason) — maquinista $hp/$playerMaxHp');
        _checkPlayerDefeat();
      },
      // Módulo 15, Frente 4: the sword's live hitbox touched something.
      // Only the boss is a valid target, and the hit is resolved by the
      // same `resolvePlayerAttack` -> `boss.takeDamage()` path as before —
      // no second damage route exists.
      // Módulo 16: same body-relative speed, jump and sword feel as
      // binary_tree (see player_tuning.dart for the why and the numbers).
      movement: linkedListMovement,
      sword: linkedListSword,
      onSwordContact: (target) {
        if (target is VagoneiroBoss) {
          attackDirector.resolvePlayerAttack();
        }
      },
    );
    world.add(player);

    // Módulo 15, Frente 2: solid walls just outside both horizontal edges
    // of the arena, so a dash has something to be cancelled by.
    await _addArenaWalls();

    // Módulo 12, item 5: eased horizontal follow, clamped to the arena, and
    // the owner of the screen shake. Added to the game (not the world) so
    // it updates once per frame without participating in world rendering.
    cameraDirector = CameraDirector(
      camera: camera,
      target: player,
      worldWidth: arenaConfig.canvas.width,
      worldHeight: arenaConfig.canvas.height,
      // Módulo 16: the camera stays pinned low (track + lava in frame) but
      // rises when a bigger jump would take the player off the top.
      keepTargetBelowTop: cameraKeepPlayerBelowTop,
    );
    await add(cameraDirector);

    await _addCinematics();

    // Suavização das texturas de tudo no mundo, menos o personagem.
    await add(TextureSmoothing(root: world));

    // Módulo 12, item 4: watches wagon states from the outside and plays
    // the tremor/falling juice. Adds nothing to, and reads nothing private
    // from, the wagon state machine.
    await add(
      WagonFxObserver(
        track: track,
        effectsParent: world,
        onWagonEnteredFalling: _onWagonFalling,
        onWagonEnteredTremor: (_) => audio.wagonTremor(),
        onWagonSpawned: (_) => audio.wagonSpawn(),
      ),
    );

    // Módulo 13, item 2: the warm half of the ambient-light integration —
    // wagons standing near a lantern anchor get a low, flickering pool of
    // that lantern's light on their roof, wagons in the dark stretches get
    // nothing. The cool half (the shared palette wash) is applied by the
    // wagons and the boss themselves in their own `onLoad`.
    await add(
      WagonLanternLightObserver(
        track: track,
        lanternAnchors: [
          for (final group in arenaConfig.decorativeAnchors.values) ...group,
        ],
      ),
    );

    _buildHeightRulers();

    // Módulo 14 — the fight's scheduler. Added to the game (not the world)
    // for the same reason `CameraDirector` is: it ticks once per frame and
    // renders nothing.
    attackDirector = AttackDirector(
      boss: boss,
      track: track,
      player: player,
      overlayParent: world,
      hud: combatHud,
      shakeCamera: () => cameraDirector.shake(),
      // Mudança 2: the same landing-dust spawner the player's own touchdown
      // uses, so the push's dust and a jump's dust are one effect with one
      // owner rather than two that drift apart.
      spawnDust: _spawnLandingDust,
      audio: audio,
      cinematics: cinematics,
      chimneyTop: () => bossDock.chimneyTop,
      railBottomY: arenaConfig.overheadRail?.bottomY,
    );
    await add(attackDirector);
    // O código que o Vagoneiro roda a cada RemoverNo/InserirNo.
    await camera.viewport.add(
      CodePanels(
        board: attackDirector.board,
        hidden: () => cinematicOverlay.isActive || cinematics.introPlaying,
        style: linkedListCodeStyle,
        priority: linkedListPriorityHud + 1,
      ),
    );

    // HEAD/NULL acompanhando a lista e o vapor da caldeira na janela
    // `exposed` — os dois só leem o estado da luta.
    await world.add(ListPlaques(track: track));
    await add(
      BossOverheatFx(
        boss: boss,
        effectsParent: world,
        onOverheat: audio.bossExposed,
        dock: bossDock,
      ),
    );

    // Módulo 12, item 1: subtle edge darkening, pinned to the screen
    // (viewport, not world).
    camera.viewport.add(Vignette(camera: camera));

    _logLoadedArenaConfig();

    audio.start();
    cinematics.intro(
      bossFocus: _bossFocus(),
      onBossReveal: () {
        boss.taunt();
        audio.whistle();
      },
    );
  }

  /// Módulo 16: hit-stop and slow motion scale the whole game clock, the
  /// same way binary_tree does it.
  @override
  void update(double dt) {
    // The opening is the boss's moment: the player stands still under it.
    // After the victory the fight is over: the player stays put until they
    // confirm the "fase concluída" screen and go back to the hub.
    player.controlsLocked = cinematics.introPlaying || boss.isDefeated || _defeatPending;
    super.update(cinematicTime.scale(math.min(dt, 1 / 30)));
  }

  Future<void> _addCinematics() async {
    arenaDim = ArenaDim(
      bounds: Rect.fromLTWH(
        -arenaConfig.canvas.width,
        -arenaConfig.canvas.height,
        arenaConfig.canvas.width * 3,
        arenaConfig.canvas.height * 3,
      ),
      // Over the scenery and the wagons, under the player, boss and fx:
      // the arena darkens around the two of them.
      priority: linkedListPriorityDim,
    );
    await world.add(arenaDim);

    cinematicOverlay = CinematicOverlay(
      camera: camera,
      priority: linkedListPriorityCinematic,
      accent: cinematicAccent,
      accentHot: cinematicAccentHot,
      captionColor: cinematicCaption,
    );
    await camera.viewport.add(cinematicOverlay);

    cinematics = ArenaCinematics(
      overlay: cinematicOverlay,
      dim: arenaDim,
      time: cinematicTime,
      camera: cameraDirector,
      playerPosition: () => player.position,
    );
    await add(cinematics);
  }

  /// A point framing the boss on his deck, a little towards the track.
  Vector2 _bossFocus() =>
      Vector2(boss.position.x - 160, boss.visibleFootY - 150);

  @override
  void pauseEngine() {
    super.pauseEngine();
    audio.pause();
  }

  @override
  void resumeEngine() {
    super.resumeEngine();
    audio.resume();
  }

  @override
  void onRemove() {
    audio.dispose();
    super.onRemove();
  }

  /// The boss's world position. Módulo 16 configs give the boss's
  /// **visible foot** (the dock's deck line); the component itself is
  /// anchored at its frame's bottom edge, which sits
  /// [bossFrameBottomPadNative] native px lower.
  Vector2 _bossPosition() {
    final config = arenaConfig.boss;
    final footToFrameBottom = config.anchor == 'visible_foot'
        ? bossFrameBottomPadNative * bossDisplayScale
        : 0.0;
    return Vector2(config.x, config.y + footToFrameBottom);
  }

  /// Módulo 16: the beam the wagons hang from, and the lava under the
  /// arena. Both optional in the config.
  Future<void> _addRailAndLava() async {
    final rail = arenaConfig.overheadRail;
    if (rail != null) {
      await world.add(
        OverheadRail(
          track: track,
          fromX: rail.fromX,
          toX: rail.toX,
          bottomY: rail.bottomY,
        ),
      );
    }
    final lavaBottom = arenaConfig.lavaBottomY;
    if (lavaBottom != null) {
      await world.add(WagonLavaLightObserver(track: track));
      await world.add(
        LavaFloor(
          fromX: -200,
          toX: arenaConfig.canvas.width + 200,
          bottomY: lavaBottom,
        ),
      );
    }
  }

  /// Respawn no **fim da lista**: o último vagão sólido (o tail, onde a
  /// luta começa). Cair custa o caminho de volta pelos `next` até o boss,
  /// em vez de devolver o player ao vagão de onde caiu. Se o tail for um
  /// buraco, vale o vagão sólido mais próximo do fim.
  Vector2? _safeRespawnPoint() {
    for (final slot in track.slots.reversed) {
      final vagao = slot.vagao;
      if (vagao == null || !vagao.isSolid || vagao.state == VagaoState.tremor) {
        continue;
      }
      return Vector2(slot.x, slot.y - respawnDropHeight);
    }
    return null;
  }

  /// Vagão entrou em `falling`: tremor de tela (Módulo 12), o elo que
  /// prende o vagão estilhaçando e o estalo + queda no áudio.
  void _onWagonFalling(Vagao vagao) {
    audio.wagonFalls();
    final link = Vector2(
      vagao.position.x,
      vagao.position.y - arenaConfig.chainConnections.attachHeightAboveGround,
    );
    _addEffect(chainShatterBurst(link));
    // Sparks off the snapped link, thrown up and out from the cart.
    for (final side in const [-1.0, 1.0]) {
      world.add(
        SparkSpray(
          origin: link + Vector2(side * 30, 0),
          angle: -math.pi / 2 + side * 0.7,
          count: 10,
        ),
      );
    }
    cinematics.wagonBreak(at: link);

    // The cart drops into the lava instead of vanishing in place.
    final surface = _lavaSurfaceY;
    if (surface != null) {
      world.add(
        WagonPlunge(
          vagao: vagao,
          surfaceY: surface,
          // After the "link letting go" frames.
          delay: vagaoFallingFrameDuration * 4,
          onSplash: (at) {
            _addEffect(lavaSplashBurst(at));
            world.add(
              SparkSpray(
                origin: at,
                angle: -math.pi / 2,
                spread: math.pi * 0.8,
                count: 16,
                color: const Color(0xFFFF6A28),
                gravity: 1300,
              ),
            );
            audio.lavaSplash();
            cinematics.wagonSplash(at: at);
          },
        ),
      );
    }
  }

  /// O player caiu na lava: respingo na borda de baixo da tela (a linha de
  /// morte fica abaixo do que a câmera mostra), som e um tremor curto.
  void _spawnLavaSplash(double x) {
    final visibleBottom = camera.visibleWorldRect.bottom;
    final surfaceY = math.min(arenaConfig.deathZone.y, visibleBottom - 2);
    _addEffect(lavaSplashBurst(Vector2(x, surfaceY)));
    audio.lavaSplash();
    cameraDirector.shake(amplitude: 5, duration: 0.3);
  }

  Future<void> _addEffect(Future<Component> effect) async {
    final component = await effect;
    await world.add(component);
  }

  Future<void> _addArenaWalls() async {
    const thickness = 80.0;
    final height = arenaConfig.canvas.height;
    await world.add(
      ArenaWall(left: -thickness, top: 0, height: height, thickness: thickness),
    );
    await world.add(
      ArenaWall(
        left: arenaConfig.canvas.width,
        top: 0,
        height: height,
        thickness: thickness,
      ),
    );
    // O vagão da cabeça encosta no tampo da doca; a barreira impede o
    // player de seguir para cima dele (o tampo não é plataforma).
    await world.add(
      DockBarrier(
        left: bossDock.position.x +
            bossDockDeckFrontNativeX * bossDockRenderScale,
        height: height,
        onBump: _onDockBarrierBump,
      ),
    );
  }

  /// O player encostou na barreira da doca: faíscas no ponto de contato,
  /// voltando para a trilha, e o mesmo "tinido" do elo rebatido.
  void _onDockBarrierBump(Vector2 contact) {
    world.add(
      SparkSpray(
        origin: contact,
        angle: math.pi,
        spread: math.pi / 2,
        count: 10,
        maxSpeed: 360,
        lifetime: 0.35,
      ),
    );
    audio.deflect();
  }

  /// The player's logical position in the list: the index of the slot
  /// holding [platform], for linked wagons only (a wagon outside the list
  /// has no index). Handed to the shared [Player] as `platformIndexOf`.
  int? _slotIndexOf(PlayerPlatform platform) {
    if (platform is! Vagao || !platform.linked) {
      return null;
    }
    for (final slot in track.slots) {
      if (identical(slot.vagao, platform)) {
        return slot.index;
      }
    }
    return null;
  }

  /// DEBUG-ONLY / TEMPORÁRIO: occupies all 8 slots at once purely so a
  /// tester can jump across the whole sequence of wagons before Módulo 5
  /// implements the real spawn/queda gameplay (progressive occupySlot
  /// calls driven by attack patterns). Replace or delete this method once
  /// that module exists — it has no gameplay meaning of its own, it's a
  /// QA shortcut for slots_config.json.
  void debugSpawnTestTrack() {
    for (final slot in track.slots) {
      boss.occupySlot(slot.index);
    }
  }

  /// Purely decorative: one [ChainSegment] per entry in
  /// `slots_config.json`'s `chainConnections.connections` (boss<->slot0
  /// and every consecutive slot pair — see module prompt, Tarefa 1/2).
  /// Every anchor point comes straight from that config; nothing here
  /// re-derives a position from `slot.x`/`slot.y`/`boss.x`/`boss.y`
  /// (those are ground-level, not where the chain should touch the
  /// wagon/boss art).
  ///
  /// Left at the default `priority` (same as the boss) and added here —
  /// after the boss, before `debugSpawnTestTrack()` spawns any [Vagao] — so
  /// same-priority paint order (insertion order) puts it below every wagon
  /// added afterwards. It sits above the backdrop unconditionally, since
  /// Módulo 12's parallax layers all take negative priorities (see
  /// `fx/fx_config.dart`) rather than sharing priority 0 the way the old
  /// single background sprite did.
  Future<void> _addChainSegments() async {
    final connections = arenaConfig.chainConnections.connections;
    final endChains = arenaConfig.chainConnections.endAnchors
        .where((a) => a.chainToSlot != null && a.toAnchor != null)
        .length;
    final segmentCount = connections.length + endChains;
    for (final (listIndex, connection) in connections.indexed) {
      final segment = ChainSegment(
        fromAnchor: Vector2(connection.fromAnchor.x, connection.fromAnchor.y),
        toAnchor: Vector2(connection.toAnchor.x, connection.toAnchor.y),
        segmentDistance: connection.distance,
        farSlot: track.slotAt(connection.to),
        // Both ends: when either wagon falls, the chain parts.
        // ("boss" as the near end is fixed scenery.)
        nearSlot: switch (connection.from) {
          final int index => track.slotAt(index),
          _ => null,
        },
        listIndex: listIndex,
        segmentCount: segmentCount,
      );
      _chainSegments.add(segment);
      await world.add(segment);
    }

    await _addEndAnchors();
  }

  /// Módulo 14, Frente 1 — the dock under the boss, plus the contact
  /// shadow on its deck.
  ///
  /// The shadow is a world sibling at [fxPriorityBossContactShadow] rather
  /// than a child of the boss: Flame draws a component's children *after*
  /// its own render, so a child shadow would be painted over the character
  /// instead of under him (the same reason `BossRimLight` is a sibling).
  /// It is centred on `boss.visibleFootY` — the real base of the art —
  /// which is the same line the dock's deck was placed on, so there is no
  /// gap between the boss's boots, his shadow and the plating by
  /// construction.
  Future<void> _addBossDock() async {
    bossDock = await BossDock.under(boss);
    await world.add(bossDock);

    final shadow = ContactShadow(
      width: bossContactShadowWidth,
      baseOpacity: bossContactShadowOpacity,
      priority: fxPriorityBossContactShadow,
    )
      ..position = Vector2(boss.position.x, boss.visibleFootY)
      ..sprite = Sprite(await images.load(fxContactShadowAssetPath));
    await world.add(shadow);
  }

  void _onBossDefeated() {
    attackDirector.finish();
    _pressedKeys = {};
    audio.victory();
    // Módulo 16: slow motion, title card and the camera held on the boss
    // while the defeat sheet plays out.
    cinematics.bossDefeated(bossFocus: _bossFocus());
    combatHud.showOperation('lista estabilizada');
    cameraDirector.shake(amplitude: 12, duration: 0.8);
    unawaited(onPhaseCompleted());
  }

  /// Set from the defeat until the player picks an option in the defeat
  /// window, so further damage while waiting does not count a second death.
  bool _defeatPending = false;

  /// Ends the fight if the player has run out of hit points. After the
  /// defeat card the phase opens the defeat window (`PhaseDefeatOverlay`):
  /// the player chooses between restarting the fight and going back to the
  /// hub.
  void _checkPlayerDefeat() {
    // Once the boss is down the phase is complete: never restart it under
    // the "fase concluída" screen — only the player's exit leaves it.
    if (!player.isDefeated || boss.isDefeated || _defeatPending) {
      return;
    }
    _defeatPending = true;
    registrarMorte();
    audio.defeat();
    // The attack in flight is cancelled at once; no new one starts while
    // the player is down.
    attackDirector.restart();
    unawaited(_offerRetryAfterCard());
  }

  Future<void> _offerRetryAfterCard() async {
    await cinematics.playerDefeated();
    oferecerRecomeco(_restartFight);
  }

  /// Resets both sides for another attempt: the attack in flight is
  /// cancelled first, so it cannot land on the restored track; then every
  /// hole the last fight left is refilled.
  void _restartFight() {
    _defeatPending = false;
    attackDirector.restart();
    boss.resetCombat();
    boss.restoreFullTrack();
    player.resetCombat();
  }

  /// Módulo 13, tarefa 6 — closes off the two ends of the track.
  ///
  /// Until now the chain decoration only ran wagon-to-wagon (plus
  /// boss-to-slot-0), so the wagon at either extremity had a chain leaving
  /// on one side and nothing at all on the other, which read as floating in
  /// the void. Each `endAnchors` entry in `slots_config.json` puts a wall
  /// fitting at a fixed point and, where it declares a `chainToSlot`, runs
  /// an ordinary [ChainSegment] from it to that slot's existing attach
  /// point.
  ///
  /// This is decoration only. The anchors have no hitbox, the segment is
  /// the same purely visual component already used between wagons, and
  /// nothing here reads or writes `next`/`prev`, slot coordinates, or the
  /// linked list.
  Future<void> _addEndAnchors() async {
    for (final endAnchor in arenaConfig.chainConnections.endAnchors) {
      await world.add(
        await ChainAnchor.at(
          tip: Vector2(endAnchor.tip.x, endAnchor.tip.y),
          side: ChainAnchorSide.fromConfig(endAnchor.sprite),
        ),
      );

      final slotIndex = endAnchor.chainToSlot;
      final toAnchor = endAnchor.toAnchor;
      if (slotIndex == null || toAnchor == null) {
        // An anchor whose own baked-in chain is the whole decoration (the
        // boss-side one, whose links disappear behind the boss and
        // continue as the pre-existing boss->slot 0 segment).
        continue;
      }

      final segment = ChainSegment(
        fromAnchor: Vector2(endAnchor.tip.x, endAnchor.tip.y),
        toAnchor: Vector2(toAnchor.x, toAnchor.y),
        segmentDistance: endAnchor.distance ??
            (Vector2(toAnchor.x, toAnchor.y) -
                    Vector2(endAnchor.tip.x, endAnchor.tip.y))
                .length,
        // Mirrors that wagon's state like any other segment, so this
        // chain breaks along with the one on its other side when the
        // end wagon falls.
        farSlot: track.slotAt(slotIndex),
        listIndex: arenaConfig.chainConnections.connections.length,
        segmentCount: arenaConfig.chainConnections.connections.length + 1,
      );
      // Registered like every other segment, so the phase-2 gold repaint
      // does not leave the track's end chain the one iron link in a gold
      // arena.
      _chainSegments.add(segment);
      await world.add(segment);
    }
  }

  /// Debug visual markers at every slot.x/y and at boss.x/y (ground-level,
  /// cyan/yellow), so position bugs (wrong coordinate) can be told apart
  /// from scale/collider bugs (right coordinate, wrong size) by eye — plus
  /// one magenta marker per `chainConnections` `fromAnchor`/`toAnchor`
  /// (the chain-attach points, ~[ChainConnectionsConfig.attachHeightAboveGround]
  /// above ground), to visually confirm each chain segment actually
  /// touches its two anchor points instead of floating or overshooting.
  /// Toggle with the `M` key.
  Future<void> _addDebugMarkers() async {
    void addMarker(DebugMarker marker) {
      _debugMarkers.add(marker);
      if (_debugMarkersVisible) {
        world.add(marker);
      }
    }

    for (final slot in track.slots) {
      final marker = DebugMarker(
        position: Vector2(slot.x, slot.y),
        color: const Color(0xFF00E5FF),
      );
      addMarker(marker);
    }

    final bossMarker = DebugMarker(
      position: Vector2(arenaConfig.boss.x, arenaConfig.boss.y),
      color: const Color(0xFFFFEB3B),
    );
    addMarker(bossMarker);

    final seenAnchors = <String>{};
    for (final connection in arenaConfig.chainConnections.connections) {
      for (final anchor in [connection.fromAnchor, connection.toAnchor]) {
        // fromAnchor/toAnchor are shared between adjacent connections
        // (slot[i]'s toAnchor == slot[i]'s next connection's fromAnchor) —
        // dedupe so overlapping markers don't stack.
        final key = '${anchor.x},${anchor.y}';
        if (!seenAnchors.add(key)) {
          continue;
        }
        final marker = DebugMarker(
          position: Vector2(anchor.x, anchor.y),
          color: const Color(0xFFFF00FF),
          radius: 4,
        );
        addMarker(marker);
      }
    }
  }

  /// Builds (but does not show) one [HeightRuler] per entity type — player,
  /// slot-0 wagon, boss — all sharing the same fixed [playerRenderedHeightPx]
  /// length (module task item 4: "régua/linha de referência de altura fixa
  /// ao lado do player, de um vagão e do boss simultaneamente"), so the
  /// section 2.1 scale ratios can be checked by eye: hidden by default,
  /// toggled with `L`. Uses the player's *rendered* height (110px post-
  /// Módulo 11, not the old raw-native 230px) so the ruler always reflects
  /// the player's real current on-screen size. The wagon ruler follows
  /// whatever wagon currently occupies slot 0, falling back to the bare
  /// slot ground point if that slot has been cleared via the debug
  /// controls.
  void _buildHeightRulers() {
    final slot0 = track.slotAt(0);

    _heightRulers.addAll([
      HeightRuler(
        groundAnchor: () => player.position,
        heightPx: playerRenderedHeightPx,
        color: const Color(0xFF00FF66),
        label: 'player',
      ),
      HeightRuler(
        groundAnchor: () =>
            slot0.vagao?.position ?? Vector2(slot0.x, slot0.y),
        heightPx: playerRenderedHeightPx,
        color: const Color(0xFF00E5FF),
        label: 'vagão (slot 0)',
      ),
      HeightRuler(
        groundAnchor: () => boss.position,
        heightPx: playerRenderedHeightPx,
        color: const Color(0xFFFFEB3B),
        label: 'boss',
      ),
    ]);
  }

  void _toggleHeightRulers() {
    _heightRulersVisible = !_heightRulersVisible;
    for (final ruler in _heightRulers) {
      if (_heightRulersVisible) {
        if (ruler.parent == null) {
          world.add(ruler);
        }
      } else {
        ruler.removeFromParent();
      }
    }
  }

  void _toggleDebugMarkers() {
    _debugMarkersVisible = !_debugMarkersVisible;
    for (final marker in _debugMarkers) {
      if (_debugMarkersVisible) {
        if (marker.parent == null) {
          world.add(marker);
        }
      } else {
        marker.removeFromParent();
      }
    }
  }

  /// Debug controls for this etapa: digit keys 0-7 call `occupySlot`,
  /// Shift+0-7 call `clearSlot`, `M` toggles the slot/boss position
  /// markers, for manual testing of every slot.
  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    // O Esc sobe para a tela, que abre as configurações.
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    final settings = GameSettings.instance;
    // Only the interact key skips the opening sequence; movement keys do
    // nothing until it ends (see [update]).
    if (event is KeyDownEvent &&
        cinematics.introPlaying &&
        settings.matches(GameAction.interact, event.logicalKey)) {
      cinematics.skipIntro();
      _pressedKeys = keysPressed;
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        settings.matches(GameAction.interact, event.logicalKey) &&
        _interact()) {
      return KeyEventResult.handled;
    }

    // Fase concluída: só a tecla de interagir (acima) faz algo agora — nada
    // de movimento nem atalhos de debug que reiniciem ou mexam na luta.
    if (boss.isDefeated) {
      _pressedKeys = {};
      return KeyEventResult.handled;
    }

    // Snapshot of currently-held keys, polled every frame by Player for
    // continuous movement (arrows/A-D) — separate from the one-shot
    // KeyDownEvent handling below for the debug slot/marker controls.
    _pressedKeys = keysPressed;

    // Módulo 15: ataque, dash e as outras teclas de controle são lidas
    // pelo player em [_pressedKeys] e nunca disparam atalho de debug.
    if (event is! KeyDownEvent || settings.isBound(event.logicalKey)) {
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyM) {
      _toggleDebugMarkers();
      return KeyEventResult.handled;
    }

    // Debug-only: toggle the fixed-height reference rulers (module task
    // item 4) beside the player, slot-0 wagon and boss.
    if (event.logicalKey == LogicalKeyboardKey.keyL) {
      _toggleHeightRulers();
      return KeyEventResult.handled;
    }

    // Debug-only isolated boss animation triggers (design doc section 4.1):
    // H = hit/stunned, X = exposed -> recovering -> idle.
    if (event.logicalKey == LogicalKeyboardKey.keyH) {
      boss.debugPlayHit();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyX) {
      boss.debugPlayExposed();
      return KeyEventResult.handled;
    }

    // Debug-only manual reset: reuses the real onPlayerDeath() hook
    // (Módulo 5), not a separate reset code path.
    if (event.logicalKey == LogicalKeyboardKey.keyR) {
      player.onPlayerDeath();
      return KeyEventResult.handled;
    }

    // Debug-only: force the next attack in the current phase's rotation,
    // instead of waiting out the interval.
    if (event.logicalKey == LogicalKeyboardKey.keyK) {
      attackDirector.runNextAttack();
      return KeyEventResult.handled;
    }

    // Debug-only: knock a chunk off the boss's HP so the phase
    // transitions (and the gold chains / orphan node they unlock) can be
    // reached without playing the whole fight.
    if (event.logicalKey == LogicalKeyboardKey.keyP) {
      boss.enterExposed(0.2);
      boss.takeDamage(3);
      return KeyEventResult.handled;
    }

    final index = _debugSlotKeys[event.logicalKey];
    if (index == null) {
      return KeyEventResult.ignored;
    }

    final isShiftPressed = keysPressed.contains(LogicalKeyboardKey.shiftLeft) ||
        keysPressed.contains(LogicalKeyboardKey.shiftRight);
    final isControlPressed = keysPressed.contains(LogicalKeyboardKey.controlLeft) ||
        keysPressed.contains(LogicalKeyboardKey.controlRight);

    if (isControlPressed) {
      // Ctrl+0-7: RemoverNo debug trigger (tremor -> falling ->
      // clearSlot). Deliberately bypasses the non-adjacency rule — a debug
      // key exists to set up arrangements the boss would never choose.
      boss.debugTriggerVagaoFantasma(index);
    } else if (isShiftPressed) {
      boss.clearSlot(index);
    } else {
      boss.occupySlot(index);
    }
    return KeyEventResult.handled;
  }

  /// Módulo 12, item 1 — the parallax backdrop that replaces the single
  /// static `caverna-gotica-pixelart.png` sprite the arena used through
  /// Módulos 0-11.
  ///
  /// The replacement is deliberate and unavoidable: that sprite is fully
  /// opaque at exactly the canvas size, so any layer placed behind it would
  /// never be visible. `layer-far.png`/`layer-mid.png` are a decomposition
  /// of that same gothic-cave artwork — `far` is the hazier, aerial-
  /// perspective distance, `mid` is the same scene darker with its arch
  /// openings punched out to real alpha, which is what lets `far` show
  /// through it.
  ///
  /// Stack, back to front:
  ///  1. [SkyFill] — the solid sampled sky tone, covering the whole visible
  ///     rect (in particular the band above `far`'s 639px top edge that
  ///     `mid`'s 768px reaches but `far` does not);
  ///  2. `layer-far` at [parallaxFactorFar];
  ///  3. `layer-mid` at [parallaxFactorMid];
  ///  4. the foreground frame at [parallaxFactorForeground], in front of
  ///     the gameplay (see [fxPriorityForeground]).
  ///
  /// The new layers are panoramas, not tiles: each is centred on the arena
  /// at its own scale (smaller detail = farther away), base-aligned to the
  /// canvas bottom, and mirror-tiled only as a fallback for wide screens.
  /// Their scroll is driven by the camera, so they respond to the easing
  /// and the clamping in [CameraDirector], not just to raw player movement.
  Future<void> _addParallaxBackdrop() async {
    final baselineY = arenaConfig.canvas.height;
    // The camera x at which the layers line up with the world as authored:
    // the canvas centre, i.e. where the camera starts — and where each
    // panorama is centred.
    final referenceX = arenaConfig.canvas.width / 2;
    final lavaSurface = _lavaSurfaceY;
    final heatWarp = lavaSurface == null
        ? null
        : HeatWarp(
            bottomY: lavaSurface,
            height: heatWarpHeight,
            amplitude: heatWarpAmplitude,
          );

    await world.add(SkyFill(camera: camera, color: parallaxSkyFillColor));

    final far = await ParallaxLayer.load(
      camera: camera,
      assetPath: backgroundLayerFarAssetPath,
      parallaxFactor: parallaxFactorFar,
      baselineY: baselineY,
      referenceX: referenceX,
      topFadeHeight: parallaxTopFadeFar,
      skyFillColor: parallaxSkyFillColor,
      priority: fxPriorityLayerFar,
      scale: parallaxScaleFar / backdropSupersample,
      centreX: referenceX,
      mirrorTiles: true,
      heatWarp: heatWarp,
    );
    await world.add(far);
    await world.add(
      PaintedLanternGlows(
        layer: far,
        lanterns: layerFarLanterns,
        opacity: paintedLanternOpacityFar,
        priority: fxPriorityFarLanternGlow,
      ),
    );
    await world.add(
      DepthHaze(camera: camera, topY: depthHazeTopY, bottomY: baselineY),
    );

    final mid = await ParallaxLayer.load(
      camera: camera,
      assetPath: backgroundLayerMidAssetPath,
      parallaxFactor: parallaxFactorMid,
      baselineY: baselineY,
      referenceX: referenceX,
      topFadeHeight: parallaxTopFadeMid,
      skyFillColor: parallaxSkyFillColor,
      priority: fxPriorityLayerMid,
      scale: parallaxScaleMid / backdropSupersample,
      centreX: referenceX,
      mirrorTiles: true,
      heatWarp: heatWarp,
    );
    await world.add(mid);
    await world.add(
      PaintedLanternGlows(
        layer: mid,
        lanterns: layerMidLanterns,
        opacity: paintedLanternOpacityMid,
        priority: fxPriorityMidLanternGlow,
      ),
    );
    if (lavaSurface != null) {
      await world.add(LavaUplight(camera: camera, surfaceY: lavaSurface));
    }

    // Embers and ash at three depths, each with its own seed so the layers
    // never line up.
    for (final (i, depth)
        in [moteDepthFar, moteDepthMid, moteDepthNear].indexed) {
      await world.add(
        DriftingMotes(
          camera: camera,
          depth: depth,
          topY: 0,
          bottomY: lavaSurface ?? baselineY,
          seed: 17 + i,
        ),
      );
    }

    await world.add(
      await ParallaxLayer.load(
        camera: camera,
        assetPath: backgroundForegroundAssetPath,
        parallaxFactor: parallaxFactorForeground,
        baselineY: baselineY + parallaxForegroundDrop,
        referenceX: referenceX,
        topFadeHeight: 0,
        skyFillColor: parallaxSkyFillColor,
        priority: fxPriorityForeground,
        scale: parallaxScaleForeground / backdropSupersample,
        centreX: referenceX,
        mirrorTiles: true,
      ),
    );
  }

  /// World y of the lava surface, or null when the config has no lava.
  double? get _lavaSurfaceY {
    final bottom = arenaConfig.lavaBottomY;
    return bottom == null ? null : bottom - lavaSurfaceAboveBottom;
  }

  /// The cart giving under the player: a dip scaled by the impact, and a
  /// swing whose size grows with how far off-centre the player landed and
  /// with the length of the cart's hanger chains (the low carts hang the
  /// longest and swing the most, and the slowest).
  void _rockLandedWagon(Vector2 footPosition, double impactSpeed) {
    final platform = player.supportingPlatform;
    if (platform is! Vagao) {
      return;
    }
    final rail = arenaConfig.overheadRail;
    final hanger = rail == null
        ? 200.0
        : platform.position.y - vagaoSuspensionTopHeight - rail.bottomY;
    final impact =
        (impactSpeed / player.movement.jumpVelocity.abs()).clamp(0.35, 1.0);
    final offCentre =
        ((footPosition.x - platform.position.x) / (vagaoColliderWidth / 2))
            .clamp(-1.0, 1.0);
    platform.landingImpact(
      bounce: wagonLandingBounceMax * impact,
      // Even a dead-centre landing sets it rocking a little.
      sway: wagonLandingSwayMax *
          impact *
          (hanger / 420).clamp(0.3, 1.0) *
          (offCentre.abs() < 0.15
              ? 0.3 * (offCentre.isNegative ? -1 : 1)
              : offCentre),
      swayPeriod:
          wagonLandingSwayPeriodPerSqrtPx * math.sqrt(math.max(hanger, 1)),
    );
  }

  /// Módulo 12, item 2 (lanterns): one additive glow per
  /// `decorativeAnchors` entry in `slots_config.json`, at that anchor's
  /// exact coordinate. Every anchor group in the config is used, so a
  /// future group added there lights up without a code change.
  ///
  /// Added at [fxPriorityLanternGlow] — above the backdrop layers, below
  /// every gameplay entity — so the light pools sit on the scenery and
  /// never wash out the player, wagons or boss.
  Future<void> _addLanternGlows() async {
    var index = 0;
    for (final anchors in arenaConfig.decorativeAnchors.values) {
      for (final anchor in anchors) {
        await world.add(
          await GlowLight.load(
            position: Vector2(anchor.x, anchor.y),
            diameter: lanternGlowDiameter,
            baseOpacity: lanternGlowOpacity,
            pulseOpacityAmplitude: lanternGlowFlickerAmplitude,
            pulseSpeed: lanternGlowFlickerSpeed,
            // Staggered phases so the lanterns flicker independently
            // instead of breathing in unison.
            phase: index * 1.31,
            priority: fxPriorityLanternGlow,
          ),
        );
        index++;
      }
    }
  }

  /// Módulo 12, items 2 and 3 — everything that makes the boss the focal
  /// point, all of it read-only with respect to the boss itself:
  ///  * [BossRimLight]: a warm backlit halo behind the silhouette, in the
  ///    world at [fxPriorityBossBackdropFx] so it paints under the boss;
  ///  * a pulsing, hotter-tinted [GlowLight] over the eyes, added as a
  ///    *child* of the boss (children always paint over their parent) at
  ///    the eye position measured off the spritesheet and converted through
  ///    the already-calibrated [bossDisplayScale];
  ///  * an optional slow `smoke-wisp` loop drifting off the boss.
  ///
  /// None of this touches `boss.position`, `boss.size`, `bossDisplayScale`
  /// or the boss's animation/state machine.
  Future<void> _addBossHighlightFx() async {
    await world.add(BossRimLight(boss: boss));

    await boss.add(
      await GlowLight.load(
        // Boss-local coordinates: frame-space eye position scaled by the
        // component's own frame->world ratio, which *is* bossDisplayScale.
        position: Vector2(
          bossEyeFrameX * bossDisplayScale,
          bossEyeFrameY * bossDisplayScale,
        ),
        diameter: bossEyeGlowDiameter,
        baseOpacity: bossEyeGlowOpacity,
        pulseOpacityAmplitude: bossEyeGlowPulseOpacityAmplitude,
        pulseScaleAmplitude: bossEyeGlowPulseScaleAmplitude,
        pulseSpeed: bossEyeGlowPulseSpeed,
        tint: bossEyeGlowTint,
      ),
    );

    await add(_BossSmokeEmitter(boss: boss, effectsParent: world));
  }

  /// Módulo 12, item 4: the landing puff, at the foot contact point the
  /// player reports.
  Future<void> _spawnLandingDust(Vector2 footPosition) async {
    await world.add(await SpriteBurst.dustPoof(footPosition));
  }

  void _logLoadedArenaConfig() {
    if (!kDebugMode) return;
    final buffer = StringBuffer()
      ..writeln('=== ArenaConfig loaded from $arenaConfigAssetPath ===')
      ..writeln(
        'canvas: width=${arenaConfig.canvas.width}, '
        'height=${arenaConfig.canvas.height}, '
        'source=${arenaConfig.canvas.source}',
      )
      ..writeln(
        'track: type=${arenaConfig.track.type}, '
        'orientation=${arenaConfig.track.orientation}, '
        'slotCount=${arenaConfig.track.slotCount}, '
        'startX=${arenaConfig.track.startX}, endX=${arenaConfig.track.endX}',
      )
      ..writeln('slots (${arenaConfig.slots.length}):');
    for (final slot in arenaConfig.slots) {
      buffer.writeln(
        '  slot[${slot.index}] x=${slot.x}, y=${slot.y}, '
        'next=${slot.next}, prev=${slot.prev}',
      );
    }
    buffer
      ..writeln(
        'boss: x=${arenaConfig.boss.x}, y=${arenaConfig.boss.y}, '
        'anchor=${arenaConfig.boss.anchor}, facing=${arenaConfig.boss.facing}',
      )
      ..writeln(
        'deathZone: type=${arenaConfig.deathZone.type}, '
        'y=${arenaConfig.deathZone.y}',
      )
      ..writeln('decorativeAnchors:');
    for (final entry in arenaConfig.decorativeAnchors.entries) {
      buffer.writeln('  ${entry.key}: ${entry.value.length} anchor(s)');
      for (final anchor in entry.value) {
        buffer.writeln('    x=${anchor.x}, y=${anchor.y}');
      }
    }
    buffer.write('=== end of ArenaConfig ===');

    developer.log(buffer.toString(), name: 'VagoneiroArenaGame');
    // ignore: avoid_print
    print(buffer.toString());
  }
}

/// Módulo 12, item 2 (optional ambience): releases a faint `smoke-wisp`
/// off the boss every [bossSmokeInterval] seconds.
///
/// Spawned into the world at [fxPriorityBossBackdropFx] so the smoke drifts
/// up *behind* the boss, reinforcing the rim light's separation from the
/// backdrop instead of covering the character. Positions are derived from
/// the boss's own `position`/`size` (i.e. from the calibrated 176px height)
/// and nothing here writes to the boss.
class _BossSmokeEmitter extends Component {
  final VagoneiroBoss boss;
  final Component effectsParent;

  double _timer = 0;
  final math.Random _random = math.Random();

  _BossSmokeEmitter({required this.boss, required this.effectsParent});

  @override
  void update(double dt) {
    super.update(dt);
    _timer -= dt;
    if (_timer > 0) {
      return;
    }
    _timer = bossSmokeInterval;
    _emit();
  }

  Future<void> _emit() async {
    // Shoulder height: roughly two thirds up the boss's rendered height,
    // jittered horizontally across the torso.
    final origin = Vector2(
      boss.position.x + (_random.nextDouble() * 2 - 1) * boss.size.x * 0.18,
      boss.position.y - boss.size.y * 0.62,
    );
    final wisp = await smokeWispBurst(
      origin,
      priority: fxPriorityBossBackdropFx,
    );
    if (isRemoved) {
      return;
    }
    await effectsParent.add(wisp);
  }
}
