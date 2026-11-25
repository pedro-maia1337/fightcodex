import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_context_dialog.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/hub/hub_game.dart';
import 'package:linked_list_first_phase/hub/progression/period_passed_overlay.dart';
import 'package:linked_list_first_phase/hub/quests/university_task_overlay.dart';
import 'package:linked_list_first_phase/hub/quiz/quiz_controller.dart';
import 'package:linked_list_first_phase/hub/time/hub_time.dart';
import 'package:linked_list_first_phase/phases/binary_tree/binary_tree_phase.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/database/conquista_repository.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/npc_repository.dart';
import 'package:linked_list_first_phase/shared/database/progresso_repository.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:linked_list_first_phase/shared/progression/progression_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Database db;
  late LocalDatabase local;
  late ProgressionService progression;
  late HubGame hub;
  late List<DialogAction> routes;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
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
    progression = ProgressionService(db: local, lembrarNoAparelho: false);
    await progression.recarregar();
    routes = [];
    hub = HubGame(
      onDialogAction: routes.add,
      quizRepository: QuizRepository(local),
      perfilRepository: PerfilRepository(local),
      progression: progression,
    );
  });
  tearDown(() => db.close());

  Future<QuizController> exam(String name) async {
    final npc = (await NpcRepository(
      local,
    ).findAll()).firstWhere((n) => n.nome == name);
    final tutoring = tutoringMissionForProfessor(name);
    if (tutoring != null && !hub.isTutoringDoneForProfessor(name)) {
      await hub.openQuiz(npc);
      expect(hub.quiz.value, isNull, reason: 'prova exige monitoria obrigatória antes');
      hub.openTutoringMission(tutoring);
      hub.completeTutoringMission();
    }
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
    'professor dá escolha entre Aula e Sentinela desde o início, e só libera a Prova após passar da Sentinela',
    () async {
      final beforeBoss = resolveNpcDialog(
        npcName: 'Felipe Belém',
        base: kNpcDialogs['Felipe Belém']!,
        time: const HubTime(day: 0, hour: 9, minute: 0),
        stop: null,
        progression: progression,
      );
      expect(
        beforeBoss.options.map((o) => o.action),
        [DialogAction.learn, DialogAction.fightLogicBoss],
      );

      // Venceu a Sentinela -> agora libera a prova.
      progression.registrarConclusao(logicaPhase.faseId);
      final afterBoss = resolveNpcDialog(
        npcName: 'Felipe Belém',
        base: kNpcDialogs['Felipe Belém']!,
        time: const HubTime(day: 0, hour: 9, minute: 0),
        stop: null,
        progression: progression,
      );
      expect(
        afterBoss.options.map((o) => o.action),
        [DialogAction.quiz, DialogAction.learn],
      );

      final c = await exam('Felipe Belém');
      await grade(c, 3);
      expect(c.grade, '6,0');
      expect(c.canContinue, isTrue);
      c.hover(1);
      c.interact();
      expect(hub.quiz.value, isNull);
      expect(await QuizRepository(local).lastScore(c.quiz.id), 3);
    },
  );

  test('1º período tem apenas 1 conquista única (sem duplicata) vinculada à conclusão da prova', () async {
    final all = await ConquistaRepository(local).findAll();
    expect(all.any((c) => c.id == 'c1000001-7d3b-4e91-8a52-6c0f9e2b4d01'), isFalse);
    expect(
      kPeriodCompletionByNumber[1]!.achievementId,
      'bbb67014-0e21-4c85-aa1f-1e97c2ca0164',
    );
    expect(all.where((c) => c.id == 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164'), hasLength(1));
  });

  test('reprovar na prova não permite concluir o período até refazer com nota >= 6', () async {
    progression.registrarConclusao(logicaPhase.faseId);
    final c = await exam('Felipe Belém');
    await grade(c, 2);
    expect(c.canContinue, isFalse);
    c.retry();
    expect(c.canContinue, isFalse);
    await grade(c, 5);
    expect(c.canContinue, isTrue);
    c.exit();
    expect(hub.quiz.value, isNull);
  });

  test('outros professores também liberam a prova após vencer o respectivo boss', () async {
    progression.registrarConclusao(binaryTreePhase.faseId);
    final c = await exam('Max');
    await grade(c, 5);
    expect(c.canContinue, isTrue);
    c.hover(1);
    c.interact();
    expect(hub.quiz.value, isNull);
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
    expect(await NpcRepository(local).findAll(), hasLength(48));
  });
}
