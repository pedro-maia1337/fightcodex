// Ordem da campanha e desbloqueio: vem do save local, aceita a ordem do servidor e funciona sem banco.

import 'package:flutter_test/flutter_test.dart';
import 'package:linked_list_first_phase/phases/phase_registry.dart';
import 'package:linked_list_first_phase/shared/database/local_database.dart';
import 'package:linked_list_first_phase/shared/database/progresso_repository.dart';
import 'package:linked_list_first_phase/shared/database/save_repository.dart';
import 'package:linked_list_first_phase/shared/progression/progression_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _logica = '42b4d01c-266f-4b78-b29e-8ea05e5dd9b8';
const _lista = '3b0f5c1e-7a2d-4e8b-9f61-2c4d8a7e1b05';
const _arvore = 'a7c2e9d4-1f6b-4c3a-8e57-9d0b2f4a6c18';
const _grafos = '5e8d1a3f-9c4b-4b2e-a716-0f3c6d9e2a47';

/// Um LocalDatabase que nunca abre: o jogo tem que funcionar sem banco.
class _SemBanco implements LocalDatabase {
  @override
  Future<Database?> get database async => null;

  @override
  String get databaseName => 'sem_banco.db';

  @override
  Future<void> useDatabase(String dbName) async {}

  @override
  Future<void> deleteDatabaseFile(String dbName) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late Database db;
  late LocalDatabase local;
  late ProgressionService campanha;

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
    campanha = ProgressionService(db: local, lembrarNoAparelho: false)..configurar(campanhaPadrao);
  });

  tearDown(() => db.close());

  test('a ordem padrão do jogo bate com a ordem gravada no banco local', () async {
    expect(campanhaPadrao.map((f) => f.id), [_logica, _lista, _arvore, _grafos]);
    await campanha.recarregar();
    expect(campanha.ordem, [_logica, _lista, _arvore, _grafos]);
  });

  test('jogo novo só libera fundamentos', () async {
    await campanha.recarregar();
    expect(campanha.desbloqueadas, {_logica});
    expect(campanha.desbloqueada(_lista), isFalse);
  });

  test('vencer uma fase libera só a próxima', () async {
    await ProgressoRepository(local).concluir(_logica, 0);
    await campanha.recarregar();
    expect(campanha.desbloqueadas, {_logica, _lista});

    await ProgressoRepository(local).concluir(_lista, 3);
    await campanha.recarregar();
    expect(campanha.desbloqueadas, {_logica, _lista, _arvore});

    await ProgressoRepository(local).concluir(_arvore, 1);
    await campanha.recarregar();
    expect(campanha.desbloqueadas, {_logica, _lista, _arvore, _grafos});
  });

  test('pular uma fase não libera as seguintes', () async {
    await ProgressoRepository(local).concluir(_arvore, 0);
    await campanha.recarregar();
    expect(campanha.desbloqueada(_grafos), isTrue);
    expect(campanha.desbloqueada(_lista), isFalse);
    expect(campanha.desbloqueada(_arvore), isFalse);
  });

  test('a ordem que vem do servidor substitui a padrão', () async {
    await SaveRepository(local).aplicarCampanha([
      (id: _logica, nome: 'Lógica de Programação', ordem: 1),
      (id: _arvore, nome: 'Árvore Binária', ordem: 2),
      (id: _lista, nome: 'Lista Encadeada', ordem: 3),
      (id: _grafos, nome: 'Grafos', ordem: 4),
    ]);
    await ProgressoRepository(local).concluir(_logica, 0);
    await campanha.recarregar();
    expect(campanha.ordem, [_logica, _arvore, _lista, _grafos]);
    expect(campanha.desbloqueadas, {_logica, _arvore});
    expect(campanha.nome(_arvore), 'Árvore Binária');
  });

  test('o save baixado da conta recarrega a campanha sozinho', () async {
    final ouvindo = ProgressionService(db: local, lembrarNoAparelho: false);
    await ouvindo.start(campanhaPadrao);
    expect(ouvindo.desbloqueada(_lista), isFalse);
    await SaveRepository(local).aplicar(const SaveRemoto(
      nome: 'Ana',
      saldo: 50,
      conquistas: {},
      respostas: {},
      progressos: [(idFase: _logica, nomeFase: 'Lógica de Programação', data: null, quantidadeMortes: 2)],
      inventario: [],
    ));
    await ouvindo.recarregar();
    expect(ouvindo.desbloqueada(_lista), isTrue);
    ouvindo.dispose();
  });

  test('sem banco a vitória da sessão ainda libera a próxima área', () async {
    final semBanco = ProgressionService(db: _SemBanco(), lembrarNoAparelho: false)..configurar(campanhaPadrao);
    await semBanco.recarregar();
    expect(semBanco.ordem, [_logica, _lista, _arvore, _grafos]);
    expect(semBanco.desbloqueada(_lista), isFalse);

    semBanco.registrarConclusao(_logica);
    expect(semBanco.desbloqueada(_lista), isTrue);
    await semBanco.recarregar();
    expect(semBanco.desbloqueada(_lista), isTrue);
  });

  test('áreas reveladas ficam guardadas para a animação não repetir', () async {
    expect(await campanha.reveladas(), isEmpty);
    await campanha.marcarReveladas({_lista});
    expect(await campanha.reveladas(), {_lista});
  });
}
