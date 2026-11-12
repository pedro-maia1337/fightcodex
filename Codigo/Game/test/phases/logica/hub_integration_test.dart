import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/duel/logic_guardian.dart';
import 'package:linked_list_first_phase/phases/logica/logica_game.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';

class _VictoryGame extends LogicaGame {
  _VictoryGame() : super(checkpoint: 1);
  int completions = 0;
  @override
  Future<void> onPhaseCompleted() async {
    completions++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(LogicaGame game) async {
    game.onGameResize(Vector2(1672, 941));
    // ignore: invalid_use_of_internal_member
    await game.load();
    // ignore: invalid_use_of_internal_member
    game.mount();
    await game.ready();
    for (var i = 0; i < 12; i++) {
      game.update(1 / 60);
    }
    game.director.skipIntro();
    addTearDown(() {
      // ignore: invalid_use_of_internal_member
      game.finalizeRemoval();
    });
  }

  test(
    'vitória pelo hub conclui a fase uma vez sem pausar a tela de resultado',
    () async {
      final game = _VictoryGame();
      await boot(game);
      expect(game.definition, same(logicaPhase));
      game.boss.takeDamage(LogicGuardian.maxHp);
      for (var i = 0; i < 900; i++) {
        game.update(1 / 60);
      }
      expect(game.completions, 1);
      expect(game.isCompleted, isTrue);
      expect(game.paused, isFalse);
    },
  );

  test(
    'derrota pede nova tentativa no checkpoint e preserva a contagem de mortes',
    () async {
      final retries = <(int, int)>[];
      final game = LogicaGame(
        checkpoint: 1,
        onRetry: (checkpoint, deaths) => retries.add((checkpoint, deaths)),
      );
      await boot(game);
      game.registrarMorte(); // Histórico da tentativa anterior.
      game.player.hp = 1;
      game.player.takeCombatDamage(1, reason: 'ataque do boss');
      for (var i = 0; i < 400; i++) {
        game.update(1 / 60);
      }
      expect(retries, [(1, 2)]);
      expect(game.spawnPoint.x, 710);
      expect(game.isCompleted, isFalse);
    },
  );
}
