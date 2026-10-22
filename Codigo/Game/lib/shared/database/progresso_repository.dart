import 'local_database.dart';
import 'sync_pendente_repository.dart';

const int kMoedasPorFase = 50;

class ResultadoFase {
  const ResultadoFase({required this.mortes, required this.moedas});

  final int mortes;
  final int moedas;

  bool get primeiraVez => moedas > 0;
}

class ProgressoRepository {
  const ProgressoRepository([this._db]);

  final LocalDatabase? _db;

  Future<ResultadoFase> concluir(String idFase, int mortes) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return ResultadoFase(mortes: mortes, moedas: 0);
    final moedas = await db.transaction((txn) async {
      final agora = DateTime.now().toUtc().toIso8601String();
      final atualizadas = await txn.update(
        'progresso',
        {'data': agora, 'quantidade_mortes': mortes},
        where: 'id_fase = ?',
        whereArgs: [idFase],
      );
      var ganhas = 0;
      if (atualizadas == 0) {
        await txn.insert('progresso', {'id_fase': idFase, 'data': agora, 'quantidade_mortes': mortes});
        await txn.rawUpdate('UPDATE perfil SET saldo = saldo + ?', [kMoedasPorFase]);
        ganhas = kMoedasPorFase;
      }
      await SyncPendenteRepository.marcar(txn, TipoPendente.progresso, idFase);
      return ganhas;
    });
    SyncPendenteRepository.avisar();
    return ResultadoFase(mortes: mortes, moedas: moedas);
  }

  Future<int?> mortes(String idFase) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final rows = await db.query('progresso', where: 'id_fase = ?', whereArgs: [idFase], limit: 1);
    return rows.isEmpty ? null : rows.first['quantidade_mortes'] as int?;
  }
}
