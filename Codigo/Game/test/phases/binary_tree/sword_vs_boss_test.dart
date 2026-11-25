import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_game.dart';
import 'package:linked_list_first_phase/phases/binary_tree/boss/root_strike_config.dart';
import 'package:linked_list_first_phase/phases/binary_tree/boss/root_strike_director.dart';
import 'package:linked_list_first_phase/phases/binary_tree/combat/tree_combat_config.dart';
import 'package:linked_list_first_phase/phases/binary_tree/fury/fury_director.dart';
import 'package:linked_list_first_phase/shared/player/player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() => Flame.images.prefix = 'assets/');

  Future<void> pump(BinaryTreeGame game, int frames) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 120);
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<BinaryTreeGame> bootBesideBoss() async {
    final game = BinaryTreeGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);

    for (var i = 0; i < 600 && game.fury.stage != FuryStage.playing; i++) {
      await pump(game, 1);
    }
    expect(game.fury.stage, FuryStage.playing);
    game.strikeDirector
      ..postpone(60)
      ..debugDisableGuard = true;

    final root = game.layout.tree.nodes.first;
    game.player.position.setValues(root.x - 40, root.y - 20);
    await pump(game, 40);
    expect(game.player.isOnGround, isTrue);
    expect(game.player.facing, PlayerFacing.east);
    return game;
  }

  Future<void> swing(BinaryTreeGame game) async {
    expect(game.player.requestAttack(), isTrue);
    for (var i = 0; i < 240 && game.player.attack.isAttacking; i++) {
      await pump(game, 1);
    }
  }

  test('the sword is scaled to the half-size player', () async {
    final game = await bootBesideBoss();
    final reach = game.player.swordReach;
    expect(reach, closeTo(playerAttackReach * 0.5 * 1.15, 1e-9));
    expect(game.player.swordHitbox.reach, reach);
  });

  test('the shell deflects; the exposed core takes the combo', () async {
    final game = await bootBesideBoss();
    final health = game.fury.health;

    await swing(game);
    expect(health.hp, treeBossMaxHp, reason: 'deflected');
    await pump(game, 60);
    expect(game.player.attack.comboWindowOpen, isFalse);

    health.expose(10);
    await swing(game);
    expect(health.hp, treeBossMaxHp - treeSwingDamage);

    expect(game.player.attack.comboWindowOpen, isTrue);
    await swing(game);
    expect(
      health.hp,
      treeBossMaxHp - treeSwingDamage - treeFinisherDamage,
    );
  });

  test('air attack reaches the boss', () async {
    final game = await bootBesideBoss();
    game.fury.health.expose(10);
    game.player.position.y -= 30;
    await pump(game, 1);
    expect(game.player.isOnGround, isFalse);
    await swing(game);
    expect(game.fury.health.hp, lessThan(treeBossMaxHp));
  });

  test('the last hit wins the fight and the golem collapses', () async {
    final game = await bootBesideBoss();
    final health = game.fury.health
      ..beginAct(2)
      ..hp = 1
      ..expose(10);
    await swing(game);
    expect(health.isDefeated, isTrue);
    expect(game.fury.isVictory, isTrue);
    expect(game.boss.isCollapsed, isTrue);
  });

  Future<void> pumpToSlam(BinaryTreeGame game) async {
    game.strikeDirector.triggerNow();
    for (var i = 0;
        i < 1200 && game.strikeDirector.stage != RootStrikeStage.travel;
        i++) {
      await pump(game, 1);
    }
    expect(game.strikeDirector.stage, RootStrikeStage.travel);
  }

  test('the slam hurts and flings a player standing beside the boss',
      () async {
    final game = await bootBesideBoss();
    final player = game.player;
    final startX = player.position.x;
    await pumpToSlam(game);

    expect(player.hp, playerMaxHp - rootSlamDamage);
    expect(player.isOnGround, isFalse, reason: 'launched up');
    expect(player.isKnockedBack, isTrue);
    expect(player.isStaggered, isTrue);
    final away = (startX - game.boss.position.x).sign;

    await pump(game, 60);
    final moved = (player.position.x - startX) * away;
    expect(moved, greaterThan(rootSlamRadiusX), reason: 'thrown off the root');
  });

  test('the slam does not reach a player away from the boss', () async {
    final game = await bootBesideBoss();
    final leaf = game.layout.tree.nodes.last;
    game.player.position.setValues(leaf.x, leaf.y - 20);
    await pump(game, 40);
    await pumpToSlam(game);
    expect(game.player.hp, playerMaxHp);
    expect(game.player.isKnockedBack, isFalse);
  });

  test('standing on the boss platform draws an immediate punch', () async {
    final game = await bootBesideBoss();
    final player = game.player;
    final strike = game.strikeDirector..debugDisableGuard = false;

    for (var i = 0; i < 48 && player.hp == playerMaxHp; i++) {
      await pump(game, 1);
    }
    expect(player.hp, playerMaxHp - rootSlamDamage);
    expect(player.isKnockedBack, isTrue);
    expect(strike.stage, RootStrikeStage.waiting, reason: 'no fireball');

    await pump(game, 90);
    final root = game.layout.tree.nodes.first;
    expect(
      (player.position.x - root.x).abs(),
      greaterThan(root.halfWidth),
      reason: 'thrown off the platform',
    );
  });

  test('a strike still in its gaze is released at once', () async {
    final game = await bootBesideBoss();
    final strike = game.strikeDirector..triggerNow();
    for (var i = 0; i < 60 && strike.stage != RootStrikeStage.gaze; i++) {
      await pump(game, 1);
    }
    expect(strike.stage, RootStrikeStage.gaze);
    strike.debugDisableGuard = false;
    for (var i = 0; i < 48 && strike.stage != RootStrikeStage.travel; i++) {
      await pump(game, 1);
    }
    expect(strike.stage, RootStrikeStage.travel);
    expect(game.player.isKnockedBack, isTrue);
  });

  test('no guard punch during a cinematic', () async {
    final game = await bootBesideBoss();
    game.strikeDirector.debugDisableGuard = false;
    game.fury.skipAct();
    for (var i = 0; i < 600 && game.fury.stage != FuryStage.cinematic; i++) {
      await pump(game, 1);
    }
    expect(game.fury.stage, FuryStage.cinematic);
    final root = game.layout.tree.nodes.first;
    game.player.position.setValues(root.x - 40, root.y - 20);
    final hp = game.player.hp;
    await pump(game, 60);
    expect(game.player.isOnGround, isTrue);
    expect(game.player.hp, hp);
  });

  test('the strike impact opens the core and holds the next strike',
      () async {
    final game = await bootBesideBoss();
    game.strikeDirector.onImpact!(Vector2.zero());
    expect(game.fury.health.isExposed, isTrue);
    await pump(game, 2);
    expect(game.strikeDirector.hold, isTrue);
    expect(game.boss.exposed, isTrue);

    game.player.requestAttack();
    await pump(game, 30);
    final recorder = ui.PictureRecorder();
    game.render(ui.Canvas(recorder));
    recorder.endRecording().dispose();
  });
}
