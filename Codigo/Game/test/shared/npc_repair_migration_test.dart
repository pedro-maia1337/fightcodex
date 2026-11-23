import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A V37 repara bancos que pularam a V33 da main (a Raphael Jamil): quem
/// rodou a branch feat/logica-polimento teve a V33 dela no lugar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  Future<Database> open(int version) => databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      singleInstance: false,
      version: version,
      onCreate: (db, _) => LocalDatabase.migrate(db, 0, version),
    ),
  );

  Future<int> raphaels(Database db) async => (await db.query(
    'npc',
    where: 'nome = ?',
    whereArgs: ['Raphael Jamil'],
  )).length;

  test('um banco que pulou a V33 ganha a Raphael Jamil na V37', () async {
    final v33 = kMigrations.indexOf('V33__insert_npc_raphael_jamil.sql');
    final db = await open(v33);
    addTearDown(db.close);
    // A V33 da branch antiga: a conquista da Lógica, não a Raphael.
    await db.insert('conquista', {
      'id': 'bbb67014-0e21-4c85-aa1f-1e97c2ca0164',
      'nome': 'Fluxo Encerrado',
      'descricao': 'da branch antiga',
      'logo': 'assets/achievements/conquista_lg.png',
    });
    expect(await raphaels(db), 0);

    await LocalDatabase.migrate(db, v33 + 1, kMigrations.length);

    expect(await raphaels(db), 1);
    final row = (await db.query('npc', where: "nome = 'Raphael Jamil'")).single;
    expect(row['id'], 'b1000019-7d3b-4e91-8a52-6c0f9e2b4d19');
    expect(row['x'], 4);
    expect(row['y'], 30);
  });

  test('num banco que rodou a V33 da main a V37 não duplica', () async {
    final db = await open(kMigrations.length);
    addTearDown(db.close);
    expect(await raphaels(db), 1);
  });
}
