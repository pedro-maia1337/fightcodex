import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/fx/cave_atmosphere.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/shared/fx/parallax_backdrop.dart';

/// The cave atmosphere: lava light by height, the landing rock, the
/// painted-lantern anchoring and the heat shimmer's bounds. Like the other
/// fx tests, each also checks the gameplay quantity next to it did not move.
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
    return game;
  }

  Future<void> settle(VagoneiroArenaGame game, {int frames = 1}) async {
    for (var i = 0; i < frames; i++) {
      game.update(1 / 60);
      await Future<void>.delayed(const Duration(milliseconds: 4));
    }
  }

  test('the lowest carts (slots 2 and 6) get the most lava light', () async {
    final game = await bootGame();
    final light = {
      for (final slot in game.track.slots) slot.index: wagonLavaLightAt(slot.y),
    };
    for (final low in [2, 6]) {
      for (final other in [0, 1, 3, 4, 5, 7]) {
        expect(light[low]!, greaterThan(light[other]!));
      }
    }
    expect(light[4], lessThan(0.05), reason: 'the highest cart is dark');
  });

  test('every cart carries a lava light on its art', () async {
    final game = await bootGame();
    await settle(game, frames: 30);
    for (final slot in game.track.slots) {
      final vagao = slot.vagao!;
      final lights = vagao.children
          .whereType<SpriteComponent>()
          .expand((c) => c.children.whereType<WagonLavaLight>());
      expect(lights.length, wagonLavaLightAt(slot.y) > 0 ? 1 : 0,
          reason: 'slot ${slot.index}');
    }
  });

  test('a landing rocks only the art, and it settles', () async {
    final game = await bootGame();
    await settle(game, frames: 300);
    final slot = game.track.slotAt(6);
    final vagao = slot.vagao!;
    final collider = vagao.platformTopY;

    vagao.landingImpact(bounce: 3.5, sway: 6, swayPeriod: 1.3);
    await settle(game, frames: 6);
    final offset = vagao.landingOffset;
    expect(offset.y, greaterThan(0), reason: 'dips first');
    expect(offset.x.abs(), greaterThan(0.5));
    expect(vagao.position, Vector2(slot.x, slot.y));
    expect(vagao.platformTopY, collider);

    await settle(game, frames: 200);
    expect(vagao.landingOffset, Vector2.zero());
    expect(vagao.debugVisualPosition.x,
        closeTo(vagao.visualRestingOffset.x, 1e-6));
  });

  test('painted points follow the layer, mirrored tiles included', () async {
    final game = await bootGame();
    final layer = game.world.children.whereType<ParallaxLayer>().first;
    final w = layer.tileSize.x;
    final h = layer.tileSize.y;
    final origin = layer.worldPointOf(Vector2(0, 0));
    expect(layer.worldPointOf(Vector2(0, layer.sprite.srcSize.y)).y,
        closeTo(layer.baselineY, 1e-3));
    expect(origin.y, closeTo(layer.baselineY - h, 1e-3));
    // Tile 1 is mirrored: its image x 0 lands on its right edge.
    expect(layer.worldPointOf(Vector2(0, 0), tile: 1).x,
        closeTo(origin.x + 2 * w, 1e-3));

    // Moving the camera moves the point by (1 - factor) of the camera.
    game.camera.viewfinder.position += Vector2(100, 0);
    expect(layer.worldPointOf(Vector2(0, 0)).x,
        closeTo(origin.x + (1 - layer.parallaxFactor) * 100, 1e-3));
  });

  test('the heat shimmer is bounded and stops above its band', () {
    const warp = HeatWarp(bottomY: 880, height: 190, amplitude: 1.6);
    for (var t = 0.0; t < 3; t += 0.1) {
      for (var y = 600.0; y < 941; y += 3) {
        final dx = warp.offsetAt(y, t);
        expect(dx.abs(), lessThanOrEqualTo(1.6 + 1e-9));
        if (y <= 880 - 190) {
          expect(dx, 0);
        }
      }
    }
  });
}
