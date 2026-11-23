import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/logica/logica_phase.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/npc_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A V36 registra a conquista da Lógica. Bancos em que a branch antiga da
/// fase rodou já têm essa conquista (mesmo id): a migração não pode falhar
/// neles, porque um banco que não abre deixa o hub sem NPCs nem progresso.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('a V36 sobe um banco que já tem a conquista da Lógica', () async {
    final v36 = kMigrations.indexOf('V36__insert_conquista_logica.sql');
    expect(v36, greaterThan(0));
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        version: v36,
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, v36),
      ),
    );
    addTearDown(db.close);
    await db.insert('conquista', {
      'id': logicaPhase.achievementId,
      'nome': 'Fluxo Encerrado',
      'descricao': 'da branch antiga',
      'logo': 'assets/achievements/conquista_lg.png',
    });

    await LocalDatabase.migrate(db, v36, kMigrations.length);

    final rows = await db.query(
      'conquista',
      where: 'id = ?',
      whereArgs: [logicaPhase.achievementId],
    );
    expect(rows, hasLength(1));
    final npcs = await NpcRepository(LocalDatabase.withDatabase(db)).findAll();
    expect(npcs, isNotEmpty);
  });

  test('num banco novo a V36 cria a conquista', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        singleInstance: false,
        version: kMigrations.length,
        onCreate: (db, _) => LocalDatabase.migrate(db, 0, kMigrations.length),
      ),
    );
    addTearDown(db.close);
    final rows = await db.query(
      'conquista',
      where: 'id = ?',
      whereArgs: [logicaPhase.achievementId],
    );
    expect(rows.single['nome'], 'Fluxo Encerrado');
  });
}
