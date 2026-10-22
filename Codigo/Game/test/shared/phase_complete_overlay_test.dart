import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/shared/database/conquista_repository.dart';
import 'package:linked_list_first_phase/shared/database/progresso_repository.dart';
import 'package:linked_list_first_phase/shared/phases/phase_complete_overlay.dart';
import 'package:linked_list_first_phase/shared/phases/phase_definition.dart';
import 'package:linked_list_first_phase/shared/phases/phase_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FaseTeste extends PhaseGame {
  _FaseTeste({super.onExit});

  @override
  PhaseDefinition get definition => _definicao;

  @override
  Vector2 get spawnPoint => Vector2.zero();

  @override
  bool get isCompleted => resultado.value != null;
}

final _definicao = PhaseDefinition(
  id: 'teste',
  title: 'Lista Encadeada',
  bossName: 'Teste',
  assetRoot: '',
  levelConfigPath: '',
  createGame: _FaseTeste.new,
  faseId: 'fase-teste',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_FaseTeste> montar(WidgetTester tester, void Function() onExit) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final game = _FaseTeste(onExit: onExit);
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [Positioned.fill(child: PhaseCompleteOverlay(game: game, delay: const Duration(seconds: 1)))],
        ),
      ),
    );
    return game;
  }

  testWidgets('aparece depois das animações e o botão volta ao hub', (tester) async {
    var saidas = 0;
    final game = await montar(tester, () => saidas++);

    game.resultado.value = const ResultadoFase(mortes: 2, moedas: kMoedasPorFase);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('phase-complete')), findsNothing);

    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('+50 MOEDAS'), findsOneWidget);
    expect(find.text('MORTES: 2'), findsOneWidget);
    expect(game.aguardandoSaida.value, isTrue);

    await tester.tap(find.byKey(const Key('phase-complete-hub')));
    expect(saidas, 1);
  });

  testWidgets('espera a animação da conquista e aceita a tecla de interagir', (tester) async {
    var saidas = 0;
    final game = await montar(tester, () => saidas++);

    game.unlockedAchievement.value = const Conquista(id: 'c', nome: 'Lista Estabilizada');
    game.resultado.value = const ResultadoFase(mortes: 0, moedas: 0);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byKey(const Key('phase-complete')), findsNothing);
    expect(game.handleInteract(), isTrue);
    expect(saidas, 0);

    await tester.pump();
    expect(find.text('SEM MOEDAS'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    expect(saidas, 1);
  });
}
