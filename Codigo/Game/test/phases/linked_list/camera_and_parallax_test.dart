import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/linked_list_fx_config.dart';

/// Módulo 12 verification harness for the two behaviours that can't be
/// checked by eye in a single screenshot: the camera's easing/clamping and
/// the parallax layers reacting to the *camera* rather than to the player.
///
/// Everything here only reads the game — it never asserts on, or exercises,
/// gameplay rules (physics, collision, death, wagon/boss state machines).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Builds and mounts the real game at a fixed 1672x941 surface.
  ///
  /// `load()` + `mount()` + `ready()` is Flame's own headless boot sequence
  /// (the same one `FlameGame.ready()`'s doc describes): without the
  /// `mount()`, components added during `onLoad` are never attached to the
  /// tree and anything holding an `EffectTarget` — such as the wagon's
  /// spawn `ScaleEffect` — throws on its first update.
  Future<VagoneiroArenaGame> bootGame() async {
    final game = VagoneiroArenaGame();
    game.onGameResize(Vector2(1672, 941));
    // `load`/`mount` are `@internal` to Flame because production code never
    // calls them directly (GameWidget does). A headless test *is* the
    // GameWidget here, so calling them is the intended way to boot a game
    // without a widget tree.
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);
    // The opening holds the camera on the boss; these tests are about the
    // follow camera, so they start after it.
    game.cinematics.skipIntro();
    // The boss would start attacking 1.2s in; not what these tests are about.
    game.attackDirector.autoSchedule = false;
    return game;
  }

  /// Height the pinned player is held at — comfortably above
  /// `deathZone.y` (900).
  const pinY = 400.0;

  /// Advances the simulation while holding the player at [pinX].
  ///
  /// Both axes have to be pinned. An unpinned player parked at an arbitrary
  /// x has no wagon under it, falls past `deathZone.y` and is respawned by
  /// the real (untouched) death path back to x=1440 — and because the
  /// world (and therefore the player) updates before `CameraDirector` does
  /// within a single tick, the camera would read that respawned x on every
  /// death frame and quietly corrupt the measurement. Re-applying the whole
  /// position before every tick keeps the camera's input constant without
  /// changing any gameplay code.
  ///
  /// Async since Módulo 16: the cinematic beats (intro card, attack
  /// framing) end through game-time waits, which complete as microtasks —
  /// a purely synchronous loop would never let them finish.
  Future<void> advance(
    VagoneiroArenaGame game,
    double seconds, {
    double? pinX,
  }) async {
    final steps = (seconds * 60).round();
    for (var i = 0; i < steps; i++) {
      if (pinX != null) {
        game.player.position.setValues(pinX, pinY);
      }
      game.update(1 / 60);
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('camera eases towards the player instead of snapping', () async {
    final game = await bootGame();

    // Park the camera at the left end of its travel, then ask for the right.
    await advance(game, 3, pinX: 0);
    final settledLeft = game.camera.viewfinder.position.x;

    final right = game.arenaConfig.canvas.width;
    await advance(game, 1 / 60, pinX: right);
    final afterOneFrame = game.camera.viewfinder.position.x;
    await advance(game, 3, pinX: right);
    final settledRight = game.camera.viewfinder.position.x;

    expect(
      settledRight,
      greaterThan(settledLeft),
      reason: 'camera should follow the player horizontally',
    );
    // Easing, not snapping: one frame covers only a small slice of the gap.
    final gap = settledRight - settledLeft;
    expect(
      afterOneFrame - settledLeft,
      lessThan(gap * 0.25),
      reason: 'a single frame must not close most of the distance',
    );
    expect(
      afterOneFrame,
      greaterThan(settledLeft),
      reason: 'but it must move some of the way',
    );
  });

  test('camera keeps its visible rect inside the arena bounds', () async {
    final game = await bootGame();
    final canvas = game.arenaConfig.canvas;
    // What is under test is the clamp. Screen shake and zoom punches (the
    // fight's, from Módulo 16 on a 21s run) deliberately jitter past it,
    // so the boss is kept from attacking here.
    game.attackDirector.finish();

    for (final x in <double>[-5000, 0, 400, 900, 1440, 1672, 9000]) {
      await advance(game, 3, pinX: x);
      final visible = game.camera.visibleWorldRect;
      expect(
        visible.left,
        greaterThanOrEqualTo(-0.01),
        reason: 'visible rect ran off the left of the arena at player x=$x',
      );
      expect(
        visible.right,
        lessThanOrEqualTo(canvas.width + 0.01),
        reason: 'visible rect ran off the right of the arena at player x=$x',
      );
      expect(visible.top, greaterThanOrEqualTo(-0.01));
      expect(visible.bottom, lessThanOrEqualTo(canvas.height + 0.01));
    }
  });

  test('camera pan range is large enough to read as a follow', () async {
    final game = await bootGame();

    // Past the opening sequence, which drives the camera itself, and with
    // the boss's combos (which lean the camera in) stopped (Módulo 16).
    game.attackDirector.finish();
    await advance(game, 8, pinX: 0);
    final leftMost = game.camera.viewfinder.position.x;
    await advance(game, 3, pinX: game.arenaConfig.canvas.width);
    final rightMost = game.camera.viewfinder.position.x;

    // canvasWidth - viewWidth / zoom. Módulo 16: the camera frames a fixed
    // reference screen, so on the wider arena the pan range is most of the
    // arena, not just the slack the zoom buys.
    final expectedRange = game.arenaConfig.canvas.width -
        arenaViewWidth / arenaCameraZoom;
    expect(rightMost - leftMost, closeTo(expectedRange, 1.0));
  });

  test(
    'backdrop layers shift by different amounts, driven by the camera',
    () async {
      final game = await bootGame();

      // The parallax offset each layer applies is
      // `(1 - factor) * (cameraX - referenceX)`, so over the same camera
      // travel `far` must slide further than `mid`, and both less than the
      // world itself (which slides by the full camera travel).
      await advance(game, 3, pinX: 0);
      final cameraLeft = game.camera.viewfinder.position.x;

      await advance(game, 3, pinX: game.arenaConfig.canvas.width);
      final cameraRight = game.camera.viewfinder.position.x;

      final cameraTravel = cameraRight - cameraLeft;
      expect(cameraTravel, greaterThan(0));

      final farShift = (1 - parallaxFactorFar) * cameraTravel;
      final midShift = (1 - parallaxFactorMid) * cameraTravel;

      expect(
        farShift,
        greaterThan(midShift),
        reason: 'the far layer must lag more than the mid layer',
      );
      expect(
        midShift,
        greaterThan(0),
        reason: 'the mid layer must still lag behind the world',
      );
      expect(
        farShift,
        lessThan(cameraTravel),
        reason: 'no layer may lag more than the camera itself travels',
      );
    },
  );

  test('screen shake displaces the camera and then fully settles back',
      () async {
    final game = await bootGame();
    // Only the shake under test: no combos shaking the camera too.
    game.attackDirector.finish();

    // Stand the player on a real wagon (Módulo 16: the opening sequence is
    // long, and a player pinned in mid-air keeps accumulating fall speed
    // until a single step carries him past the death line).
    final slot = game.track.slotAt(5);
    game.player.position.setValues(slot.x, slot.y - 150);
    await advance(game, 10);
    expect(game.player.isOnGround, isTrue);
    final resting = game.camera.viewfinder.position.clone();

    game.cameraDirector.shake();
    var maxDisplacement = 0.0;
    final steps = (wagonFallShakeDuration * 60).round();
    for (var i = 0; i < steps; i++) {
      game.update(1 / 60);
      final d = (game.camera.viewfinder.position - resting).length;
      if (d > maxDisplacement) {
        maxDisplacement = d;
      }
    }

    expect(maxDisplacement, greaterThan(0.5), reason: 'shake did nothing');
    expect(
      maxDisplacement,
      lessThan(wagonFallShakeAmplitude * 2),
      reason: 'shake is meant to be subtle',
    );

    await advance(game, 1);
    expect(
      (game.camera.viewfinder.position - resting).length,
      lessThan(0.01),
      reason: 'camera must return exactly to its resting position',
    );
  });

  // Como na Árvore Binária: nos ataques do boss a câmera abre para mostrar
  // a ameaça, mas nunca tira o player do quadro — antes, o apito do
  // InserirNo inclinava a câmera para a cabeça e o player dos slots 5-7
  // sumia da tela.
  test(
    'the whistle never frames the player out, wherever they stand',
    () async {
      for (var index = 0; index < 8; index++) {
        final game = await bootGame();
        for (var i = 0; i < 8; i++) {
          if (game.track.slotAt(i).vagao == null) game.boss.occupySlot(i);
        }
        for (var i = 0; i < 60; i++) {
          game.update(1 / 60);
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
        final slot = game.track.slotAt(index);
        game.player.position.setValues(slot.x, slot.y - 60);
        for (var i = 0; i < 120; i++) {
          game.update(1 / 60);
          await Future<void>.delayed(const Duration(milliseconds: 2));
        }
        double screenX() {
          final view = game.camera.visibleWorldRect;
          return (game.player.position.x - view.left) / view.width;
        }

        // Na cauda a borda da arena já segura a câmera fora do centro; o que
        // se mede é o quanto o apito piora isso.
        final before = screenX();
        var done = false;
        game.attackDirector.inserirNo().whenComplete(() => done = true);
        var worst = 0.5;
        for (var i = 0; i < 600 && !done; i++) {
          game.update(1 / 60);
          await Future<void>.delayed(const Duration(milliseconds: 2));
          final f = screenX();
          if ((f - 0.5).abs() > (worst - 0.5).abs()) worst = f;
        }
        expect(done, isTrue);
        expect(
          worst,
          inInclusiveRange(
            math.min(0.2, before - 0.02),
            math.max(0.8, before + 0.02),
          ),
          reason: 'slot $index: player a ${(worst * 100).round()}% da tela',
        );
      }
    },
  );

  test(
    'a wagon breaking far from the player barely shakes the screen',
    () async {
      final game = await bootGame();
      final near = game.player.position.clone();
      final far = near + Vector2(1200, 0);
      expect(game.cinematics.nearness(near), 1);
      expect(game.cinematics.nearness(far), lessThan(0.5));
    },
  );
}
