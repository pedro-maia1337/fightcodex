import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/quiz/quiz_controller.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/npc_repository.dart';
import 'package:linked_list_first_phase/shared/database/progresso_repository.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Database db;
  late LocalDatabase local;
  late HubGame hub;
  late List<DialogAction> routes;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, kMigrations.length),
        version: kMigrations.length,
      ),
    );
    local = LocalDatabase.withDatabase(db);
    routes = [];
    hub = HubGame(
      onDialogAction: routes.add,
      quizRepository: QuizRepository(local),
      perfilRepository: PerfilRepository(local),
    );
  });
  tearDown(() => db.close());

  Future<QuizController> exam(String name) async {
    final npc = (await NpcRepository(
      local,
    ).findAll()).firstWhere((n) => n.nome == name);
    await hub.openQuiz(npc);
    expect(hub.quiz.value, isNotNull);
    return hub.quiz.value!;
  }

  Future<void> grade(QuizController c, int right) async {
    for (var i = 0; i < c.questions.length; i++) {
      c.goTo(i);
      final correct = c.question.correct;
      c.mark(i < right ? correct : (correct + 1) % c.question.options.length);
    }
    c.submit();
    expect(c.canContinue, isFalse, reason: 'não libera durante a correção');
    c.interact();
    expect(c.phase, QuizPhase.review);
    await QuizRepository(local).lastScore(c.quiz.id);
  }

  test(
    'aprovação do Theldo libera a Sentinela apenas após confirmar',
    () async {
      final c = await exam('Theldo');
      await grade(c, 3);
      expect(c.grade, '6,0');
      expect(c.canContinue, isTrue);
      expect(routes, isEmpty);
      c.hover(1);
      c.interact();
      expect(hub.quiz.value, isNull);
      expect(routes, [DialogAction.fightLogicBoss]);
      expect(await QuizRepository(local).lastScore(c.quiz.id), 3);
    },
  );

  test('reprovar, refazer ou fechar a prova não inicia o combate', () async {
    final c = await exam('Theldo');
    await grade(c, 2);
    expect(c.canContinue, isFalse);
    c.retry();
    expect(c.canContinue, isFalse);
    await grade(c, 5);
    expect(c.canContinue, isTrue);
    c.exit();
    expect(hub.quiz.value, isNull);
    expect(routes, isEmpty);
  });

  test('aprovação nos outros professores também libera o boss após nota >= 6', () async {
    final c = await exam('Max');
    await grade(c, 5);
    expect(c.canContinue, isTrue);
    c.hover(1);
    c.interact();
    expect(hub.quiz.value, isNull);
    expect(routes, [DialogAction.fightBinaryTreeBoss]);
  });

  test(
    'fase de lógica salva progresso e recompensa somente na primeira vitória',
    () async {
      final repository = ProgressoRepository(local);
      final first = await repository.concluir(logicaPhase.faseId, 2);
      expect(first.moedas, kMoedasPorFase);
      final again = await repository.concluir(logicaPhase.faseId, 1);
      expect(again.moedas, 0);
      expect(await repository.mortes(logicaPhase.faseId), 1);
    },
  );

  test('upgrade preserva o progresso antigo e acrescenta a lógica', () async {
    await db.close();
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, 27),
        version: 27,
      ),
    );
    local = LocalDatabase.withDatabase(db);
    const oldId = '3b0f5c1e-7a2d-4e8b-9f61-2c4d8a7e1b05';
    await ProgressoRepository(local).concluir(oldId, 4);
    await LocalDatabase.migrate(db, 27, kMigrations.length);
    expect(await ProgressoRepository(local).mortes(oldId), 4);
    expect(
      await db.query('fase', where: 'id = ?', whereArgs: [logicaPhase.faseId]),
      hasLength(1),
    );
    expect(await NpcRepository(local).findAll(), hasLength(23));
  });
}
