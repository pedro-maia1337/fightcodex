import 'dart:io';
import 'dart:typed_data';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/boss_combat.dart';
import 'package:linked_list_first_phase/phases/linked_list/boss/boss_projectiles.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/linked_list_effects.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';

/// Brasa da Locomotiva e Ponteiro Solto: saem das duas primitivas sem virar
/// um terceiro ataque, ferem pelo caminho de dano de sempre e se limpam
/// sozinhos.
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

  /// Fills the first slots and parks the player on [index].
  Future<void> standOn(VagoneiroArenaGame game, int index) async {
    for (var i = 0; i < 5; i++) {
      if (game.track.slotAt(i).vagao == null) {
        game.boss.occupySlot(i);
      }
    }
    await settle(game, frames: 60);
    final slot = game.track.slotAt(index);
    game.player.position.setValues(slot.x, slot.y - 60);
    await settle(game, frames: 30);
    expect(game.player.isOnGround, isTrue);
    expect(game.player.currentSlotIndex, index);
  }

  test('the roster is still two primitives', () {
    expect(BossAttack.values, hasLength(2));
  });

  // Saídas de tools/linked_list/gen_projectile_sprites.py: as grades que o
  // código corta (GridSheets / ParticleSheets) precisam bater com a arte.
  test('projectile sheets keep the grids the code slices', () {
    (int, int) size(String path) {
      final bytes = File('assets/$path').readAsBytesSync();
      final data = ByteData.sublistView(bytes);
      return (data.getUint32(16), data.getUint32(20));
    }

    void grid(String path, double fw, double fh, int count) {
      final (w, h) = size(path);
      expect(w % fw, 0, reason: path);
      expect(h % fh, 0, reason: path);
      expect((w ~/ fw) * (h ~/ fh), greaterThanOrEqualTo(count), reason: path);
    }

    grid(fxBrasaCometaAssetPath, brasaCometaFrameWidth,
        brasaCometaFrameHeight, brasaCometaFrames);
    grid(fxBrasaColunaAssetPath, brasaColunaFrameWidth,
        brasaColunaFrameHeight, brasaColunaFrames);
    for (final path in [fxPonteiroSoltoAssetPath, fxPonteiroRebatidoAssetPath]) {
      final (w, h) = size(path);
      expect(w % 6, 0, reason: path);
      expect(w ~/ 6, h, reason: '$path: células quadradas');
    }
  });

  test('every ember is announced on the roof before it is spat', () async {
    final game = await bootGame();
    await standOn(game, 2);
    var done = false;
    game.attackDirector.inserirNo().whenComplete(() => done = true);
    await settle(game, frames: 2);
    final warnings = game.world.children.whereType<BrasaWarning>().toList();
    expect(warnings, hasLength(brasasPorInsercao(game.boss.phase)));
    expect(game.world.children.whereType<BrasaShot>(), isEmpty,
        reason: 'o alerta vem antes do cometa');
    for (var i = 0; i < 400 && !done; i++) {
      await settle(game);
    }
    await settle(game, frames: 30);
    expect(game.world.children.whereType<BrasaWarning>(), isEmpty);
  });

  test('the eruption burns the whole body, the bed only the feet', () async {
    final game = await bootGame();
    await standOn(game, 1);
    final player = game.player;
    final vagao = game.track.slotAt(1).vagao!;
    // Pulando baixo por cima do ponto: o pé 40px acima do teto.
    final roof = player.position.clone();
    player.position.y -= 40;
    var touches = 0;
    final scorch = BrasaScorch(
      vagao: vagao,
      at: roof,
      player: player,
      isCancelled: () => false,
      onTouch: () => touches++,
    );
    await game.world.add(scorch);
    await Future<void>.delayed(const Duration(milliseconds: 3));
    expect(scorch.erupting, isTrue);
    expect(scorch.touchesPlayer, isTrue, reason: 'a coluna pega no ar');
    for (var i = 0; i < 40 && scorch.erupting; i++) {
      scorch.update(1 / 60);
    }
    player.position.y = roof.y - 40;
    expect(scorch.touchesPlayer, isFalse, reason: 'o leito só queima o pé');
  });

  test('embers go to the head of the list, the player first', () async {
    final game = await bootGame();
    await standOn(game, 2);
    final targets = game.attackDirector.emberTargets(3);
    expect(targets, isNotEmpty);
    expect(targets.first.index, 2);
    for (final slot in targets) {
      expect(slot.index, lessThan(brasaAlcanceSlots));
    }
  });

  test('InserirNo spits one ember per phase level, all landed by the push',
      () async {
    final game = await bootGame();
    await standOn(game, 3);
    final seen = <BrasaShot>{};
    var done = false;
    game.attackDirector.inserirNo().whenComplete(() => done = true);
    for (var i = 0; i < 400 && !done; i++) {
      seen.addAll(game.world.children.whereType<BrasaShot>());
      await settle(game);
    }
    expect(done, isTrue);
    expect(seen, hasLength(brasasPorInsercao(game.boss.phase)));
    expect(
      game.world.children.whereType<BrasaShot>(),
      isEmpty,
      reason: 'every ember lands before the shove',
    );
  });

  test('a burning ember hurts the player standing on it, not one beside it',
      () async {
    final game = await bootGame();
    await standOn(game, 1);
    final player = game.player;
    final vagao = game.track.slotAt(1).vagao!;

    var touches = 0;
    final far = BrasaScorch(
      vagao: vagao,
      at: Vector2(player.position.x + 200, player.position.y),
      player: player,
      isCancelled: () => false,
      onTouch: () => touches++,
    );
    await game.world.add(far);
    await settle(game, frames: 10);
    expect(touches, 0);

    final under = BrasaScorch(
      vagao: vagao,
      at: player.position.clone(),
      player: player,
      isCancelled: () => false,
      onTouch: () => touches++,
    );
    await game.world.add(under);
    await settle(game, frames: 10);
    expect(touches, greaterThan(0));

    await settle(game, frames: 90);
    expect(far.isMounted, isFalse, reason: 'it burns out on its own');
    expect(under.isMounted, isFalse);
  });

  test('the loose pointer flies out, hits once, and comes back home',
      () async {
    final game = await bootGame();
    await standOn(game, 2);
    final player = game.player;
    final home = Vector2(player.position.x + 500, player.position.y - 60);

    var hits = 0;
    var caught = false;
    final pointer = PonteiroSolto(
      start: Vector2(player.position.x + 150, player.position.y - 50),
      direction: -1,
      speed: 600,
      reach: 300,
      flightY: (_) => player.position.y - 50,
      returnTo: () => home,
      player: player,
      isCancelled: () => false,
      onHitPlayer: (_) => hits++,
      onCaught: (_) => caught = true,
    );
    await game.world.add(pointer);
    await settle(game);
    expect(pointer.isMounted, isTrue);
    var turned = false;
    for (var i = 0; i < 900 && pointer.isMounted; i++) {
      await settle(game);
      turned = turned || pointer.isReturning;
    }
    expect(turned, isTrue);
    expect(hits, 1, reason: 'crossing the body twice still hits once');
    expect(caught, isTrue);
    expect(pointer.isMounted, isFalse);
  });

  test('the pointer follows the zigzag of the rail', () async {
    final game = await bootGame();
    await standOn(game, 0);
    final director = game.attackDirector;
    for (final slot in game.track.slots) {
      final chest = director.chestHeightAt(slot.x);
      expect(chest, lessThan(slot.y), reason: 'above the rail at slot ${slot.index}');
    }
    final high = game.track.slotAt(4);
    final low = game.track.slotAt(2);
    expect(
      director.chestHeightAt(high.x),
      lessThan(director.chestHeightAt(low.x)),
      reason: 'slot 4 sits higher than slot 2, so does the flight line',
    );
  });

  test('the sword sends the pointer back at the boss', () async {
    final game = await bootGame();
    await standOn(game, 2);
    final player = game.player;

    var hits = 0;
    var returned = false;
    // Hanging still right where the blade will be, so the swing meets it.
    final reachX = player.swordHitbox.reach * 0.5;
    final facing = player.facing.name == 'west' ? -1.0 : 1.0;
    final pointer = PonteiroSolto(
      start: Vector2(
        player.position.x + facing * reachX,
        player.position.y - 50,
      ),
      direction: -facing,
      speed: 1,
      reach: 1,
      flightY: (_) => player.position.y - 50,
      returnTo: () => game.attackDirector.bossHand,
      player: player,
      isCancelled: () => false,
      onHitPlayer: (_) => hits++,
      onReturnDeflected: (_) => returned = true,
    );
    await game.world.add(pointer);
    await settle(game);
    expect(player.requestAttack(), isTrue);
    for (var i = 0; i < 200 && pointer.isMounted; i++) {
      await settle(game);
    }
    expect(pointer.isDeflected, isTrue);
    expect(returned, isTrue);
    expect(hits, 0);
  });

  test('RemoverNo throws a pointer that cleans itself up', () async {
    final game = await bootGame();
    await standOn(game, 0);
    var sawPointer = false;
    var done = false;
    game.attackDirector.removerNo().whenComplete(() => done = true);
    for (var i = 0; i < 600 && (!done || sawPointer); i++) {
      final live = game.world.children.whereType<PonteiroSolto>().isNotEmpty;
      sawPointer = sawPointer || live;
      if (done && sawPointer && !live) break;
      await settle(game);
    }
    expect(sawPointer, isTrue);
    expect(game.world.children.whereType<PonteiroSolto>(), isEmpty);
  });
}
