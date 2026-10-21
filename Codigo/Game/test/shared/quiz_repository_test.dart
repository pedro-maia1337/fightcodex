import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/hub/dialog/npc_dialog.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/npc_repository.dart';
import 'package:linked_list_first_phase/shared/database/quiz_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late LocalDatabase local;

  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: kMigrations.length,
        singleInstance: false,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => LocalDatabase.migrate(db, 0, version),
      ),
    );
    local = LocalDatabase.withDatabase(db);
  });

  tearDown(() => db.close());

  test('todo professor tem uma prova de 5 perguntas bem formada', () async {
    final npcs = await NpcRepository(local).findAll();
    expect(npcs.map((n) => n.nome), containsAll(kNpcDialogs.keys));
    for (final npc in npcs) {
      final quiz = await QuizRepository(local).findByNpc(npc.id);
      expect(quiz, isNotNull, reason: npc.nome);
      expect(quiz!.perguntas, hasLength(5), reason: npc.nome);
      for (final p in quiz.perguntas) {
        expect(p.alternativas, hasLength(4), reason: p.conteudo);
        expect(p.alternativas.where((a) => a.correta), hasLength(1), reason: p.conteudo);
        expect(p.explicacao, isNotEmpty, reason: p.conteudo);
      }
    }
  });

  test('salva a última tentativa e calcula os acertos', () async {
    final npc = (await NpcRepository(local).findAll()).firstWhere((n) => n.nome == 'Silvio');
    final repository = QuizRepository(local);
    final quiz = (await repository.findByNpc(npc.id))!;
    expect(await repository.lastScore(quiz.id), isNull);

    String right(Pergunta p) => p.alternativas.firstWhere((a) => a.correta).id;
    String wrong(Pergunta p) => p.alternativas.firstWhere((a) => !a.correta).id;
    final perguntas = quiz.perguntas;

    await repository.saveAnswers(quiz, {
      perguntas[0].id: right(perguntas[0]),
      perguntas[1].id: right(perguntas[1]),
      perguntas[2].id: wrong(perguntas[2]),
    });
    expect(await repository.lastScore(quiz.id), 2);

    // A nova entrega substitui a anterior, inclusive as que ficaram em branco.
    await repository.saveAnswers(quiz, {perguntas[4].id: right(perguntas[4])});
    expect(await repository.lastScore(quiz.id), 1);
    final rows = await db.query('resposta');
    expect(rows, hasLength(1));
  });

  test('nome do perfil padrão', () async {
    expect(await PerfilRepository(local).nome(), 'Jogador');
  });
}
