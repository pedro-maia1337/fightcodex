import 'dart:developer' as developer;
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flame/components.dart';

import '../../../hub/phone/hub_shop.dart';
import '../../../shared/fx/combat_flash.dart';
import '../../../shared/hud/code_panels.dart';
import '../../../shared/hud/combat_hud.dart';
import '../../../shared/player/player.dart';
import '../../../shared/time/game_time_waits.dart';
import '../audio/linked_list_audio.dart';
import '../fx/arena_cinematics.dart';
import '../fx/attack_fx.dart';
import '../fx/insert_fx.dart';
import '../fx/linked_list_effects.dart';
import '../track/linear_track.dart';
import '../track/slot.dart';
import '../wagon/vagao.dart';
import 'boss_combat.dart';
import 'boss_projectiles.dart';
import 'vagoneiro_boss.dart';
import '../fx/linked_list_fx_config.dart';
import '../fx/slot_highlight.dart';

/// Módulo 15, Frente 3 — the fight itself, cut down to two primitives.
///
/// Owns *when* things happen; [VagoneiroBoss] owns *what* they do to the
/// list. The split matters: every list mutation here goes through
/// `boss.removerNo` / `boss.insertAtHead`, which are themselves written
/// purely in terms of `occupySlot` / `clearSlot`, so the design doc's
/// section 3.0 rule (a `Vagao` never moves between slots; only the boss
/// inserts and removes) is enforced by the fact that this class has no
/// other way to touch a slot.
///
/// **The roster is two attacks and the type system says so.** [BossAttack]
/// has exactly two values and [_execute] is an exhaustive switch over it,
/// so a third attack cannot be added here without the compiler asking for
/// it by name — which is the check Mudança 1 asks to hold permanently, not
/// just on the day it was written. Corrente Restritiva, Lista Dupla, Nó
/// Órfão and Ciclo Corrompido are gone: no telegraph, no pointer
/// corruption, no unlinked node, no `TrackEnd`, no reversibility flag.
///
/// The three phases differ only in [PhaseCadence] — how fast, how many
/// holes at once, what may be chained. Never in what an attack *does*.
/// Seconds after the opening sequence before the first combo.
const double firstAttackDelay = 1.2;

/// Extra telegraph on the push, so the whistle animation and the banner
/// read before the shove lands.
const double pushTelegraphExtra = 0.35;

/// The shove's wave down the train: delay between consecutive carts and
/// the kick of the head cart.
const double shuntWaveStep = 0.05;
const double shuntWaveAmplitude = 18;

/// RemoverNo: the wind-up at the end of the telegraph, how long the chain
/// takes to reach the cart, and the height of the lock-on reticle above
/// the slot's ground point (the cart's body).
const double removerNoWindUp = 0.35;
const double chainLashExtendTime = 0.24;
const double removerNoReticleHeight = 42;

/// InserirNo: how often the locomotive chuffs while the whistle telegraph
/// runs.
const double pushSteamInterval = 0.22;

class AttackDirector extends Component with GameTimeWaits {
  final VagoneiroBoss boss;
  final LinearTrack track;
  final Player player;

  /// Where overlays are added — the game world, in the same coordinate
  /// space as the slots.
  final Component overlayParent;

  final CombatHud hud;

  /// Small screen shake, reusing the arena's existing camera director.
  /// Called on the frame the new wagon lands in slot 0 (Mudança 2).
  final void Function() shakeCamera;

  /// Módulo 16: the cinematic beats (banners, hit-stop, camera) — the
  /// director tells it *when*, it decides how it looks.
  final ArenaCinematics cinematics;

  /// Spawns `dust-poof.png` at a world point. Supplied as a callback for
  /// the same reason [Player.onLanded] is: this class stays free of any
  /// asset knowledge, and the arena keeps owning the one place that
  /// decides what a puff of dust looks like (Mudança 2).
  final void Function(Vector2 position) spawnDust;

  /// Sons da luta (apito, mira, empurrão, golpe no boss).
  final LinkedListAudio audio;

  /// Where the locomotive's chimney is, for its steam during the whistle.
  /// Null = no locomotive in this arena.
  final Vector2 Function()? chimneyTop;

  /// Onde ficam os pivôs das correntes que penduram os vagões (o trilho de
  /// cima): o vagão puxado pelo RemoverNo balança como pêndulo a partir
  /// daí. Nulo = um comprimento padrão.
  final double? railBottomY;

  /// O código que o Vagoneiro roda (painéis Terminal e Memória): cada
  /// RemoverNo/InserirNo vira as linhas de ponteiro que ele executa.
  final CodeBoard board;

  AttackDirector({
    CodeBoard? board,
    this.chimneyTop,
    this.railBottomY,
    required this.boss,
    required this.track,
    required this.player,
    required this.overlayParent,
    required this.hud,
    required this.shakeCamera,
    required this.spawnDust,
    required this.audio,
    required this.cinematics,
  }) : board = board ?? CodeBoard();

  final math.Random _random = math.Random();

  /// Seconds until the next attack fires.
  double _nextAttackIn = firstAttackDelay;

  /// True while an attack's telegraph/execution is running, so the
  /// scheduler cannot start a second one on top of it.
  bool _busy = false;

  /// Whether a combo is running right now.
  bool get isBusy => _busy;

  /// The last combo drawn (never repeated back to back) and every combo
  /// of this fight, newest last — for the HUD, the debug harness and tests.
  BossCombo? lastCombo;
  final List<BossCombo> combos = [];

  /// Set to true once the fight is over (either side).
  bool _finished = false;

  /// When false, the scheduler never starts a combo on its own; attacks
  /// called explicitly ([runNextAttack], [inserirNo], [removerNo]) still
  /// run. Exists for the snapshot tool (`SNAPSHOT_NO_ATTACKS`), so frames
  /// taken from different versions show the same scene.
  bool autoSchedule = true;

  /// Bumped by [restart]/[finish]. An attack captures it when it starts and
  /// stops at its next wait if it changed — so a fight restarted mid-
  /// telegraph never lets the old attack land on the new fight, and two
  /// attacks can never overlap.
  int _epoch = 0;

  /// The last outcome resolved, kept for the debug harness and the tests.
  AttackOutcome? lastOutcome;

  /// The last sequence of primitives the boss actually ran, newest last.
  /// Exposed for the tests and the debug harness: it is the cheapest way
  /// to assert "the roster really is two attacks" against a live fight.
  final List<BossAttack> executed = [];

  PhaseCadence get cadence => cadenceFor(boss.phase);

  // ---------------------------------------------------------------------------
  // Scheduling
  // ---------------------------------------------------------------------------

  @override
  void update(double dt) {
    super.update(dt);
    if (!autoSchedule ||
        _finished ||
        _busy ||
        boss.isDefeated ||
        player.isDefeated) {
      return;
    }

    // Módulo 16: the boss waits for the opening sequence to finish.
    if (cinematics.introPlaying) {
      _nextAttackIn = firstAttackDelay;
      return;
    }

    // The boss does not start a new attack while he is still being
    // punished for the last one — the exposed window is the player's turn —
    // nor while the phase-change animation plays.
    if (boss.isExposed || boss.isTransitioning) {
      _nextAttackIn = cadence.interval;
      return;
    }

    _nextAttackIn -= dt;
    if (_nextAttackIn > 0) {
      return;
    }
    _nextAttackIn = cadence.interval;
    runNextAttack();
  }

  /// Runs the next beat of the fight: one [BossCombo].
  ///
  /// Módulo 16: was a strict remove/insert alternation with optional
  /// chaining. Now the boss draws a named combo (weighted, never the same
  /// twice in a row, biased by where the player stands — see [pickCombo]),
  /// plays its steps [PhaseCadence.chainGap] apart, and then **opens his
  /// guard** for the combo's recovery window. Still only the two
  /// primitives, still the same adjacency rule.
  Future<void> runNextAttack() async {
    if (_busy) {
      return;
    }
    _busy = true;
    final epoch = _epoch;
    try {
      final phaseCadence = cadence;
      final combo = pickCombo(
        cadence: phaseCadence,
        previous: lastCombo,
        playerSlot: player.currentSlotIndex,
        slotCount: track.slots.length,
        canRemove: removableSlots().isNotEmpty &&
            openHoleCount < phaseCadence.maxSimultaneousHoles,
        roll: _random.nextDouble(),
      );
      lastCombo = combo;
      combos.add(combo);
      hud.showOperation('combo: ${combo.label}');
      if (combo.steps.length > 1) {
        hud.announce(combo.label);
      }

      for (var i = 0; i < combo.steps.length; i++) {
        if (_finished || boss.isDefeated || player.isDefeated) {
          return;
        }
        if (i > 0) {
          await _wait(phaseCadence.chainGap);
        }
        await _execute(combo.steps[i]);
      }

      // The player's turn: the boiler overheats and the guard drops.
      if (!_finished && !boss.isDefeated && !player.isDefeated) {
        boss.enterExposed(combo.recoveryWindow);
        hud.announce('CALDEIRA EXPOSTA - ATAQUE!');
      }
    } on _AttackCancelled {
      _log('ataque interrompido: a luta reiniciou ou acabou');
    } finally {
      // A restart already cleared `_busy` and may have started a new beat;
      // only the beat that still owns the epoch may release it.
      if (epoch == _epoch) {
        _busy = false;
      }
    }
  }

  /// The exhaustive dispatch. Adding a third [BossAttack] breaks the build
  /// here — by design.
  Future<void> _execute(BossAttack attack) async {
    executed.add(attack);
    switch (attack) {
      case BossAttack.removerNo:
        await removerNo();
      case BossAttack.inserirNo:
        await inserirNo();
    }
  }

  /// A telegraph length inside this phase's window, re-rolled per attack so
  /// the wind-up is readable but never metronomic.
  double _telegraphDuration() {
    final c = cadence;
    return c.telegraphMin +
        _random.nextDouble() * (c.telegraphMax - c.telegraphMin);
  }

  // ---------------------------------------------------------------------------
  // Phase transitions
  // ---------------------------------------------------------------------------

  /// Wired to `boss.onPhaseChanged`.
  ///
  /// Módulo 15: this used to be where phase 2 unlocked reversibility, gold
  /// chains and the orphan node. It unlocks nothing now — a phase change
  /// is a change of tempo, announced and otherwise inert, which is exactly
  /// what Mudança 1 asks the progression to be.
  void onPhaseChanged(BossPhase phase) {
    final c = cadenceFor(phase);
    hud.showOperation(
      'cadência: telegraph ${c.telegraphMin.toStringAsFixed(2)}'
      '-${c.telegraphMax.toStringAsFixed(2)}s · '
      'intervalo ${c.interval.toStringAsFixed(2)}s · '
      'até ${c.maxSimultaneousHoles} buraco(s)',
    );
    _log(
      'fase -> ${phase.name}: mesmas duas primitivas, '
      'intervalo ${c.interval.toStringAsFixed(2)}s',
    );
  }

  // ---------------------------------------------------------------------------
  // (a) RemoverNo — Mudança 1 (a)
  // ---------------------------------------------------------------------------

  /// Every slot the boss is **allowed** to remove right now.
  ///
  /// This is the single place the non-adjacency rule lives, and it is
  /// applied at the moment of selection rather than checked afterwards, so
  /// there is no window in which an illegal pair exists (Mudança 1 (a):
  /// "nunca pode haver dois buracos adjacentes ao mesmo tempo, sob nenhuma
  /// circunstância, em nenhuma fase").
  ///
  /// A slot is a candidate when:
  ///  * it holds a wagon that is currently `idle` — a wagon still
  ///    `spawning`, already trembling or already falling is not a node the
  ///    boss can decide to remove; and
  ///  * **neither** immediate neighbour (`i-1`, `i+1`) is already a hole
  ///    or on its way to becoming one. [_isHoleOrBecomingOne] treats
  ///    `tremor`, `falling`, `removed` and "empty" as the same thing on
  ///    purpose: by the time this removal's own tremor finishes, a
  ///    neighbour that is trembling *now* will be a hole, so allowing it
  ///    would produce the forbidden adjacent pair a second later. Checking
  ///    only for present emptiness is the bug that lets two holes open
  ///    side by side.
  ///
  /// The phase's [PhaseCadence.maxSimultaneousHoles] is applied on top by
  /// [removerNo] — it caps *how many*, while this caps *where*.
  List<int> removableSlots() {
    final candidates = <int>[];
    for (final slot in track.slots) {
      final vagao = slot.vagao;
      if (vagao == null || vagao.state != VagaoState.idle) {
        continue;
      }
      if (_isHoleOrBecomingOne(slot.index - 1) ||
          _isHoleOrBecomingOne(slot.index + 1)) {
        continue;
      }
      candidates.add(slot.index);
    }
    return candidates;
  }

  /// Whether [index] is, or is about to become, a gap in the rail.
  ///
  /// Out-of-range indices are **not** holes: the ends of the track are
  /// walls, not missing nodes, and treating them as gaps would forbid the
  /// boss from ever removing slot 0 or slot N-1.
  bool _isHoleOrBecomingOne(int index) {
    if (index < 0 || index >= track.slots.length) {
      return false;
    }
    final vagao = track.slotAt(index).vagao;
    if (vagao == null) {
      return true;
    }
    return vagao.state == VagaoState.tremor ||
        vagao.state == VagaoState.falling ||
        vagao.state == VagaoState.removed;
  }

  /// How many holes (present or imminent) the rail already has.
  int get openHoleCount => [
        for (var i = 0; i < track.slots.length; i++)
          if (_isHoleOrBecomingOne(i)) i,
      ].length;

  /// **RemoverNo.** Picks a legal occupied slot, plays the existing
  /// `tremor -> falling` sequence on it, and leaves `slot[i].vagao = null`.
  ///
  /// The damage path is the pre-existing one and nothing else: if the
  /// player is standing on the wagon when it enters `falling`,
  /// `Player.update` notices `isSolid` flip, drops them and fires
  /// `onSupportLost`, which the arena charges as [removerNoDamage]. No new
  /// hitbox, no new state (Mudança 1 (a)).
  Future<void> removerNo() async {
    if (openHoleCount >= cadence.maxSimultaneousHoles) {
      // The rail already has as many gaps as this phase allows. Not a
      // skipped turn — the scheduler will come back on the next beat.
      _log('removerNo abortado: $openHoleCount buraco(s) já abertos');
      return;
    }

    final candidates = removableSlots();
    if (candidates.isEmpty) {
      _log('removerNo abortado: nenhum slot elegível (regra de adjacência)');
      return;
    }

    // Prefer the slot the player is standing on: an attack that threatens
    // nothing is not a telegraph, it is scenery.
    final target = candidates.contains(player.currentSlotIndex)
        ? player.currentSlotIndex
        : candidates[_random.nextInt(candidates.length)];

    boss.playState(BossState.observing);
    _showRemoval(target);
    hud.showOperation('mirando slot[$target] - removerNo');
    hud.announce('REMOVER NO  slot[$target]');
    audio.aim();

    // Rolled once and held: `SlotHighlight.remaining` counts itself down
    // from the frame it mounts, so reading it back after the `await` would
    // wait for slightly less than the telegraph the player was shown.
    final telegraph = _telegraphDuration();
    final targetSlot = track.slotAt(target);
    final aimPoint = Vector2(
      targetSlot.x,
      targetSlot.y - slotTelegraphHeightAboveGround,
    );
    await overlayParent.add(
      SlotHighlight(
        position: aimPoint,
        remaining: telegraph,
        color: removerNoTelegraphColor,
      ),
    );
    // De onde vem e o que arrebenta: o arco da corrente até o engate e o
    // engate esquentando e rachando.
    final aimed = targetSlot.vagao;
    if (aimed != null) {
      overlayParent.add(
        RemovalTelegraph(
          from: () => bossHand,
          vagao: aimed,
          duration: telegraph,
          color: removerNoTelegraphColor,
        ),
      );
    }
    // The lock-on: brackets closing on the cart. The camera stays on the
    // player — the opening is the only shot that takes it away.
    await overlayParent.add(
      TargetReticle(
        target: Vector2(targetSlot.x, targetSlot.y - removerNoReticleHeight),
        duration: telegraph,
        color: removerNoTelegraphColor,
      ),
    );

    // The last stretch of the telegraph is the wind-up (`chainAttack`,
    // the reach at the end of soco.png's observing row).
    final windUp = math.min(removerNoWindUp, telegraph * 0.4);
    await _wait(telegraph - windUp);
    boss.playState(BossState.chainAttack);
    final next = target + 1 < track.slots.length &&
            track.slotAt(target + 1).vagao != null
        ? 'slot[${target + 1}]'
        : 'null';
    board
      ..activeLine = 1
      ..write('prox', next);
    await _wait(windUp);

    // Re-check: the telegraph is long enough for the arrangement to have
    // changed under it (a chained insertion in phase 3 relabels every
    // slot). The rule is about the state at the moment of removal, so it
    // is verified again here rather than trusted from before the wait.
    final vagao = targetSlot.vagao;
    if (!removableSlots().contains(target) || vagao == null) {
      _log('removerNo($target) cancelado: deixou de ser elegível');
      board.clearCode();
      boss.playState(BossState.idle);
      return;
    }

    // Módulo 16: the chain throw (soco.png row 2) is what breaks the link.
    // The chain itself now flies: it whips out from his hand, bites into
    // the cart's roof, holds it while it shakes loose, and recoils once
    // it drops.
    boss.playState(BossState.chainThrow);
    final hand = bossHand;
    await overlayParent.add(
      ChainLash(
        from: hand,
        vagao: vagao,
        extendTime: chainLashExtendTime,
        maxHold: vagaoTremorDuration + 0.6,
        pivotLength: _pivotLengthFor(vagao),
        onYank: (at) {
          boss.playState(BossState.chainThrow);
          overlayParent
            ..add(
              SparkSpray(
                origin: at,
                angle: math.atan2(hand.y - at.y, hand.x - at.x),
                spread: math.pi / 3,
                count: 8,
                maxSpeed: 420,
                lifetime: 0.3,
              ),
            )
            ..add(Shockwave(centre: at, radius: 34, squash: 1, duration: 0.18));
          cinematics.chainYank(at: at);
        },
        onHook: (at) {
          overlayParent.add(
            SparkSpray(
              origin: at,
              angle: math.atan2(at.y - hand.y, at.x - hand.x),
              spread: math.pi / 2,
              count: 12,
            ),
          );
          cinematics.chainHook(from: hand, at: at);
        },
      ),
    );
    await _wait(chainLashExtendTime);
    final sizeBefore = _nodeCount;
    boss.removerNo(target);
    board.activeLine = 2;
    if (target == 0) board.write('cabeca', next);
    _throwLoosePointer(targetSlot, vagao);

    // The wagon owns the rest of the timing (tremor + fall); the director
    // only needs to stay out of the way while it plays.
    await _wait(vagaoTremorDuration);
    board
      ..activeLine = 3
      ..write('alvo', 'null')
      ..write('tamanho', sizeBefore - 1);
    boss.playState(BossState.idle);
  }

  /// Quantos nós (vagões) a lista tem agora.
  int get _nodeCount => track.slots.where((s) => s.vagao != null).length;

  /// O Terminal do RemoverNo: na cabeça, a cabeça anda; no meio, o anterior
  /// passa a apontar para o próximo do alvo.
  void _showRemoval(int target) {
    final lines = target == 0
        ? const [
            'alvo = cabeca;',
            'prox = alvo.prox;',
            'cabeca = prox;',
            'free(alvo);',
          ]
        : const [
            'alvo = ant.prox;',
            'prox = alvo.prox;',
            'ant.prox = prox;',
            'free(alvo);',
          ];
    board
      ..show(lines, title: 'REMOVER NO', active: 0)
      ..forget('cabeca')
      ..forget('prox');
    if (target == 0) {
      board.forget('ant');
    } else {
      board.write('ant', 'slot[${target - 1}]');
    }
    board
      ..write('alvo', 'slot[$target]')
      ..write('tamanho', _nodeCount);
  }

  /// Do trilho de cima até o meio do vagão: o comprimento do pêndulo.
  double _pivotLengthFor(Vagao vagao) {
    final rail = railBottomY;
    if (rail == null) return 300;
    return math.max(120, vagao.position.y - vagaoLandingHeight * 0.5 - rail);
  }

  /// Where the boss's chain hand is: low on the side facing the track.
  Vector2 get bossHand {
    final facingSign = boss.facing == 'left' ? -1.0 : 1.0;
    return Vector2(
      boss.position.x + facingSign * boss.size.x * 0.24,
      boss.visibleFootY - boss.size.y * 0.42,
    );
  }

  // ---------------------------------------------------------------------------
  // (b) InserirNo — Mudança 1 (b) + Mudança 2
  // ---------------------------------------------------------------------------

  /// **InserirNo.** Inserts a new node at slot 0 — always slot 0, the end
  /// of the rail the boss stands at — and relabels the logical contents of
  /// `slot[0..N-2]` into `slot[1..N-1]`.
  ///
  /// No `Vagao` component is repositioned (design doc section 3.0). The
  /// only thing that physically moves is the **player**, tweened to the
  /// new position of the content they were standing on. That is also what
  /// sells the push — the shove is felt, not simulated — and Mudança 2 is
  /// entirely about making that tween read as a shove instead of a cut.
  Future<void> inserirNo() async {
    // Módulo 16: the whistle (soco.png row 1) instead of the spyglass. O
    // aviso vai para o HUD, como o do RemoverNo — a câmera fica com o
    // player e a vida continua à vista.
    boss.playState(BossState.whistle);
    board
      ..show(const [
        'novo = new Vagao();',
        'novo.prox = cabeca;',
        'cabeca = novo;',
        'tamanho++;',
      ], title: 'INSERIR NA CABECA', active: 0)
      ..forget('alvo')
      ..forget('ant')
      ..forget('prox')
      ..write('cabeca', 'slot[0]')
      ..write('tamanho', _nodeCount);
    hud.showOperation('apito - empurrao vindo do slot[0]');
    hud.announce('INSERIR NA CABECA');
    _whistle();
    cinematics.pushTelegraph();

    // See removerNo: the duration is held rather than read back off the
    // component, which starts counting down as soon as it mounts.
    final telegraph = _telegraphDuration() + pushTelegraphExtra;
    _chuff(telegraph);

    // O nó novo desce acorrentado sobre o slot 0 enquanto o boss junta
    // pressão; ambos somem se a luta reiniciar no meio do telegraph.
    final beatEpoch = _epoch;
    bool beatCancelled() => beatEpoch != _epoch || isRemoved;
    _spitEmbers(telegraph, beatCancelled);
    final headSlot = track.slotAt(0);
    overlayParent
      ..add(
        ChargeGather(
          centre: bossHand,
          duration: telegraph,
          isCancelled: beatCancelled,
        ),
      )
      ..add(
        IncomingWagon(
          ground: Vector2(headSlot.x, headSlot.y),
          telegraph: telegraph,
          isCancelled: beatCancelled,
        ),
      );
    await overlayParent.add(
      SlotHighlight(
        position: Vector2(
          track.slotAt(0).x,
          track.slotAt(0).y - slotTelegraphHeightAboveGround,
        ),
        remaining: telegraph,
        color: inserirNoTelegraphColor,
      ),
    );
    board.activeLine = 1;
    await _wait(telegraph);

    boss.playState(BossState.chainThrow);
    board.activeLine = 2;

    final endIndex = track.slots.length - 1;
    final playerIndexBefore = player.currentSlotIndex;
    // Only a player actually standing on the rail is carried by it; one in
    // the air when the shove lands is not touched.
    final playerOnRail = player.isOnGround;
    final playerWasOnEnd = playerOnRail &&
        playerIndexBefore == endIndex &&
        (track.slotAt(endIndex).vagao?.isSolid ?? false);

    final movedTo = boss.insertAtHead();
    board
      ..activeLine = 3
      ..write('cabeca', 'novo')
      ..write('tamanho', _nodeCount);

    // Módulo 16 — the impact. The shove runs down the train as a wave (each
    // cart's art kicks away from the boss a little after the one before),
    // the screen freezes for a beat and punches in, and the player is
    // *thrown* along a real arc instead of slid along a line.
    audio.trainShove();
    final head = track.slotAt(0);
    spawnDust(Vector2(head.x, head.y));
    _shuntWave();
    // The blow itself, where the dock's chains meet the head cart: a ring
    // running down the rail and sparks thrown the way the train is shoved.
    final impact = Vector2(head.x + 40, head.y - 62);
    overlayParent
      ..add(
        Shockwave(
          centre: Vector2(head.x, head.y - 30),
          radius: 220,
          duration: 0.45,
          thickness: 8,
        ),
      )
      ..add(
        SparkSpray(
          origin: impact,
          angle: math.pi,
          spread: math.pi / 2.5,
          count: 22,
          maxSpeed: 680,
        ),
      )
      ..add(ImpactFlare(centre: Vector2(head.x + 20, head.y - 50)))
      ..add(
        ShoveStreaks(
          cars: [
            for (final slot in track.slots)
              if (slot.vagao != null)
                (Vector2(slot.x, slot.y), slot.index * shuntWaveStep),
          ],
        ),
      );
    // O vagão real do slot 0 assume no lugar do fantasma que acabou de
    // ser cravado, e a seta mostra o novo encadeamento.
    head.vagao?.flash();
    if (track.slots.length > 1 && track.slotAt(1).vagao != null) {
      final second = track.slotAt(1);
      overlayParent.add(
        PointerRelink(
          from: Vector2(head.x, _standingYFor(head)),
          to: Vector2(second.x, _standingYFor(second)),
        ),
      );
    }

    if (playerWasOnEnd) {
      // Their node is the one that fell off the end of the line.
      hud.showCaption('Fim da linha.');
      player.takeCombatDamage(inserirNoDamage, reason: 'InserirNo');
    } else if (playerOnRail) {
      final destination = movedTo[playerIndexBefore];
      if (destination != null) {
        final slot = track.slotAt(destination);
        hud.showOperation(
          'conteudo de slot[$playerIndexBefore] agora em slot[$destination]',
        );
        player.launchTo(Vector2(slot.x, _standingYFor(slot)));
      }
    }
    cinematics.pushImpact();

    // The punish window is opened by the combo once all its steps are
    // done (Módulo 16), so a double push does not open the guard between
    // its two shoves.
  }

  /// The visible half of the relabel: every cart's art jolts away from the
  /// boss, head first, so the push reads as travelling down the list.
  void _shuntWave() {
    final epoch = _epoch;
    for (final slot in track.slots) {
      final vagao = slot.vagao;
      if (vagao == null) {
        continue;
      }
      final delay = slot.index * shuntWaveStep;
      vagao.jolt(
        delay: delay,
        amplitude: shuntWaveAmplitude * (1 - slot.index * 0.06),
        direction: -1,
      );
      // Each cart kicks up dust and a few sparks off its coupling as the
      // wave reaches it, so the push is seen travelling down the list.
      void puff() {
        if (epoch != _epoch || vagao.isRemoved) return;
        spawnDust(Vector2(vagao.position.x, vagao.position.y));
        overlayParent.add(
          SparkSpray(
            origin: Vector2(vagao.position.x + 34, vagao.position.y - 62),
            angle: math.pi,
            count: 6,
            maxSpeed: 360,
            lifetime: 0.3,
          ),
        );
      }

      if (delay == 0) {
        puff();
      } else {
        add(TimerComponent(period: delay, removeOnFinish: true, onTick: puff));
      }
    }
  }

  /// The locomotive behind the boss chuffing steam while he whistles, one
  /// puff every [pushSteamInterval] for [duration].
  void _chuff(double duration) {
    final top = chimneyTop;
    if (top == null) {
      return;
    }
    final epoch = _epoch;
    final count = (duration / pushSteamInterval).floor();
    for (var i = 0; i < count; i++) {
      void emit() {
        if (epoch != _epoch) return;
        _spawnEffect(steamPuffBurst(top()));
      }

      if (i == 0) {
        emit();
      } else {
        add(TimerComponent(
          period: i * pushSteamInterval,
          removeOnFinish: true,
          onTick: emit,
        ));
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Projéteis de acompanhamento (não são ataques — ver boss_projectiles.dart)
  // ---------------------------------------------------------------------------

  /// Brasa da Locomotiva: durante o apito do InserirNo a chaminé cospe
  /// [brasasPorInsercao] brasas nos vagões perto da cabeça, todas pousando
  /// antes do empurrão. A primeira mira o vagão do player, se ele estiver
  /// ao alcance — quem fica acampado no slot 0 é quem paga.
  void _spitEmbers(double telegraph, bool Function() cancelled) {
    final top = chimneyTop;
    if (top == null) {
      return;
    }
    final targets = emberTargets(brasasPorInsercao(boss.phase));
    if (targets.isEmpty) {
      return;
    }
    final flight = math.min(brasaFlightTime, telegraph * 0.6);
    // A primeira sai depois de um respiro, para o alerta ser lido antes.
    final lead = math.min(brasaAlertLead, math.max(0.0, telegraph - flight - 0.1));
    final spread = math.max(0.0, telegraph - flight - lead - 0.08);
    final gap = targets.length > 1 ? spread / (targets.length - 1) : 0.0;
    for (var i = 0; i < targets.length; i++) {
      final slot = targets[i];
      final delay = lead + i * gap;
      // O alerta nasce já, no começo do apito, e esquenta até o impacto:
      // o player vê todos os pontos de queda de uma vez.
      final marked = slot.vagao;
      if (marked != null) {
        overlayParent.add(
          BrasaWarning(
            vagao: marked,
            at: Vector2(
              marked.position.x + marked.landingOffset.x,
              _standingYFor(slot),
            ),
            leadTime: delay + flight,
            isCancelled: cancelled,
          ),
        );
      }
      void launch() {
        if (cancelled()) return;
        final vagao = slot.vagao;
        if (vagao == null || !vagao.isSolid) return;
        final from = top();
        final land = Vector2(
          vagao.position.x + vagao.landingOffset.x,
          _standingYFor(slot),
        );
        // A chaminé tossindo a brasa: vapor, clarão e fagulhas para cima.
        _spawnEffect(steamPuffBurst(from));
        overlayParent
          ..add(ImpactFlare(centre: from))
          ..add(
            SparkSpray(
              origin: from,
              angle: -math.pi / 2,
              spread: math.pi / 2.2,
              count: 14,
              maxSpeed: 560,
              lifetime: 0.4,
              color: const Color(0xFFFF7A2A),
            ),
          );
        overlayParent.add(
          BrasaShot(
            from: from,
            to: land,
            flightTime: flight,
            isCancelled: cancelled,
            onLand: (at) => _emberLanded(vagao, at, cancelled),
          ),
        );
      }

      if (delay <= 0) {
        launch();
      } else {
        add(TimerComponent(period: delay, removeOnFinish: true, onTick: launch));
      }
    }
  }

  /// Os slots que recebem brasa: até [count] vagões firmes entre os
  /// [brasaAlcanceSlots] primeiros, o do player primeiro.
  List<Slot> emberTargets(int count) {
    final pool = [
      for (final slot in track.slots.take(brasaAlcanceSlots))
        if (slot.vagao != null &&
            slot.vagao!.isSolid &&
            slot.vagao!.state == VagaoState.idle)
          slot,
    ]..shuffle(_random);
    final playerSlot = pool.indexWhere(
      (s) => s.index == player.currentSlotIndex,
    );
    if (playerSlot > 0) {
      pool.insert(0, pool.removeAt(playerSlot));
    }
    return pool.take(count).toList();
  }

  void _emberLanded(Vagao vagao, Vector2 at, bool Function() cancelled) {
    if (cancelled() || vagao.isRemoved || !vagao.isSolid) {
      return;
    }
    audio.emberLand();
    cinematics.emberImpact(at: at);
    vagao.jolt(delay: 0, amplitude: 6, direction: 1);
    overlayParent
      ..add(
        SparkSpray(
          origin: at,
          angle: -math.pi / 2,
          spread: math.pi * 0.9,
          count: 22,
          maxSpeed: 520,
          lifetime: 0.45,
          color: const Color(0xFFFF6A28),
        ),
      )
      ..add(ImpactFlare(centre: at - Vector2(0, 20)))
      ..add(
        BrasaScorch(
          vagao: vagao,
          at: at,
          player: player,
          duration: brasaBurnTime,
          isCancelled: cancelled,
          onTouch: () {
            if (player.takeCombatDamage(brasaDamage, reason: 'Brasa')) {
              hud.showCaption('Brasa no vagão!');
            }
          },
        ),
      );
  }

  /// Ponteiro Solto: o elo que acabou de arrebentar sai girando pelo
  /// trilho, para longe do boss, e volta para a mão dele.
  void _throwLoosePointer(Slot slot, Vagao vagao) {
    final epoch = _epoch;
    final hand = bossHand;
    final start = Vector2(
      vagao.position.x + vagao.landingOffset.x,
      slot.y - removerNoReticleHeight - 28,
    );
    final direction = hand.x >= start.x ? -1.0 : 1.0;
    final slotSpacing = track.slots.length > 1
        ? (track.slotAt(1).x - track.slotAt(0).x).abs()
        : 140.0;
    // O ápice fica sobre o trilho, onde a espada alcança: no máximo um
    // quarto de vaga além da ponta. Quebrado na cauda, ele quase não vai —
    // e a volta, que persegue o player, atravessa a lista inteira.
    final farEnd = direction < 0
        ? track.slots.map((s) => s.x).reduce(math.min)
        : track.slots.map((s) => s.x).reduce(math.max);
    final room = (farEnd - start.x).abs() + slotSpacing * 0.25;
    final reach = math.max(
      slotSpacing * 0.5,
      math.min(slotSpacing * ponteiroSoltoAlcanceSlots(boss.phase), room),
    );

    overlayParent.add(
      PonteiroSolto(
        start: start,
        direction: direction,
        speed: ponteiroSoltoSpeed(boss.phase),
        reach: reach,
        flightY: chestHeightAt,
        returnTo: () => bossHand,
        player: player,
        isCancelled: () => epoch != _epoch || isRemoved || _finished,
        onHitPlayer: (at) {
          if (player.takeCombatDamage(ponteiroSoltoDamage,
              reason: 'Ponteiro Solto')) {
            hud.showCaption('Ponteiro solto!');
            overlayParent.add(
              SparkSpray(origin: at, angle: -math.pi / 2, count: 10),
            );
          }
        },
        onDeflected: (at) {
          audio.deflect();
          cinematics.pointerDeflect(
            direction: Vector2(bossHand.x >= at.x ? 1 : -1, -0.2),
          );
          hud.showOperation('ponteiro rebatido -> volta para o boss');
          overlayParent
            ..add(
              SparkSpray(
                origin: at,
                angle: hand.x >= at.x ? 0 : math.pi,
                spread: math.pi / 2,
                count: 12,
                color: const Color(0xFF9FC4FF),
                coreColor: const Color(0xFFEAF2FF),
              ),
            )
            ..add(
              Shockwave(
                centre: at,
                radius: 70,
                squash: 1,
                duration: 0.25,
                color: const Color(0xFFBFE0FF),
              ),
            );
        },
        onReturnDeflected: _deflectedPointerHitsBoss,
        onCaught: (at) {
          overlayParent.add(
            SparkSpray(origin: at, angle: -math.pi / 2, count: 6, lifetime: 0.25),
          );
        },
      ),
    );
  }

  /// Altura do peito de quem está de pé no trilho em [x], interpolada entre
  /// os dois slots vizinhos — o trilho é um ziguezague, e o elo solto o
  /// percorre na altura em que acerta quem estiver lá.
  double chestHeightAt(double x) {
    const chest = 58.0;
    final slots = [...track.slots]..sort((a, b) => a.x.compareTo(b.x));
    if (x <= slots.first.x) return _standingYFor(slots.first) - chest;
    if (x >= slots.last.x) return _standingYFor(slots.last) - chest;
    for (var i = 0; i < slots.length - 1; i++) {
      final a = slots[i];
      final b = slots[i + 1];
      if (x <= b.x) {
        final t = (x - a.x) / (b.x - a.x);
        final ya = _standingYFor(a);
        final yb = _standingYFor(b);
        return ya + (yb - ya) * t - chest;
      }
    }
    return _standingYFor(slots.last) - chest;
  }

  /// O elo rebatido volta no boss: dano só dentro da janela `exposed`, pelo
  /// mesmo `takeDamage` da espada; fora dela, ricocheteia na guarda.
  void _deflectedPointerHitsBoss(Vector2 at) {
    if (boss.takeDamage(ponteiroRebatidoDamage)) {
      boss.hitReact();
      _spawnFlash(CombatFlash.hit(at));
      _spawnEffect(impactStarBurst(at));
      audio.bossHit();
      shakeCamera();
      hud.showOperation('ponteiro rebatido acertou o boss');
      return;
    }
    _spawnEffect(chainShatterBurst(at));
    audio.deflect();
  }

  // ---------------------------------------------------------------------------
  // Player attacks
  // ---------------------------------------------------------------------------

  /// Resolves one player attack: the boss takes damage **only** inside his
  /// exposed window, and is invulnerable outside it.
  ///
  /// Módulo 15: called when the sword's live hitbox touches the boss (see
  /// `Player.onSwordContact`), no longer straight from the `J` key. The
  /// swing animation belongs to the player's `AttackController`.
  ///
  /// With the orphan node and the cycle window gone, this is the whole
  /// rule set — the two special cases that used to sit in front of it went
  /// with the attacks that created them.
  AttackOutcome resolvePlayerAttack() {
    // The way the blow travels: from the player towards the boss.
    final blowSign = boss.position.x >= player.position.x ? 1.0 : -1.0;
    // Golpe 2 do combo é o finalizador, como na Árvore.
    final heavy = player.attack.swing == SwordSwing.second;
    final damage = (heavy ? bossFinisherDamage : bossSwingDamage) +
        PlayerCombatBonuses.instance.bonusDamage;
    if (boss.takeDamage(damage)) {
      boss.hitReact();
      final at = Vector2(boss.position.x, boss.visibleFootY - 80);
      _spawnFlash(CombatFlash.hit(at));
      overlayParent.add(SlashMark(centre: at, direction: blowSign, heavy: heavy));
      _spawnEffect(impactStarBurst(at));
      // Sparks off the boiler-hot coat, thrown on through him; a ring at
      // the point of impact; steam bursting from the boiler at his back.
      overlayParent
        ..add(
          SparkSpray(
            origin: at,
            angle: blowSign > 0 ? -0.5 : math.pi + 0.5,
            spread: math.pi / 2,
            count: 18,
          ),
        )
        ..add(
          Shockwave(
            centre: at,
            radius: 70,
            squash: 1,
            duration: 0.25,
            thickness: 4,
          ),
        );
      _spawnEffect(
        steamPuffBurst(Vector2(boss.position.x + blowSign * 40, at.y + 30)),
      );
      audio.bossHit();
      shakeCamera();
      if (!boss.isDefeated && !boss.isTransitioning) {
        cinematics.bossHit(direction: Vector2(blowSign, -0.25), heavy: heavy);
      }
      return lastOutcome = AttackOutcome.hit;
    }

    _spawnFlash(CombatFlash.miss(player.position));
    // Deflected: a few cold sparks bounce back off his guard.
    overlayParent.add(
      SparkSpray(
        origin: Vector2(
          player.position.x + blowSign * 40,
          player.position.y - 60,
        ),
        angle: blowSign > 0 ? math.pi + 0.4 : -0.4,
        spread: math.pi / 3,
        count: 7,
        maxSpeed: 340,
        lifetime: 0.3,
        color: const Color(0xFF9FC4FF),
        coreColor: const Color(0xFFEAF2FF),
      ),
    );
    audio.deflect();
    hud.showOperation(
      boss.isTransitioning
          ? 'miss: boss invulnerável durante a troca de fase'
          : 'miss: boss invulnerável fora da janela exposed',
    );
    return lastOutcome = AttackOutcome.missInvulnerable;
  }

  /// Where the player's feet belong when standing on [slot]: the top
  /// surface of that slot's wagon, not the slot's ground point.
  ///
  /// Read from the wagon's own `platformHitbox` when there is one — the
  /// same geometry `Player.onCollision` snaps to — so a tween lands the
  /// player exactly where a jump would have, instead of sinking them into
  /// the cart by the collider's height. Falls back to the calibrated
  /// offset when the slot is empty (the push can aim at a slot whose
  /// wagon is still spawning).
  double _standingYFor(Slot slot) {
    final vagao = slot.vagao;
    if (vagao != null && vagao.isLoaded) {
      return vagao.platformHitbox.absoluteTopLeftPosition.y;
    }
    return slot.y + vagaoColliderOffsetY - vagaoColliderHeight;
  }

  void _spawnFlash(CombatFlash flash) {
    overlayParent.add(flash);
  }

  Future<void> _spawnEffect(Future<Component> effect) async {
    final component = await effect;
    if (isRemoved) {
      return;
    }
    await overlayParent.add(component);
  }

  /// O apito do InserirNo: som e onda saindo da boca do boss, que fica no
  /// lado do rosto voltado para o trilho (esquerda nesta arena).
  void _whistle() {
    final epoch = _epoch;
    audio.whistle();
    final facingSign = boss.facing == 'left' ? -1.0 : 1.0;
    final mouth = Vector2(
      boss.position.x + facingSign * boss.size.x * 0.22,
      boss.visibleFootY - boss.size.y * 0.62,
    );
    _spawnEffect(whistleRingBurst(mouth));
    // Segunda onda acompanhando o segundo toque do apito (0.52s no som).
    // Timer de jogo, não de relógio: respeita pausa e slow-motion.
    add(
      TimerComponent(
        period: 0.52,
        removeOnFinish: true,
        onTick: () {
          if (!_finished && epoch == _epoch) {
            _spawnEffect(whistleRingBurst(mouth));
          }
        },
      ),
    );
  }

  /// Ends the fight (either side won) so the scheduler stops.
  void finish() {
    _finished = true;
    _busy = false;
    _cancelRunningBeat();
    board.clear();
  }

  /// Restarts the rotation for a fresh fight.
  void restart() {
    _cancelRunningBeat();
    _finished = false;
    _busy = false;
    lastCombo = null;
    combos.clear();
    _nextAttackIn = firstAttackDelay;
    executed.clear();
    lastOutcome = null;
    board.clear();
  }

  /// Invalidates the beat in flight: its pending wait returns at once and
  /// throws [_AttackCancelled], so nothing after it touches the list.
  void _cancelRunningBeat() {
    _epoch++;
    for (final timer in children.whereType<TimerComponent>().toList()) {
      timer.removeFromParent();
    }
    releaseGameWaits();
  }

  /// Waits in **game time** (pauses with the game, follows slow-motion) and
  /// aborts the beat if the fight was restarted or ended meanwhile.
  Future<void> _wait(double seconds) async {
    final epoch = _epoch;
    await waitGameTime(seconds);
    if (epoch != _epoch || isRemoved) {
      throw const _AttackCancelled();
    }
  }

  /// Só em debug: em release, `print` vai para o logcat do Android de forma
  /// síncrona e pesa no frame em que o ataque acontece.
  void _log(String message) {
    if (!kDebugMode) return;
    developer.log(message, name: 'AttackDirector');
    // ignore: avoid_print
    print('[AttackDirector] $message');
  }
}

/// Thrown out of a wait when the beat it belongs to was cancelled.
class _AttackCancelled implements Exception {
  const _AttackCancelled();
}
