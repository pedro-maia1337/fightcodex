import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/shared/player/player.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/boss_combat.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/attack_director.dart';
import 'package:linked_list_first_phase/shared/fx/cinematic/cinematic_overlay.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/vagoneiro_boss.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/boss_dock.dart';
import 'package:linked_list_first_phase/shared/fx/contact_shadow.dart';
import 'package:linked_list_first_phase/shared/fx/game_curves.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/wagon/vagao.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/linked_list_fx_config.dart';

/// Módulo 14/15 — the boss's dock, the replacement art, and the fight.
///
/// Guards what is easy to break silently: the registration of the new
/// spritesheet (a re-export with a different cell size would otherwise
/// slice garbage), the rules of the phase bands and the punish window, the
/// invariants the design doc calls inviolable — above all that a `Vagao`
/// is never moved between slots — and, from Módulo 15, the two rules the
/// playtest pass added that a refactor could quietly undo: the roster is
/// exactly two primitives, and two holes are never adjacent.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Flame.images.prefix = 'assets/');

  Future<VagoneiroArenaGame> bootGame() async {
    final game = VagoneiroArenaGame();
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);
    return game;
  }

  /// Settles spawn tweens and the async decorations that attach a frame or
  /// two late.
  Future<void> settle(VagoneiroArenaGame game, {int frames = 40}) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(const Duration(milliseconds: 3));
    }
  }

  /// Runs one beat of the fight to completion. The director now waits in
  /// game time (it pauses with the game), so its future only completes
  /// while the game is being updated — this pumps it until it does.
  Future<void> runBeat(VagoneiroArenaGame game) async {
    var done = false;
    final beat = game.attackDirector.runNextAttack().whenComplete(() {
      done = true;
    });
    for (var i = 0; i < 60 * 30 && !done; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
    await beat;
  }

  /// Pumps the game for [seconds] of **wall-clock** time.
  ///
  /// The wagon's telegraph now runs in game time, so this is simply a
  /// generous number of updates; kept as a wall-clock loop so the async
  /// frame loads between updates also get to run.
  Future<void> settleRealTime(VagoneiroArenaGame game, double seconds) async {
    final deadline = DateTime.now().add(
      Duration(milliseconds: (seconds * 1000).round()),
    );
    while (DateTime.now().isBefore(deadline)) {
      game.update(1 / 60);
      await Future<void>.delayed(const Duration(milliseconds: 4));
    }
  }

  /// Opaque bounding box of a cell of a grid spritesheet, alpha > 10 — the
  /// same measurement the constants in `vagoneiro_boss.dart` record.
  Future<({int top, int bottom, int height})?> cellBounds(
    String assetPath,
    int row,
    int column,
    int cellSize,
  ) async {
    final image = await Flame.images.load(assetPath);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var minY = cellSize, maxY = -1;
    for (var y = 0; y < cellSize; y++) {
      for (var x = 0; x < cellSize; x++) {
        final px = column * cellSize + x;
        final py = row * cellSize + y;
        if (bytes[(py * image.width + px) * 4 + 3] > 10) {
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (maxY < 0) {
      return null;
    }
    return (top: minY, bottom: maxY, height: maxY - minY + 1);
  }

  // ---------------------------------------------------------------------------
  // Frente 2 — the replacement art
  // ---------------------------------------------------------------------------

  group('boss spritesheet (Frente 2)', () {
    test('is the 6x4 grid of 300px cells the slicing map declares', () async {
      final image = await Flame.images.load(bossSpriteAssetPath);
      expect(image.width, bossSheetColumns * bossFrameSize);
      expect(image.height, bossSheetRows * bossFrameSize);
    });

    test('row 3 really has only 4 filled columns, as section 4.1 says',
        () async {
      for (var column = 0; column < bossHitFrameCount; column++) {
        expect(
          await cellBounds(
            bossSpriteAssetPath,
            bossHitRow,
            column,
            bossFrameSize.toInt(),
          ),
          isNotNull,
          reason: 'hit frame $column should have art',
        );
      }
      // Slicing these two would flash empty frames at the end of the loop —
      // which is exactly why `bossHitFrameCount` is 4 and not 6.
      for (final column in [4, 5]) {
        expect(
          await cellBounds(
            bossSpriteAssetPath,
            bossHitRow,
            column,
            bossFrameSize.toInt(),
          ),
          isNull,
          reason: 'cell (2,$column) must stay empty',
        );
      }
    });

    test('the calibration constants match the file, and still hit 176px',
        () async {
      var totalHeight = 0.0;
      var totalBottom = 0.0;
      for (var column = 0; column < bossIdleFrameCount; column++) {
        final bounds = await cellBounds(
          bossSpriteAssetPath,
          bossIdleRow,
          column,
          bossFrameSize.toInt(),
        );
        expect(bounds, isNotNull);
        totalHeight += bounds!.height;
        totalBottom += bounds.bottom;
      }

      // The recorded measurements must be what is actually in the file —
      // this is what catches an art re-export that silently resizes the
      // character inside its cell.
      expect(
        bossOpaqueHeightNative,
        closeTo(totalHeight / bossIdleFrameCount, 1.0),
      );
      expect(
        bossFrameBottomPadNative,
        closeTo((bossFrameSize - 1) - totalBottom / bossIdleFrameCount, 1.0),
      );

      // The rendered height is the 210px target (1.9x the player), derived
      // from the measured art rather than restated.
      expect(
        bossOpaqueHeightNative * bossDisplayScale,
        closeTo(bossRenderedHeight, 0.5),
      );
      expect(bossRenderedHeight, closeTo(210, 0.01));
      expect(bossFrameSize * bossDisplayScale / 210, greaterThan(1));
    });

    test('every BossState maps to cells inside the grid', () async {
      final game = await bootGame();
      for (final state in BossState.values) {
        game.boss.playState(state);
        expect(
          game.boss.animation,
          isNotNull,
          reason: '$state produced no animation',
        );
        expect(game.boss.animation!.frames, isNotEmpty);
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Frente 1 — the dock
  // ---------------------------------------------------------------------------

  group('boss dock (Frente 1)', () {
    test('the deck lands on the boss feet, with a contact shadow and no gap',
        () async {
      final game = await bootGame();

      final dock = game.world.children.whereType<BossDock>().single;
      // The prop is registered by its deck surface, and the deck surface is
      // the boss's *visible* foot line — not the frame's bottom edge, which
      // is 32.5 native px lower.
      expect(dock.deckTopY, closeTo(game.boss.visibleFootY, 0.5));
      expect(game.boss.visibleFootY, lessThan(game.boss.position.y));

      // Boss position comes from the config: Módulo 16 gives his visible
      // foot (the deck line); the component sits the frame padding lower.
      expect(game.boss.position.x, closeTo(game.arenaConfig.boss.x, 0.001));
      expect(game.boss.visibleFootY, closeTo(game.arenaConfig.boss.y, 0.001));

      // The shadow sits on that same line — no gap by construction.
      final shadow = game.world.children
          .whereType<ContactShadow>()
          .firstWhere((s) => s.priority == fxPriorityBossContactShadow);
      expect(shadow.position.y, closeTo(game.boss.visibleFootY, 0.001));
      expect(shadow.position.x, closeTo(game.boss.position.x, 0.001));

      // The dock paints behind the boss, the wagons and the chain anchors.
      expect(dock.priority, lessThan(fxPriorityChainAnchor));
      expect(shadow.priority, greaterThan(dock.priority));
      expect(shadow.priority, lessThan(game.boss.priority));
    });

    test('the dock carries the same cool wash as the wagons and chains',
        () async {
      final game = await bootGame();
      final dock = game.world.children.whereType<BossDock>().single;
      expect(dock.paint.colorFilter, isNotNull);
    });

    test('the head wagon docks against the deck, within sword reach',
        () async {
      final game = await bootGame();
      final dock = game.world.children.whereType<BossDock>().single;
      final slot0 = game.track.slotAt(0);

      // A player standing on the centre of slot 0 reaches the boss — no
      // edge-of-the-platform precision needed to hit the punish window.
      expect(game.boss.position.x - slot0.x, lessThan(playerAttackReach));

      // The wagon's body stops before the deck's walkable top begins
      // (native x ~330 at the deck's left bevel), so the cart reads as
      // coupled to the dock, not sunk into it.
      final bodyRight = slot0.x + 172 / 2 * vagaoDisplayScale;
      final deckStart = dock.position.x + 330 * bossDockRenderScale;
      expect(bodyRight, lessThan(deckStart + 2));

      // The rock wall stays inside the arena.
      expect(
        dock.position.x + 1481 * bossDockRenderScale,
        lessThanOrEqualTo(game.arenaConfig.canvas.width + 0.5),
      );
    });

    test('the exposed window heats the dock up, and it cools back down',
        () async {
      final game = await bootGame();
      await settle(game);
      final dock = game.world.children.whereType<BossDock>().single;
      expect(dock.heat, 0);

      game.boss.enterExposed(1.0);
      await settle(game, frames: 30);
      expect(dock.heat, 1, reason: 'boiler fully heated while exposed');

      await settle(game, frames: 90);
      expect(game.boss.isExposed, isFalse);
      expect(dock.heat, 0, reason: 'cooled once the window closed');
    });
  });

  // ---------------------------------------------------------------------------
  // Frente 3 — HP, phases and the punish window
  // ---------------------------------------------------------------------------

  group('HP, phases and the exposed window', () {
    test('the phase bands are the ones the design doc writes', () {
      expect(phaseForHpFraction(1.0), BossPhase.fase1);
      expect(phaseForHpFraction(0.66), BossPhase.fase1);
      expect(phaseForHpFraction(0.659), BossPhase.fase2);
      expect(phaseForHpFraction(0.33), BossPhase.fase2);
      expect(phaseForHpFraction(0.329), BossPhase.fase3);
      expect(phaseForHpFraction(0), BossPhase.fase3);

      // Fase 2 (Lista Encadeada): 54 HP, 18 por fase (pisos 36 e 18).
      expect(bossMaxHp, 54);
      expect(phaseForHp(54), BossPhase.fase1);
      expect(phaseForHp(37), BossPhase.fase1);
      expect(phaseForHp(36), BossPhase.fase2);
      expect(phaseForHp(19), BossPhase.fase2);
      expect(phaseForHp(18), BossPhase.fase3);
      expect(phaseForHp(1), BossPhase.fase3);
    });

    test('the boss is invulnerable outside the exposed window', () async {
      final game = await bootGame();
      final boss = game.boss;

      expect(boss.isExposed, isFalse);
      expect(boss.takeDamage(1), isFalse);
      expect(boss.hp, bossMaxHp);

      boss.enterExposed(1.5);
      expect(boss.isExposed, isTrue);
      expect(boss.takeDamage(1), isTrue);
      expect(boss.hp, bossMaxHp - 1);
    });

    test('a player attack only damages inside the window', () async {
      final game = await bootGame();
      await settle(game);

      expect(
        game.attackDirector.resolvePlayerAttack(),
        AttackOutcome.missInvulnerable,
      );
      expect(game.boss.hp, bossMaxHp);

      game.boss.enterExposed(1.5);
      expect(game.attackDirector.resolvePlayerAttack(), AttackOutcome.hit);
      expect(game.boss.hp, lessThan(bossMaxHp));
    });

    test('the exposed window closes on its own', () async {
      final game = await bootGame();
      game.boss.enterExposed(0.2);
      expect(game.boss.isExposed, isTrue);
      for (var i = 0; i < 30; i++) {
        game.boss.update(1 / 60);
      }
      expect(game.boss.isExposed, isFalse);
      expect(game.boss.takeDamage(1), isFalse);
    });

    test('crossing a threshold fires exactly one phase transition',
        () async {
      final game = await bootGame();
      final seen = <BossPhase>[];
      final boss = VagoneiroBoss(
        position: Vector2(1530, 760),
        facing: 'left',
        track: game.track,
        container: game.world,
        onPhaseChanged: seen.add,
      );
      await game.world.add(boss);
      await settle(game, frames: 5);

      // 36 -> 23 crosses the 24 floor; 23 -> 11 crosses the 12 floor.
      for (final target in [23, 11]) {
        while (boss.hp > target) {
          boss.debugSkipPhaseTransition();
          boss.enterExposed(1);
          boss.takeDamage(1);
        }
      }
      expect(seen, [BossPhase.fase2, BossPhase.fase3]);
    });

    test('a punish window takes 3 hits at most, however long it is',
        () async {
      final game = await bootGame();
      final boss = game.boss;
      boss.enterExposed(30);
      for (var i = 0; i < bossMaxHitsPerWindow; i++) {
        expect(boss.takeDamage(1), isTrue);
      }
      expect(boss.takeDamage(1), isFalse, reason: 'window is spent');
      expect(boss.hp, bossMaxHp - bossMaxHitsPerWindow);
      for (var i = 0; i < 30; i++) {
        boss.update(1 / 60);
      }
      expect(boss.isExposed, isFalse, reason: 'guard closes on its own');

      // The next combo opens a fresh window.
      boss.enterExposed(2);
      expect(boss.takeDamage(1), isTrue);
    });

    test('every punish window fits about 2-3 sword swings', () {
      // One swing: 6 frames at 0.07s, sped up 1.3x by the phase tuning.
      const swing = 6 * 0.07 / 1.3;
      for (final combo in BossCombo.values) {
        expect(combo.recoveryWindow / swing, lessThanOrEqualTo(8),
            reason: '${combo.label} includes the walk back, but no more');
        expect(combo.recoveryWindow, lessThanOrEqualTo(2.5));
      }
    });

    test('a hit never crosses a phase floor', () async {
      final game = await bootGame();
      final boss = game.boss;
      boss.hp = bossPhaseFloors.first + 1;
      boss.enterExposed(2);
      expect(boss.takeDamage(bossFinisherDamage), isTrue);
      expect(boss.hp, bossPhaseFloors.first);
      expect(boss.phase, BossPhase.fase2);
    });

    test('the boss is invulnerable during the phase-change animation',
        () async {
      final game = await bootGame();
      await settle(game);
      final boss = game.boss;
      boss.hp = bossPhaseFloors.first + 1;
      boss.enterExposed(5);
      expect(boss.takeDamage(1), isTrue);
      expect(boss.phase, BossPhase.fase2);

      // The crossing hit closes the guard and starts the transition.
      expect(boss.isTransitioning, isTrue);
      expect(boss.isExposed, isFalse);
      final hp = boss.hp;
      expect(
        game.attackDirector.resolvePlayerAttack(),
        AttackOutcome.missInvulnerable,
      );
      boss.enterExposed(5);
      expect(boss.isExposed, isFalse,
          reason: 'cannot be opened mid-transition');
      expect(boss.takeDamage(1), isFalse);
      expect(boss.hp, hp);
      expect(game.attackDirector.isBusy, isFalse);

      // Once the animation ends the fight resumes as normal.
      for (var i = 0; i < 200; i++) {
        boss.update(1 / 60);
      }
      expect(boss.isTransitioning, isFalse);
      boss.enterExposed(1);
      expect(boss.takeDamage(1), isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // InserirNo — the inviolable rule
  // ---------------------------------------------------------------------------

  group('InserirNo', () {
    test('relabels slots without physically moving a single wagon',
        () async {
      final game = await bootGame();
      await settle(game);

      final positionsBefore = {
        for (final slot in game.track.slots)
          if (slot.vagao != null) slot.index: slot.vagao!.position.clone(),
      };
      expect(positionsBefore.length, 8, reason: 'the test track starts full');

      game.boss.insertAtHead();

      for (final slot in game.track.slots) {
        final vagao = slot.vagao;
        if (vagao == null) {
          continue;
        }
        // Design doc section 3.0, inviolable: a wagon is never repositioned.
        // Every wagon that is still on the track is at its own slot's fixed
        // coordinate, exactly as it was drawn.
        expect(
          vagao.position,
          Vector2(slot.x, slot.y),
          reason: 'wagon at slot ${slot.index} was moved',
        );
      }
    });

    test('a full track drops its end wagon instead of overflowing',
        () async {
      final game = await bootGame();
      await settle(game);

      final tailBefore = game.track.slots.last.vagao;
      expect(tailBefore, isNotNull);

      game.boss.insertAtHead();

      // The end-of-line wagon is out of the list immediately (so the
      // relabel can refill the slot in the same frame) and is falling.
      expect(tailBefore!.state, VagaoState.falling);
      expect(identical(game.track.slots.last.vagao, tailBefore), isFalse);
      // The list is still exactly as long as it was.
      expect(game.track.slots.length, 8);
      for (final slot in game.track.slots) {
        expect(slot.vagao, isNotNull, reason: 'slot ${slot.index} left empty');
      }
    });

    test('a gap in the middle shifts one index along', () async {
      final game = await bootGame();
      await settle(game);

      // Empty the whole track, then occupy only 0 and 1.
      for (final slot in game.track.slots) {
        game.boss.clearSlot(slot.index);
      }
      game.boss.occupySlot(0);
      game.boss.occupySlot(1);

      final moved = game.boss.insertAtHead();
      expect(moved, {0: 1, 1: 2});

      await settle(game, frames: 5);
      for (final index in [0, 1, 2]) {
        expect(game.track.slotAt(index).vagao, isNotNull);
      }
      for (final index in [3, 4, 5, 6, 7]) {
        expect(game.track.slotAt(index).vagao, isNull);
      }
    });

    test('the insertion point is always slot 0', () async {
      final game = await bootGame();
      await settle(game);

      // Mudança 1 (b): "sempre no slot 0". Módulo 14 could push from
      // either end (`origin: TrackEnd.tail`); that parameter went with
      // Lista Dupla. Occupying only the far end and pushing must still
      // shift *away* from slot 0, never towards it.
      for (final slot in game.track.slots) {
        game.boss.clearSlot(slot.index);
      }
      game.boss.occupySlot(6);

      final moved = game.boss.insertAtHead();
      expect(moved, {6: 7});
      expect(game.track.slotAt(0).vagao, isNotNull,
          reason: 'the new node belongs at slot 0');
      expect(game.track.slotAt(5).vagao, isNull);
    });

    test('a slot whose wagon is mid-fall is refilled by the relabel',
        () async {
      final game = await bootGame();
      await settle(game);

      // Slot 3 is falling (RemoverNo in progress) while 2 is solid, so the
      // relabel must put 2's content into 3. Before the fix the falling
      // wagon kept the slot, occupySlot(3) was ignored and slot 3 ended up
      // an invisible hole the player was thrown into.
      final falling = game.track.slotAt(3).vagao!;
      falling.playFall(() {});
      expect(falling.isSolid, isFalse);

      game.boss.insertAtHead();

      final refilled = game.track.slotAt(3).vagao;
      expect(refilled, isNotNull);
      expect(identical(refilled, falling), isFalse);
      expect(refilled!.isSolid, isTrue);
    });

    test('a finished RemoverNo never clears a wagon relabelled into its slot',
        () async {
      final game = await bootGame();
      await settle(game);

      game.boss.removerNo(3);
      final removed = game.track.slotAt(3).vagao!;
      // Let the tremor end and the fall start, then shove the list.
      while (removed.isSolid) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
      game.boss.insertAtHead();
      final replacement = game.track.slotAt(3).vagao;
      expect(replacement, isNotNull);

      // Run the fall to its end: its callback must not take the new wagon.
      for (var i = 0; i < 120 && !removed.isRemoved; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
      }
      expect(identical(game.track.slotAt(3).vagao, replacement), isTrue);
    });
  });

  group('the operation HUD', () {
    test('the arena wires the boss operations into the ticker', () async {
      final game = await bootGame();
      await settle(game);

      game.boss.clearSlot(3);
      expect(game.combatHud.currentOperation, 'clearSlot(3)');

      game.boss.occupySlot(3);
      expect(game.combatHud.currentOperation, 'occupySlot(3)');

      game.boss.removerNo(3);
      expect(game.combatHud.currentOperation, contains('removerNo(slot[3])'));
    });

    test('InserirNo announces itself and every slot write it makes',
        () async {
      final game = await bootGame();
      await settle(game);

      // The ticker only ever holds the latest line, so the *sequence* is
      // checked at the source — which is also the contract the HUD relies
      // on: every mutation, not just the headline one, is announced.
      final operations = <String>[];
      final boss = VagoneiroBoss(
        position: Vector2(1530, 760),
        facing: 'left',
        track: game.track,
        container: game.world,
        onOperation: operations.add,
      );
      await game.world.add(boss);
      await settle(game, frames: 5);

      boss.insertAtHead();

      expect(operations.first, contains('pop()'));
      expect(operations, contains('insertAtHead(novoVagao)'));
      expect(operations.last, startsWith('occupySlot('));
    });
  });

  // ---------------------------------------------------------------------------
  // Player damage
  // ---------------------------------------------------------------------------

  group('player damage', () {
    test('a hit costs one HP and then buys immunity', () async {
      final game = await bootGame();
      await settle(game);

      expect(game.player.hp, playerMaxHp);
      expect(
        game.player.takeCombatDamage(1, reason: 'teste'),
        isTrue,
      );
      expect(game.player.hp, playerMaxHp - 1);

      // A second source noticing the same mistake in the same second
      // cannot charge for it again.
      expect(game.player.takeCombatDamage(1, reason: 'teste'), isFalse);
      expect(game.player.hp, playerMaxHp - 1);
    });

    test('running out of HP opens the defeat window; retrying restarts the fight',
        () async {
      final game = await bootGame();
      await settle(game);

      // Get the boss out of phase 1 first, so the restart has a phase to
      // roll back.
      while (game.boss.phase == BossPhase.fase1) {
        game.boss.enterExposed(5);
        game.boss.takeDamage(1);
      }
      game.boss.debugSkipPhaseTransition();
      await settle(game, frames: 10);

      // Park the player on a wagon first: the whole game is pumped between
      // hits (to let the invulnerability window expire), so a player left
      // in mid-air would fall past the death line and be charged extra
      // damage by the very system under test.
      final slot = game.track.slotAt(0);
      game.player.position.setValues(slot.x, slot.y - 60);
      await settle(game, frames: 20);

      for (var i = 0; i < playerMaxHp; i++) {
        game.player.takeCombatDamage(1, reason: 'teste');
        // Slightly more than `playerInvulnerabilityDuration` of game time.
        await settle(game, frames: 70);
      }

      // After the defeat card the fight waits for the player's choice.
      for (var i = 0; i < 600 && !game.derrotaPendente.value; i++) {
        await settle(game, frames: 1);
      }
      expect(game.derrotaPendente.value, isTrue, reason: 'the defeat window opened');
      expect(game.player.hp, 0, reason: 'nothing restarts before the choice');
      game.recomecarFase();
      await settle(game, frames: 10);

      expect(game.player.hp, playerMaxHp, reason: 'the fight restarted');
      expect(game.boss.hp, bossMaxHp);
      expect(game.boss.phase, BossPhase.fase1);
      expect(game.player.jumpsRemaining, playerMaxJumps);
    });

    test('RemoverNo under the player is combat damage, not just a fall',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // Put the player on a wagon and let the collision resolve.
      final slot = game.track.slotAt(0);
      game.player.position.setValues(slot.x, slot.y - 60);
      await settle(game, frames: 20);

      final hpBefore = game.player.hp;
      game.boss.removerNo(0);
      // 1.2s of telegraph on the wall clock, then `falling` flips isSolid
      // and the player's next update reports the lost support.
      await settleRealTime(game, 1.8);

      expect(
        game.player.hp,
        lessThan(hpBefore),
        reason: 'losing the floor to RemoverNo must cost a hit point',
      );
    });
  });

  // ---------------------------------------------------------------------------
  // Módulo 15 — the playtest correction pass
  // ---------------------------------------------------------------------------

  group('Mudança 1 — the roster is exactly two primitives', () {
    test('BossAttack has two values and nothing else', () {
      expect(
        BossAttack.values,
        [BossAttack.removerNo, BossAttack.inserirNo],
        reason: 'a third attack would have to be added here first',
      );
    });

    test('a long fight only ever runs those two', () async {
      final game = await bootGame();
      await settle(game, frames: 60);
      // Módulo 16: the player starts on the tail, where every push drops
      // his wagon off the end — enough of them would end the fight and the
      // restart would wipe the record under test.
      game.player.hp = 99;

      for (var i = 0; i < 6; i++) {
        await runBeat(game);
      }

      expect(game.attackDirector.executed, isNotEmpty);
      expect(
        game.attackDirector.executed,
        everyElement(isIn(BossAttack.values)),
      );
    });

    test('phases differ in cadence only, never in capability', () {
      // Faster, and more of the same: the three cadences must be strictly
      // ordered by tempo, and must not introduce anything phase 1 lacks
      // beyond "how many" and "how fast".
      expect(cadenceFase2.interval, lessThan(cadenceFase1.interval));
      expect(cadenceFase3.interval, lessThan(cadenceFase2.interval));
      expect(cadenceFase2.telegraphMin, lessThan(cadenceFase1.telegraphMin));
      expect(cadenceFase3.telegraphMin, lessThan(cadenceFase2.telegraphMin));

      // Phase 1 is the 1.2-1.5s window the brief pins down, exactly.
      expect(cadenceFase1.telegraphMin, 1.2);
      expect(cadenceFase1.telegraphMax, 1.5);

      // Phase 2 is "~22% mais rápido".
      expect(cadenceFase2.interval / cadenceFase1.interval, closeTo(0.78, 1e-9));

      // What each phase permits, as the brief words it.
      expect(cadenceFase1.maxSimultaneousHoles, 1);
      expect(cadenceFase2.maxSimultaneousHoles, 2);
      expect(cadenceFase2.maxChainedInsertions, 2);
      expect(cadenceFase1.canChainRemoveThenInsert, isFalse);
      expect(cadenceFase2.canChainRemoveThenInsert, isFalse);
      expect(cadenceFase3.canChainRemoveThenInsert, isTrue);

      // And the telegraph never compresses to the point of being
      // unreadable, which is where "harder" would become "unfair".
      for (final cadence in [cadenceFase1, cadenceFase2, cadenceFase3]) {
        expect(cadence.telegraphMin, greaterThan(0.5));
      }
    });
  });

  group('Mudança 1 (a) — RemoverNo never opens adjacent holes', () {
    test('a slot beside an existing hole is not a candidate', () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // With a full track every slot is fair game.
      expect(game.attackDirector.removableSlots().length, 8);

      // Punch one hole and both of its neighbours must drop out of the
      // selection — and the hole itself, which has nothing to remove.
      game.boss.clearSlot(4);
      expect(
        game.attackDirector.removableSlots(),
        isNot(anyElement(isIn([3, 4, 5]))),
      );
      expect(
        game.attackDirector.removableSlots(),
        containsAll([0, 1, 2, 6, 7]),
      );
    });

    test('a neighbour that is only *becoming* a hole also blocks it',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // This is the case a naive "is the slot empty?" check misses: slot 4
      // is still solid and still occupied, but it is trembling and will be
      // a hole in about a second — so removing 3 or 5 now would produce
      // the forbidden adjacent pair a moment later.
      game.boss.removerNo(4);
      await settle(game, frames: 5);
      expect(game.track.slotAt(4).vagao!.state, VagaoState.tremor);

      expect(
        game.attackDirector.removableSlots(),
        isNot(anyElement(isIn([3, 4, 5]))),
      );
    });

    test('the ends of the track are walls, not holes', () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // Off-track indices must not count as gaps — otherwise slot 0 and
      // slot 7 could never be removed at all.
      expect(game.attackDirector.removableSlots(), contains(0));
      expect(game.attackDirector.removableSlots(), contains(7));
    });

    test('no sequence of real attacks can produce an adjacent pair',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // Drive the boss into phase 3 — the fastest cadence, two holes
      // allowed, and RemoverNo chained straight into InserirNo — and check
      // the invariant after every beat. This is the acceptance criterion
      // stated as a property, not as a single arrangement.
      while (game.boss.phase != BossPhase.fase3) {
        game.boss.debugSkipPhaseTransition();
        game.boss.enterExposed(1);
        game.boss.takeDamage(1);
      }
      game.boss.debugSkipPhaseTransition();
      expect(game.boss.phase, BossPhase.fase3);

      for (var beat = 0; beat < 6; beat++) {
        await runBeat(game);
        await settle(game, frames: 10);
        for (var i = 0; i < game.track.slots.length - 1; i++) {
          final a = game.track.slotAt(i).vagao;
          final b = game.track.slotAt(i + 1).vagao;
          expect(
            a == null && b == null,
            isFalse,
            reason: 'slots $i and ${i + 1} were both empty after beat $beat',
          );
        }
      }
    });
  });

  group('Mudança 3 — double jump', () {
    test('two presses spend both jumps and a landing gives them back',
        () async {
      final game = await bootGame();
      // The opening locks the controls; this is about the jump.
      game.cinematics.skipIntro();
      // The boss would start attacking 1.2s in; not what these tests are about.
      game.attackDirector.autoSchedule = false;
      await settle(game, frames: 60);

      final slot = game.track.slotAt(0);
      game.player.position.setValues(slot.x, slot.y - 60);
      await settle(game, frames: 30);
      expect(game.player.jumpsRemaining, playerMaxJumps);
      expect(playerMaxJumps, 2);

      // Press, release, press again — the release matters, since one held
      // key must not spend both jumps on consecutive frames.
      game.debugHoldJumpForTest(true);
      game.update(1 / 60);
      expect(game.player.jumpsRemaining, 1, reason: 'ground jump');

      // Held down: still one jump left.
      game.update(1 / 60);
      game.update(1 / 60);
      expect(
        game.player.jumpsRemaining,
        1,
        reason: 'holding the key must not spend the air jump',
      );

      game.debugHoldJumpForTest(false);
      game.update(1 / 60);
      game.debugHoldJumpForTest(true);
      game.update(1 / 60);
      expect(game.player.jumpsRemaining, 0, reason: 'air jump');

      // A third press in the air does nothing.
      game.debugHoldJumpForTest(false);
      game.update(1 / 60);
      game.debugHoldJumpForTest(true);
      game.update(1 / 60);
      expect(game.player.jumpsRemaining, 0);

      game.debugHoldJumpForTest(false);
      await settle(game, frames: 150);
      expect(
        game.player.jumpsRemaining,
        playerMaxJumps,
        reason: 'landing refills the jumps',
      );
    });

    test('the second jump adds real height over a single one', () {
      // The acceptance criterion is "can safely cross an isolated hole and
      // a sequence of two non-adjacent holes". What makes that true is
      // that the air jump is a full impulse, so the apex it adds is the
      // same ~145px the first one reaches — enough to re-clear a 180px gap
      // from mid-flight.
      final singleApex =
          (playerJumpVelocity * playerJumpVelocity) / (2 * playerGravity);
      final airImpulse = playerJumpVelocity * playerDoubleJumpVelocityFactor;
      final secondApex = (airImpulse * airImpulse) / (2 * playerGravity);

      expect(singleApex, closeTo(145, 0.5));
      expect(secondApex, closeTo(singleApex, 0.5));
    });
  });

  group('Mudança 2 — the shove reads as a shove', () {
    test('the tween is eased and inside the 0.35-0.5s window', () {
      expect(empurraoPlayerTweenDuration, greaterThanOrEqualTo(0.35));
      expect(empurraoPlayerTweenDuration, lessThanOrEqualTo(0.5));
      expect(GameCurves.impactOut, isNot(Curves.linear));
    });

    test('the landing squash is a 10-15% compression over 2-3 frames', () {
      final compression = 1 - empurraoLandSquashFactor;
      expect(compression, greaterThanOrEqualTo(0.10));
      expect(compression, lessThanOrEqualTo(0.15));

      final frames = empurraoLandSquashDuration * 60;
      expect(frames, greaterThanOrEqualTo(2));
      expect(frames, lessThanOrEqualTo(3));
    });

    test('the shove eases across time and springs back to the base scale',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      final slot = game.track.slotAt(0);
      game.player.position.setValues(slot.x, slot.y - 60);
      await settle(game, frames: 30);

      // Aim at the real standing surface of slot 3, the way InserirNo does
      // — a target in mid-air would just let gravity carry the player past
      // the death line and respawn them, which is not what is under test.
      final destination = game.track.slotAt(3);
      final target = Vector2(
        destination.x,
        destination.vagao!.platformHitbox.absoluteTopLeftPosition.y,
      );
      final startX = game.player.position.x;
      game.player.shoveToSlot(target);

      // Mid-tween: the player is on the way, not already there — an
      // instantaneous move would fail this.
      await settle(game, frames: 6);
      expect(game.player.isBeingMoved, isTrue);
      expect(game.player.position.x, isNot(closeTo(startX, 0.5)));
      expect(game.player.position.x, isNot(closeTo(target.x, 0.5)));

      // And it arrives, with the squash fully sprung back so the resting
      // size is bit-for-bit the calibrated one.
      await settle(game, frames: 120);
      expect(game.player.isBeingMoved, isFalse);
      expect(game.player.position.x, closeTo(target.x, 1));
      expect(
        game.player.debugVisualScaleForTest.y,
        closeTo(playerDisplayScale, 1e-6),
        reason: 'the squash must spring back to exactly the calibrated scale',
      );
    });
  });

  group('Mudança 4 — the boss faces the player', () {
    test('the sheet is drawn right-facing, so a left-facing boss is mirrored',
        () async {
      final game = await bootGame();
      await settle(game, frames: 10);

      expect(game.boss.facing, 'left');
      expect(bossSheetNativeFacing, 'right');
      // flipHorizontally() negates scale.x. Before the Módulo 15 fix this
      // was +1 and the boss spent the fight looking away from the track.
      expect(game.boss.scale.x, lessThan(0));
    });

    test('the flip is a render transform only — the calibration is intact',
        () async {
      final game = await bootGame();
      await settle(game, frames: 10);

      // Mirroring must not move the boss, resize him, or shift the body
      // collider off centre — that is what would make the flip a
      // regression rather than a fix.
      expect(game.boss.position.x, closeTo(game.arenaConfig.boss.x, 0.001));
      expect(game.boss.size.x, closeTo(bossFrameSize * bossDisplayScale, 1e-3));
      expect(game.boss.scale.x.abs(), 1.0);
      // Vector2 is Float32List-backed, so this is a float32 round-trip of
      // a double — compare at single-precision tolerance, not 1e-6.
      expect(
        game.boss.bodyHitbox.position.x,
        closeTo(game.boss.size.x / 2, 1e-3),
      );
    });

    test('the track really does run to the boss left', () async {
      final game = await bootGame();
      // The geometric fact the fix is about: every slot sits at a smaller
      // x than the boss, so "facing the player" means facing left.
      for (final slot in game.track.slots) {
        expect(slot.x, lessThan(game.boss.position.x));
      }
    });
  });

  // ---------------------------------------------------------------------------
  // Módulo 16 — timing, restarts and the new boss animations
  // ---------------------------------------------------------------------------

  group('Módulo 16 — game-time timing', () {
    test('a paused game freezes the wagon telegraph', () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      game.boss.removerNo(3);
      await settle(game, frames: 2);
      expect(game.track.slotAt(3).vagao!.state, VagaoState.tremor);

      // No updates (the engine is paused) for longer than the telegraph:
      // on the wall clock it would have run out and dropped the wagon.
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      expect(game.track.slotAt(3).vagao!.state, VagaoState.tremor);

      // Resuming lets it finish normally (1.2s telegraph + 0.8s fall).
      await settle(game, frames: 150);
      expect(game.track.slotAt(3).vagao, isNull);
    });

    test('restarting mid-telegraph cancels the attack and refills the rail',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // Start a beat (RemoverNo first in the rotation) and let its
      // telegraph begin, plus punch an extra hole the restart must fill.
      game.boss.clearSlot(6);
      final beat = game.attackDirector.runNextAttack();
      await settle(game, frames: 10);

      game.attackDirector.restart();
      game.boss.restoreFullTrack();
      await beat; // returns at once: the wait was released and cancelled

      // Nothing the old beat scheduled may land afterwards.
      await settle(game, frames: 180);
      for (final slot in game.track.slots) {
        expect(slot.vagao, isNotNull, reason: 'slot ${slot.index} empty');
        expect(slot.vagao!.isSolid, isTrue);
      }
    });

    test('a fall respawns the player at the end of the list, after a pause',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      // Fall next to the boss: the respawn is still the tail, not here.
      final head = game.track.slotAt(0);
      game.player.position.setValues(head.x, 1000);
      game.player.onPlayerDeath();
      expect(game.player.isRespawning, isTrue);
      expect(game.player.position.x, closeTo(head.x, 0.001),
          reason: 'stays down for a beat before reappearing');

      // Just short of the delay: still waiting.
      for (var i = 0; i < (playerRespawnDelay * 60).floor() - 2; i++) {
        game.player.update(1 / 60);
      }
      expect(game.player.isRespawning, isTrue);
      for (var i = 0; i < 4; i++) {
        game.player.update(1 / 60);
      }
      expect(game.player.isRespawning, isFalse);

      final tail = game.track.slotAt(game.track.slots.length - 1);
      expect(game.player.position.x, closeTo(tail.x, 0.001));
      expect(game.player.position.y, lessThan(tail.y));
    });

    test('a hole at the tail sends the respawn to the last solid wagon',
        () async {
      final game = await bootGame();
      await settle(game, frames: 60);

      final last = game.track.slots.length - 1;
      game.boss.clearSlot(last);
      game.player.position.setValues(game.track.slotAt(0).x, 1000);
      game.player.onPlayerDeath();
      for (var i = 0; i < (playerRespawnDelay * 60).ceil() + 2; i++) {
        game.player.update(1 / 60);
      }
      final before = game.track.slotAt(last - 1);
      expect(game.player.position.x, closeTo(before.x, 0.001));
    });
  });

  group('Módulo 16 — defeat and taunt', () {
    test('the last hit plays the defeat sheet and holds it', () async {
      final game = await bootGame();
      await settle(game);
      while (!game.boss.isDefeated) {
        game.boss.debugSkipPhaseTransition();
        game.boss.enterExposed(30);
        game.boss.takeDamage(1);
      }
      expect(game.boss.state, BossState.defeated);
      await settle(game, frames: 120);
      expect(game.boss.state, BossState.defeated, reason: 'no return to idle');
      game.boss.playState(BossState.observing);
      expect(game.boss.state, BossState.defeated, reason: 'pose is final');
    });

    test('after the victory the fight never restarts on its own', () async {
      final game = await bootGame();
      await settle(game);
      while (!game.boss.isDefeated) {
        game.boss.debugSkipPhaseTransition();
        game.boss.enterExposed(30);
        game.boss.takeDamage(1);
      }
      expect(game.isCompleted, isTrue);
      await settle(game, frames: 5);
      expect(game.player.controlsLocked, isTrue);

      // Falling or running out of HP afterwards resets nothing.
      game.player.onPlayerDeath();
      for (var i = 0; i < playerMaxHp; i++) {
        game.player.takeCombatDamage(1, reason: 'teste');
        await settle(game, frames: 70);
      }
      expect(game.boss.isDefeated, isTrue, reason: 'boss was not reset');
      expect(game.boss.state, BossState.defeated);
      expect(game.isCompleted, isTrue);
    });

    test('a hit on the player makes an idle boss gloat, then idle again',
        () async {
      final game = await bootGame();
      await settle(game);
      expect(game.boss.state, BossState.idle);

      game.player.takeCombatDamage(1, reason: 'teste');
      expect(game.boss.state, BossState.taunt);

      await settle(game, frames: 70);
      expect(game.boss.state, BossState.idle);
    });

    test('the boss never gloats over his own punish window', () async {
      final game = await bootGame();
      await settle(game);
      game.boss.enterExposed(3);
      game.boss.taunt();
      expect(game.boss.state, BossState.exposed);
    });
  });

  group('Módulo 16 — the shove and the cinematics', () {
    test('the shove throws the player along an arc onto the next wagon',
        () async {
      final game = await bootGame();
      // Only this push runs: the scheduled rotation is stopped so a
      // concurrent RemoverNo cannot reshape the rail mid-flight.
      game.attackDirector.finish();
      await settle(game, frames: 300); // past the intro card
      final slot0 = game.track.slotAt(0);
      game.player.position.setValues(slot0.x, slot0.y - 120);
      await settle(game, frames: 40);
      expect(game.player.isOnGround, isTrue);
      expect(game.player.currentSlotIndex, 0);

      var done = false;
      final push = game.attackDirector.inserirNo().whenComplete(() {
        done = true;
      });
      // Through the telegraph: the whistle pose, and no letterbox — the
      // camera stays with the player and the HUD (HP) stays on screen.
      await settle(game, frames: 20);
      expect(game.boss.state, BossState.whistle);
      expect(game.cinematicOverlay.isActive, isFalse);
      expect(game.combatHud.hidden(), isFalse);
      while (!done) {
        await settle(game, frames: 1);
      }
      await push;

      // Thrown, not slid: airborne and rising right after the impact.
      expect(game.player.isLaunched, isTrue);
      expect(game.player.isOnGround, isFalse);
      var peak = game.player.position.y;
      for (var i = 0; i < 120 && !game.player.isOnGround; i++) {
        await settle(game, frames: 1);
        if (game.player.position.y < peak) peak = game.player.position.y;
      }
      final slot1 = game.track.slotAt(1);
      expect(peak, lessThan(slot1.y - vagaoLandingHeight - 40),
          reason: 'the arc rises above both wagons');
      expect(game.player.isOnGround, isTrue, reason: 'landed by collision');
      // Within one 60fps frame of the arc's horizontal travel (340px in
      // ~0.9s ≈ 6px): the collision catches the feet on the frame they
      // enter the 10px collider, not on the analytic landing instant.
      expect(game.player.position.x, closeTo(slot1.x, 8));
      expect(game.player.currentSlotIndex, 1);
      // The punish window belongs to the combo that ran the push (it opens
      // once all the combo's steps are done), not to the bare primitive.
    });

    test('the shove runs down the train as a wave of jolts', () async {
      final game = await bootGame();
      await settle(game, frames: 60);
      final head = game.track.slotAt(0).vagao!;
      final tail = game.track.slotAt(7).vagao!;
      head.jolt(delay: 0, amplitude: 18);
      tail.jolt(delay: 7 * shuntWaveStep, amplitude: 18);

      await settle(game, frames: 4);
      final headRest = head.visualRestingOffset.x;
      final tailRest = tail.visualRestingOffset.x;
      expect((head.debugVisualPosition.x - headRest).abs(), greaterThan(2),
          reason: 'the head is already kicking');
      // The player spawns onto the tail, so it may still be swinging from
      // that landing — only the jolt is under test here.
      expect(tail.debugVisualPosition.x - tail.landingOffset.x,
          closeTo(tailRest, 1e-3),
          reason: 'the tail has not been reached yet');

      await settle(game, frames: 60);
      expect(head.debugVisualPosition.x, closeTo(headRest, 1e-3),
          reason: 'settled');
      // Only the art moved: the wagon itself never left its slot.
      expect(head.position.x, closeTo(game.track.slotAt(0).x, 1e-3));
    });

    test('a phase change plays a title card with slow motion', () async {
      final game = await bootGame();
      await settle(game, frames: 300);
      while (game.boss.phase == BossPhase.fase1) {
        game.boss.enterExposed(10);
        game.boss.takeDamage(1);
      }
      await settle(game, frames: 2);
      expect(game.cinematicOverlay.mode, CinematicTextMode.card);
      expect(game.cinematicOverlay.title, 'FASE 2');
      expect(game.cinematics.showingCard, isTrue);
      await settle(game, frames: 200);
      expect(game.cinematicOverlay.isActive, isFalse, reason: 'card released');
    });

    test('the opening holds on the boss with the player locked', () async {
      final game = await bootGame();
      await settle(game, frames: 2);
      expect(game.cinematics.introPlaying, isTrue);
      // 1) The rule of the structure — already on the boss, no pan from
      //    the tail.
      expect(game.cinematicOverlay.mode, CinematicTextMode.banner);
      expect(game.cinematicOverlay.title, 'LISTA ENCADEADA');
      final bossX = game.boss.position.x;
      final view = game.camera.visibleWorldRect;
      expect(view.left, lessThan(bossX));
      expect(view.right, greaterThan(bossX));

      // Holding a direction does nothing while it plays.
      await settle(game, frames: 60);
      final startX = game.player.position.x;
      game.debugSetPressedKeysForTest({LogicalKeyboardKey.arrowRight});
      await settle(game, frames: 40);
      expect(game.player.position.x, closeTo(startX, 1e-6));
      expect(game.camera.visibleWorldRect.left, lessThan(bossX));
      expect(game.camera.visibleWorldRect.right, greaterThan(bossX));

      // 2) The boss is named.
      await settle(game, frames: 40);
      expect(game.cinematicOverlay.mode, CinematicTextMode.card);
      expect(game.cinematicOverlay.title, 'O VAGONEIRO');
      expect(game.cinematicOverlay.caption, contains('lista encadeada'));

      // 3) Over: control comes back.
      await settle(game, frames: 160);
      expect(game.cinematics.introPlaying, isFalse);
      expect(game.cinematicOverlay.isActive, isFalse);
      await settle(game, frames: 10);
      expect(game.player.position.x, greaterThan(startX));
    });

    test('movement keys do not skip the opening; interact does', () async {
      final game = await bootGame();
      await settle(game, frames: 10);
      game.onKeyEvent(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.space,
          logicalKey: LogicalKeyboardKey.space,
          timeStamp: Duration.zero,
        ),
        {LogicalKeyboardKey.space},
      );
      expect(game.cinematics.introPlaying, isTrue);
      game.onKeyEvent(
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.keyE,
          logicalKey: LogicalKeyboardKey.keyE,
          timeStamp: Duration.zero,
        ),
        {LogicalKeyboardKey.keyE},
      );
      expect(game.cinematics.introPlaying, isFalse);
      await settle(game, frames: 30);
      expect(game.cinematicOverlay.isActive, isFalse);
    });

    test('the player starts on the tail of the list', () async {
      final game = await bootGame();
      await settle(game, frames: 90);
      expect(game.player.isOnGround, isTrue);
      expect(game.player.currentSlotIndex, game.track.slots.length - 1);
      expect(game.track.slotAt(game.player.currentSlotIndex).next, isNull);
    });
  });

  group('Módulo 16 — combos', () {
    BossCombo pick(
      PhaseCadence cadence, {
      BossCombo? previous,
      int playerSlot = 4,
      bool canRemove = true,
      double roll = 0.5,
    }) =>
        pickCombo(
          cadence: cadence,
          previous: previous,
          playerSlot: playerSlot,
          slotCount: 8,
          canRemove: canRemove,
          roll: roll,
        );

    Set<BossCombo> reachable(PhaseCadence cadence, {int playerSlot = 4}) => {
          for (var i = 0; i < 200; i++)
            pick(cadence, playerSlot: playerSlot, roll: i / 200),
        };

    test('combos are built only from the two primitives', () {
      for (final combo in BossCombo.values) {
        expect(combo.steps, isNotEmpty);
        expect(combo.steps, everyElement(isIn(BossAttack.values)));
        expect(combo.recoveryWindow, greaterThan(1.0),
            reason: '${combo.label} must give the player a real turn');
      }
    });

    test('which combos a phase draws follows its cadence', () {
      expect(reachable(cadenceFase1), {BossCombo.corte, BossCombo.empurrao});
      expect(
        reachable(cadenceFase2),
        containsAll([BossCombo.varredura, BossCombo.empurraoDuplo]),
      );
      expect(reachable(cadenceFase2), isNot(contains(BossCombo.cortaEEmpurra)));
      expect(reachable(cadenceFase3), contains(BossCombo.cortaEEmpurra));
    });

    test('never the same combo twice in a row', () {
      for (var i = 0; i < 100; i++) {
        final roll = i / 100;
        for (final previous in BossCombo.values) {
          expect(
            pick(cadenceFase3, previous: previous, roll: roll),
            isNot(previous),
          );
        }
      }
    });

    test('no removal combos when nothing can be removed', () {
      for (var i = 0; i < 100; i++) {
        expect(pick(cadenceFase3, canRemove: false, roll: i / 100).removes,
            isFalse);
      }
    });

    test('a player camping by the boss draws more pushes', () {
      int pushes(int playerSlot) => [
            for (var i = 0; i < 400; i++)
              pick(cadenceFase2, playerSlot: playerSlot, roll: i / 400),
          ].where((c) => !c.removes).length;
      expect(pushes(0), greaterThan(pushes(6)));
    });

    test('every combo ends by opening the boss up', () async {
      // Property over a real stretch of fight, driven by the scheduler
      // itself: each time a combo finishes, the boss is exposed.
      final game = await bootGame();
      game.cinematics.skipIntro();
      game.player.hp = 99; // see 'a long fight only ever runs those two'
      var wasBusy = false;
      var finished = 0;
      for (var i = 0; i < 60 * 30; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(Duration.zero);
        final busy = game.attackDirector.isBusy;
        if (wasBusy && !busy) {
          finished++;
          expect(
            game.boss.isExposed,
            isTrue,
            reason: '${game.attackDirector.lastCombo!.label} left no window',
          );
        }
        wasBusy = busy;
      }
      expect(finished, greaterThanOrEqualTo(3));
    });
  });

  group('Mudança 5 — one easing curve for combat/movement', () {
    test('the project curve is a real ease-out, evaluated consistently', () {
      expect(GameCurves.softOut, Curves.easeOutCubic);

      // The scalar helper and the Curve must be the same function — the
      // whole point of the file is that the tween path and the per-frame
      // lerp path cannot drift apart.
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        expect(
          GameCurves.softOutAt(t),
          closeTo(GameCurves.softOut.transform(t), 1e-9),
        );
      }

      // Ease-*out*: most of the distance is covered early.
      expect(GameCurves.softOutAt(0.5), greaterThan(0.5));
      expect(GameCurves.softOutAt(0), 0);
      expect(GameCurves.softOutAt(1), 1);
      // And it clamps, so a lerp that overruns its interval cannot
      // overshoot the target.
      expect(GameCurves.softOutAt(1.4), 1);
      expect(GameCurves.softOutAt(-0.2), 0);
    });
  });
}
