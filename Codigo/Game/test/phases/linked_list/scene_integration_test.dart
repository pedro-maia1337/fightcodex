import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/ambient_light.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/boss_rim_light.dart';
import 'package:linked_list_first_phase/shared/fx/glow_light.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/boss_dock.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/dock_barrier.dart';
import 'package:linked_list_first_phase/phases/linked_list/linked_list_preload.dart';
import 'package:linked_list_first_phase/phases/linked_list/wagon/chain_anchor.dart';
import 'package:linked_list_first_phase/phases/linked_list/wagon/vagao.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/linked_list_fx_config.dart';

/// Módulo 13 — integração da cena.
///
/// Guards the things that are easy to break silently and impossible to see
/// in a unit test's output: that the regenerated wagon frames stay centred
/// on their slot, that the boss's rim light is a rim and not an outline,
/// that the lantern falloff actually discriminates between lit and unlit
/// stretches of track, and that both ends of the chain are closed off.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // `Flame.images` is a process-global cache keyed by the *unprefixed*
  // path, and it caches failures as well as successes — one load at the
  // wrong prefix poisons that path for every later test in the isolate.
  // The game sets this itself in `onLoad`; the tests that read an image
  // directly need it set before they touch the cache.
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

  /// Horizontal centre of a frame's opaque content, in native px, measured
  /// the same way the [VagaoFrame] offsets were: alpha > 10.
  Future<double> opaqueCentreX(String assetPath) async {
    final image = await Flame.images.load(assetPath);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    var minX = image.width, maxX = -1;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        if (bytes[(y * image.width + x) * 4 + 3] > 10) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
        }
      }
    }
    return (minX + maxX) / 2;
  }

  test('every wagon frame registers onto the slot it is drawn at', () async {
    final frames = [
      vagaoIdleFrame,
      ...vagaoTremorFrames,
      ...vagaoFallingFrames,
    ];
    expect(frames.length, 15, reason: 'the regenerated set is 15 frames');

    final scale = vagaoDisplayWidth / vagaoNativeCanvasWidth;

    for (final frame in frames) {
      final image = await Flame.images.load(frame.assetPath);
      final measured = await opaqueCentreX(frame.assetPath);
      final canvasCentre = (image.width - 1) / 2;

      // The constant in the table must match what is actually in the file —
      // this is what catches an art re-export that silently shifts a frame.
      expect(
        frame.contentCentreOffsetX,
        closeTo(measured - canvasCentre, 1.0),
        reason: '${frame.assetPath}: registration constant is stale',
      );

      // And with the correction applied, the content lands on the wagon's
      // own origin (local x = 0) rather than up to 28 world px off it.
      final correctedLocalX =
          (measured - canvasCentre - frame.contentCentreOffsetX) * scale;
      expect(
        correctedLocalX.abs(),
        lessThan(1.0),
        reason: '${frame.assetPath}: content not centred after correction',
      );
    }
  });

  test('the idle wagon renders at the backdrop-redo body height (≈84px)',
      () async {
    // Módulo 16 raised the body from ≈45px to ≈the player's height; the
    // display width is still derived from the measured body, not guessed.
    expect(
      vagaoOpaqueHeightNative * (vagaoDisplayWidth / vagaoNativeCanvasWidth),
      closeTo(vagaoBodyHeight, 0.5),
    );
    expect(vagaoBodyHeight, closeTo(84, 0.01));
    // ...and the cart's rendered body must stay wider than the collider it
    // is supposed to be a platform for.
    const bodyWidthNative = 172.0;
    expect(
      bodyWidthNative * (vagaoDisplayWidth / vagaoNativeCanvasWidth),
      greaterThan(vagaoColliderWidth),
    );
  });

  test('the boss rim light is a rim, not an outline', () async {
    final key = bossRimLightDirection;
    // The key direction must point upwards — it is derived from lantern
    // anchors that sit above the boss.
    expect(key.y, lessThan(0));

    final offsets = BossRimLight.offsets;
    expect(offsets, isNotEmpty);

    var totalWeight = 0.0;
    var maxUp = 0.0;
    var maxLateral = 0.0;
    for (final (dx, dy, weight) in offsets) {
      // Nothing may light the underside: a redraw offset downwards is what
      // put a glowing band beneath the boots.
      expect(dy, lessThan(0), reason: 'a redraw is offset downwards');
      totalWeight += weight;
      maxUp = math.max(maxUp, -dy);
      maxLateral = math.max(maxLateral, dx.abs());
    }

    // Normalised, so the additive redraws sum to `bossRimLightOpacity` at
    // the brightest point instead of saturating to white.
    expect(totalWeight, closeTo(1.0, 1e-9));

    // The halo must reach substantially further up than sideways. This is
    // the actual "rim, not outline" property: the flanking redraws are
    // tapered by their cos² weight, so even the most lateral direction
    // barely displaces and therefore barely shows along the silhouette's
    // sides.
    expect(
      maxUp,
      greaterThan(2 * maxLateral),
      reason: 'the halo spreads sideways nearly as much as upwards',
    );

    // And the rim never gets thicker than its configured width.
    expect(maxUp, lessThanOrEqualTo(bossRimLightWidth + 1e-9));
  });

  test('no world-space lantern discs are left over the backdrop', () async {
    // Módulo 16: with the arena 2960px wide and the backdrop in parallax,
    // halos placed in world space no longer sat on the painted lanterns
    // (and already read as flat discs — Módulo 13 pendência). They were
    // removed from the config; nothing may draw them any more.
    final game = await bootGame();
    expect(game.arenaConfig.decorativeAnchors.values.expand((g) => g), isEmpty);
    expect(
      game.world.children
          .whereType<GlowLight>()
          .where((g) => g.priority == fxPriorityLanternGlow),
      isEmpty,
    );
  });

  test('both ends of the list are fixed to the scenery', () async {
    final game = await bootGame();

    // Tail: a wall plate whose chain runs to slot 7, the tail of the list.
    final anchors = game.world.children.whereType<ChainAnchor>().toList();
    expect(anchors.length, 1, reason: 'the tail plate');
    final config = game.arenaConfig.chainConnections.endAnchors;
    final trackEnd = config.single;
    expect(trackEnd.id, 'track_end');
    expect(trackEnd.chainToSlot, 7);

    // Head: the dock's own chains (Módulo 16). Its left edge — where the
    // chains leave the art — sits behind the slot-0 wagon's body, and the
    // chain rows cross the body's height, so the head reads as coupled to
    // the dock.
    final dock = game.world.children.whereType<BossDock>().single;
    final slot0 = game.track.slotAt(0);
    final bodyHalf = 172 / 2 * vagaoDisplayScale;
    expect(dock.chainTipX, greaterThan(slot0.x - bodyHalf));
    expect(dock.chainTipX, lessThan(slot0.x + bodyHalf));
    for (final y in dock.chainTipYs) {
      expect(y, lessThan(slot0.y), reason: 'chain below the wagon body');
      expect(y, greaterThan(slot0.y - vagaoBodyHeight - 30));
    }

    // And the list itself is untouched: slot 0 is the head, slot 7 the tail.
    expect(game.track.slotAt(7).next, isNull);
    expect(game.track.slotAt(0).prev, isNull);
  });

  test('as imagens usadas só no meio da luta já estão no cache ao carregar',
      () async {
    await bootGame();
    expect(linkedListDeferredImages, isNotEmpty);
    for (final path in linkedListDeferredImages) {
      expect(Flame.images.containsKey(path), isTrue, reason: path);
    }
  });

  test('o vagão da cabeça encosta na doca e o player não sobe no tampo',
      () async {
    final game = await bootGame();
    final dock = game.world.children.whereType<BossDock>().single;
    final barrier = game.world.children.whereType<DockBarrier>().single;
    final slot0 = game.track.slotAt(0);
    final deckFront =
        dock.position.x + bossDockDeckFrontNativeX * bossDockRenderScale;

    // Sem vão: a borda do teto do vagão (172px de corpo nativo) alcança o
    // pilar frontal do tampo.
    final roofRight = slot0.x + 172 / 2 * vagaoDisplayScale;
    expect(deckFront - roofRight, lessThan(4));
    expect(barrier.position.x, closeTo(deckFront, 0.01));
    // A barreira não come o colisor do vagão: dá para pisar nele inteiro
    // até a borda (meia largura do pé do player = 25px).
    expect(slot0.x + 25, lessThan(barrier.position.x));

    // Empurrado para dentro do tampo, o player é devolvido para a trilha.
    game.cinematics.skipIntro();
    game.attackDirector.autoSchedule = false;
    Future<void> settle(int frames) async {
      for (var i = 0; i < frames; i++) {
        game.update(1 / 60);
        await Future<void>.delayed(const Duration(milliseconds: 3));
      }
    }

    await settle(60);
    game.player.position.setValues(deckFront + 30, slot0.y - 300);
    await settle(10);
    expect(game.player.position.x, lessThan(deckFront));
  });

  test('the ambient tint is a low-opacity wash, not a repaint', () async {
    expect(ambientCoolTintOpacity, inInclusiveRange(0.05, 0.15));
    final filter = ambientCoolTintFilter();
    expect(filter, isNotNull);

    final game = await bootGame();
    // Applied to the boss and to every wagon's art, so nothing in the
    // wagon/chain/boss family is left on a different palette.
    expect(game.boss.paint.colorFilter, isNotNull);
    for (final slot in game.track.slots) {
      final visual = slot.vagao!.children
          .whereType<SpriteComponent>()
          .firstWhere((c) => c is! GlowLight && c.priority >= 0);
      expect(
        visual.paint.colorFilter,
        isNotNull,
        reason: 'wagon at slot ${slot.index} is untinted',
      );
    }
  });

  test('the player paints behind every wagon, whenever the wagon spawned',
      () async {
    // The landing surface is inside the cart's bucket, so the front plank
    // must cover the player's feet. Regression: the opening track was
    // built before the player was added and painted *under* him (feet over
    // the plank), while wagons respawned later painted over him — so the
    // look changed the first time the player lost a life.
    final game = await bootGame();
    game.attackDirector.finish();

    List<Component> paintOrder() => game.world.children.toList();
    void expectBehindAll(String when) {
      final order = paintOrder();
      final playerAt = order.indexOf(game.player);
      for (final slot in game.track.slots) {
        expect(
          order.indexOf(slot.vagao!),
          greaterThan(playerAt),
          reason: '$when: wagon at slot ${slot.index} paints under the player',
        );
      }
    }

    expectBehindAll('opening track');

    // A wagon spawned after the player (what a RemoverNo + refill does).
    game.boss.clearSlot(3);
    game.boss.occupySlot(3);
    await game.ready();
    expectBehindAll('respawned wagon');
  });
}
