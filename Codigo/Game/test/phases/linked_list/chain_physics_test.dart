import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/linked_list/vagoneiro_arena_game.dart';
import 'package:linked_list_first_phase/phases/linked_list/wagon/chain_segment.dart';

/// When a wagon falls, both chains tied to it part, and the halves left on
/// the neighbours hang from them under gravity — they no longer stay
/// strung to the empty slot and meet over the hole.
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

  ChainSegment segmentBetween(VagoneiroArenaGame game, int a, int b) =>
      game.world.children.whereType<ChainSegment>().firstWhere(
            (s) => s.nearSlot?.index == a && s.farSlot.index == b,
          );

  test('a fallen wagon parts both its chains; the halves hang from the '
      'neighbours', () async {
    final game = await bootGame();
    await settle(game, frames: 60);
    final before = segmentBetween(game, 2, 3);
    final after = segmentBetween(game, 3, 4);
    expect(before.isParted, isFalse);
    expect(after.isParted, isFalse);

    final hole = game.track.slotAt(3);
    game.boss.removerNo(3);
    // Tremor + the falling frames + time for the halves to swing down.
    await settle(game, frames: 60 * 5);

    expect(hole.vagao, isNull);
    // The chain on the *other* side of the fallen wagon parted too — this
    // is the one that used to stay strung to the empty slot.
    expect(before.isParted, isTrue);
    expect(after.isParted, isTrue);

    for (final (segment, neighbour) in [
      (before, game.track.slotAt(2)),
      (after, game.track.slotAt(4)),
    ]) {
      final links = segment.visibleLinkPositions;
      expect(links, isNotEmpty, reason: 'the half on the neighbour stays');
      // Nothing is left near the hole: every remaining link hangs near its
      // own wagon, below its attach point.
      for (final p in links) {
        expect((p.x - neighbour.x).abs(), lessThan(90),
            reason: 'link at $p drifted towards the hole');
      }
      final lowest = links.map((p) => p.y).reduce((a, b) => a > b ? a : b);
      expect(lowest, greaterThan(neighbour.y - 62 + 100),
          reason: 'the half hangs down, not out');
    }
  });

  test('a new wagon in the hole links the chains again', () async {
    final game = await bootGame();
    await settle(game, frames: 60);
    game.boss.removerNo(3);
    await settle(game, frames: 60 * 3);
    expect(segmentBetween(game, 2, 3).isParted, isTrue);

    game.boss.occupySlot(3);
    await settle(game, frames: 30);
    expect(segmentBetween(game, 2, 3).isParted, isFalse);
    expect(segmentBetween(game, 3, 4).isParted, isFalse);
  });
}
