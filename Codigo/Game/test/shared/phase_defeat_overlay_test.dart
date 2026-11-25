import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/shared/phases/phase_defeat_overlay.dart';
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
  bool get isCompleted => false;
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
        home: Stack(children: [Positioned.fill(child: PhaseDefeatOverlay(game: game))]),
      ),
    );
    return game;
  }

  testWidgets('só aparece quando a fase oferece o recomeço', (tester) async {
    final game = await montar(tester, () {});
    expect(find.byKey(const Key('phase-defeat')), findsNothing);

    game.registrarMorte();
    game.oferecerRecomeco(() {});
    await tester.pump();
    expect(find.byKey(const Key('phase-defeat')), findsOneWidget);
    expect(find.text('MORTES: 1'), findsOneWidget);
  });

  testWidgets('"recomeçar a fase" reinicia a luta e fecha a janela', (tester) async {
    var saidas = 0;
    var recomecos = 0;
    final game = await montar(tester, () => saidas++);

    game.oferecerRecomeco(() => recomecos++);
    await tester.pump();
    await tester.tap(find.byKey(const Key('phase-defeat-retry')));
    await tester.pump();

    expect(recomecos, 1);
    expect(saidas, 0);
    expect(game.derrotaPendente.value, isFalse);
    expect(find.byKey(const Key('phase-defeat')), findsNothing);
  });

  testWidgets('"voltar ao hub" sai da fase sem recomeçar', (tester) async {
    var saidas = 0;
    var recomecos = 0;
    final game = await montar(tester, () => saidas++);

    game.oferecerRecomeco(() => recomecos++);
    await tester.pump();
    await tester.tap(find.byKey(const Key('phase-defeat-hub')));
    await tester.pump();

    expect(saidas, 1);
    expect(recomecos, 0);
    expect(game.derrotaPendente.value, isFalse);
  });

  testWidgets('pelo teclado: Enter recomeça; seta para baixo + Enter vai ao hub', (tester) async {
    var saidas = 0;
    var recomecos = 0;
    final game = await montar(tester, () => saidas++);

    game.oferecerRecomeco(() => recomecos++);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(recomecos, 1);

    game.oferecerRecomeco(() => recomecos++);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(find.text('> VOLTAR AO HUB'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(saidas, 1);
    expect(recomecos, 1);
  });
}
