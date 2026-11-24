import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_game.dart';
import 'package:linked_list_first_phase/phases/grafos/grafos_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/logica/logica_game.dart';
import 'package:linked_list_first_phase/shared/mobs/phase_mob.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Flame.images.prefix = 'assets/');

  test('all 4 mob specs load their spritesheets and shared FX cleanly', () async {
    for (final spec in [
      kNoCorrompidoSpec,
      kFolhaOrfaSpec,
      kVerticeIsoladoSpec,
      kBugSintaxeSpec,
    ]) {
      if (spec.hasIdleSheet) {
        final idle = await Flame.images.load('${spec.assetDir}idle_east.png');
        expect(idle.width, 1024);
        expect(idle.height, 256);
      }
      final run = await Flame.images.load('${spec.assetDir}run_east.png');
      final attack = await Flame.images.load('${spec.assetDir}attack_east.png');
      final hurt = await Flame.images.load('${spec.assetDir}hurt_east.png');
      final death = await Flame.images.load('${spec.assetDir}death_east.png');
      expect(run.width, 1536);
      expect(attack.width, 1536);
      expect(hurt.width, 768);
      expect(death.width, 1536);
    }

    final spawnFx = await Flame.images.load(kMobSpawnEffectPath);
    final deathFx = await Flame.images.load(kMobDeathBurstEffectPath);
    expect(spawnFx.width, 1536);
    expect(deathFx.width, 1536);
  });

  test('each phase registers its secondary mob spawner (linked_list has none)', () async {
    final logica = LogicaGame();
    logica.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await logica.load();
    // ignore: invalid_use_of_internal_member
    logica.mount();
    await logica.ready();
    expect(logica.mobSpawner.spec.id, 'bug_sintaxe');

    final linked = VagoneiroArenaGame();
    linked.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await linked.load();
    // ignore: invalid_use_of_internal_member
    linked.mount();
    await linked.ready();
    // A fase da lista encadeada não tem mais mobs secundários.
    expect(linked.children.whereType<PhaseMobSpawner>(), isEmpty);

    final tree = BinaryTreeGame();
    tree.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await tree.load();
    // ignore: invalid_use_of_internal_member
    tree.mount();
    await tree.ready();
    expect(tree.mobSpawner.spec.id, 'folha_orfa');

    final grafos = GrafosGame();
    grafos.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await grafos.load();
    // ignore: invalid_use_of_internal_member
    grafos.mount();
    await grafos.ready();
    expect(grafos.mobSpawner.spec.id, 'vertice_isolado');
  });

  test('PhaseMob spawns, patrols, takes sword damage, and dies', () async {
    final game = LogicaGame();
    game.onGameResize(Vector2(1280, 720));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();

    final mob = PhaseMob(
      spec: kBugSintaxeSpec,
      player: game.player,
      position: Vector2(game.player.position.x + 200, game.player.position.y),
      minX: game.player.position.x - 100,
      maxX: game.player.position.x + 300,
    );
    await game.world.add(mob);
    game.update(1 / 60);

    final startX = mob.position.x;
    for (var i = 0; i < 15; i++) {
      game.update(1 / 60);
    }
    expect(mob.position.x, isNot(closeTo(startX, 1e-3)));

    final initialHp = mob.hp;
    expect(game.mobSpawner.handleSwordContact(mob), isTrue);
    expect(mob.hp, lessThan(initialHp));

    while (!mob.isDead) {
      mob.takeDamage(1, fromX: game.player.position.x);
    }
    expect(mob.state, MobState.death);
  });
}
