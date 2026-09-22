import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_game.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('BinaryTreeGame loads the level and places 7 node platforms', () async {
    final game = BinaryTreeGame();
    game.onGameResize(Vector2(1672, 1100));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    game.update(0);

    expect(game.nodePlatforms.length, 7);
    expect(game.spawnPoint.x, 836);
    expect(game.spawnPoint.y, 708);
    expect(game.player.position, game.spawnPoint);
  });
}
