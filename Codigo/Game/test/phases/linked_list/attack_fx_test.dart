import 'dart:math' as math;

import 'dart:ui' show Color;

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/attack_director.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/vagoneiro_boss.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/attack_fx.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/wagon/vagao.dart';

/// The attack animations and the camera moves added on top of the fight:
/// each one plays, cleans up after itself, and leaves the gameplay
/// quantities it sits next to where they were.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<VagoneiroArenaGame> bootGame() async {
    final game = VagoneiroArenaGame();
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);
    game.cinematics.skipIntro();
    game.attackDirector.autoSchedule = false;
    return game;
  }

  Future<void> settle(VagoneiroArenaGame game, {int frames = 1}) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(const Duration(milliseconds: 3));
    }
  }

  test('one-shot effects remove themselves', () async {
    final game = await bootGame();
    await settle(game, frames: 30);
    final effects = <Component>[
      SparkSpray(origin: Vector2(500, 500), angle: 0, seed: 1),
      Shockwave(centre: Vector2(500, 500)),
      TargetReticle(
        target: Vector2(500, 500),
        duration: 0.3,
        color: const Color(0xFFFF0000),
      ),
    ];
    await game.world.addAll(effects);
    await settle(game, frames: 5);
    for (final e in effects) {
      expect(e.isMounted, isTrue);
    }
    await settle(game, frames: 60);
    for (final e in effects) {
      expect(e.isMounted, isFalse, reason: '${e.runtimeType} lingered');
    }
  });

  test('RemoverNo throws the chain, which hooks and recoils on the fall',
      () async {
    final game = await bootGame();
    await settle(game, frames: 120);
    var done = false;
    final attack = game.attackDirector.removerNo().whenComplete(() {
      done = true;
    });

    var sawReticle = false;
    var sawLash = false;
    var sawChainAttack = false;
    for (var i = 0; i < 60 * 6 && !done; i++) {
      await settle(game);
      sawReticle |= game.world.children.whereType<TargetReticle>().isNotEmpty;
      sawLash |= game.world.children.whereType<ChainLash>().isNotEmpty;
      sawChainAttack |= game.boss.state == BossState.chainAttack;
    }
    await attack;
    expect(sawReticle, isTrue, reason: 'lock-on reticle');
    expect(sawChainAttack, isTrue, reason: 'wind-up animation');
    expect(sawLash, isTrue, reason: 'chain lash');

    // The removal still happened through the primitive, and the chain is
    // gone once the cart has dropped.
    expect(game.attackDirector.openHoleCount, greaterThan(0));
    await settle(game, frames: 60);
    expect(game.world.children.whereType<ChainLash>(), isEmpty);
  });

  test('the reeled-in chain swings the cart towards the boss and flings it',
      () async {
    final game = await bootGame();
    game.attackDirector.autoSchedule = false;
    await settle(game, frames: 120);
    final hand = game.attackDirector.bossHand;

    var sawTelegraph = false;
    var maxPull = 0.0;
    ChainLash? lash;
    var done = false;
    // The player stands elsewhere, so the boss is free to pick any slot;
    // force this one through the primitive the director uses.
    game.player.position.setValues(game.track.slotAt(6).x, 300);
    game.attackDirector.removerNo().whenComplete(() => done = true);
    for (var i = 0; i < 60 * 6 && !done; i++) {
      await settle(game);
      sawTelegraph |=
          game.world.children.whereType<RemovalTelegraph>().isNotEmpty;
      lash ??= game.world.children.whereType<ChainLash>().firstOrNull;
      final target = lash?.vagao;
      if (target != null && lash!.isHooked) {
        final towardBoss = hand.x > target.position.x ? 1.0 : -1.0;
        maxPull = math.max(maxPull, target.landingOffset.x * towardBoss);
      }
    }
    // The attack returns as the tremor ends; the link snaps right after.
    await settle(game, frames: 10);
    expect(sawTelegraph, isTrue, reason: 'the chain path and the hot hook');
    expect(lash, isNotNull);
    expect(maxPull, greaterThan(8),
        reason: 'the taut chain drags the cart his way on its hangers');
    expect(maxPull, lessThan(80),
        reason: 'while it is still floor, the art stays near the collider');
    final flung = lash!.vagao.tugVelocity;
    final sign = game.attackDirector.bossHand.x > lash.vagao.position.x
        ? 1.0
        : -1.0;
    expect(flung.x * sign, greaterThan(200),
        reason: 'when the link snaps the cart flies towards the boss');
    expect(flung.y, lessThan(0), reason: 'popped up before it drops');
  });

  test('the aim does not pull the camera off the player', () async {
    final game = await bootGame();
    // Long enough for the camera to come back from the boss and settle.
    await settle(game, frames: 400);
    final rest = game.camera.viewfinder.position.clone();
    final zoom = game.camera.viewfinder.zoom;
    game.attackDirector.removerNo();
    // The telegraph: reticle closing, boss aiming — no camera move.
    for (var i = 0; i < 50; i++) {
      await settle(game);
      expect(game.camera.viewfinder.position.x, closeTo(rest.x, 1));
      expect(game.camera.viewfinder.zoom, closeTo(zoom, 1e-6));
    }
  });

  test('a falling cart plunges into the lava', () async {
    final game = await bootGame();
    await settle(game, frames: 60);
    final slot = game.track.slotAt(4); // the highest: the longest drop
    final vagao = slot.vagao!;
    vagao.playFall(() {});
    await settle(game, frames: 2);
    expect(game.world.children.whereType<WagonPlunge>(), hasLength(1),
        reason: 'the arena drops every falling cart');
    await settle(game, frames: 60);
    final surface = game.arenaConfig.lavaBottomY! - 60;
    expect(vagao.debugVisualPosition.y, greaterThan(surface - slot.y));
    // Only the art fell: the wagon component never left its slot.
    expect(vagao.position, Vector2(slot.x, slot.y));
  });

  test('a hit flashes and squashes the boss, then he settles', () async {
    final game = await bootGame();
    await settle(game, frames: 30);
    final restScale = game.boss.scale.clone();
    final restFilter = game.boss.paint.colorFilter;
    final restHitbox = game.boss.bodyHitbox.toAbsoluteRect();
    game.boss.hitReact();
    expect(game.boss.paint.colorFilter, isNot(restFilter));
    await settle(game, frames: 2);
    expect(game.boss.hitReactSquash, isNot(0));
    // Drawn only: the component and the collider the sword is tested
    // against do not change shape.
    expect(game.boss.scale, restScale);
    expect(game.boss.bodyHitbox.toAbsoluteRect(), restHitbox);
    await settle(game, frames: 30);
    expect(game.boss.hitReactSquash, 0);
    expect(game.boss.paint.colorFilter, restFilter);
  });

  test('camera punch and roll spring back to rest', () async {
    final game = await bootGame();
    // Long enough for the camera to come back from the boss and settle.
    await settle(game, frames: 400);
    final rest = game.camera.viewfinder.position.clone();
    game.cameraDirector
      ..punch(Vector2(1, 0), amount: 20, duration: 0.3)
      ..roll(0.05, duration: 0.3);
    await settle(game, frames: 2);
    expect(game.camera.viewfinder.position.x, greaterThan(rest.x + 5));
    expect(game.camera.viewfinder.angle, greaterThan(0));
    await settle(game, frames: 40);
    // Within a few px: while tilted, the view's bounding box is wider and
    // the arena clamp nudges the eased position, which then eases back.
    expect(game.camera.viewfinder.position.x, closeTo(rest.x, 3));
    expect(game.camera.viewfinder.angle, 0);
  });

  test('the shove sends a shockwave and sparks down the train', () async {
    final game = await bootGame();
    await settle(game, frames: 120);
    var done = false;
    final push = game.attackDirector.inserirNo().whenComplete(() {
      done = true;
    });
    var sawWave = false;
    var sparks = 0;
    // A few frames past the end too: effects mount on the next tick.
    for (var i = 0, after = 0; i < 60 * 6 && after < 20; i++) {
      if (done) after++;
      await settle(game);
      sawWave |= game.world.children.whereType<Shockwave>().isNotEmpty;
      sparks = sparks > 0
          ? sparks
          : game.world.children.whereType<SparkSpray>().length;
    }
    await push;
    expect(sawWave, isTrue);
    expect(sparks, greaterThan(0));
    expect(game.attackDirector.executed, isEmpty,
        reason: 'called directly, not through the combo dispatcher');
  });

  test('the wind-up never exceeds the telegraph it is cut from', () {
    expect(removerNoWindUp, lessThan(0.6));
    expect(chainLashExtendTime, lessThan(vagaoTremorDuration));
  });
}
