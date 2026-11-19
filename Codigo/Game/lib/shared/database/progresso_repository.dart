import 'local_database.dart';
import 'sync_pendente_repository.dart';

const int kMoedasPorFase = 50;

class ResultadoFase {
  const ResultadoFase({required this.mortes, required this.moedas, this.areaLiberada});

  final int mortes;
  final int moedas;

  final String? areaLiberada;

  bool get primeiraVez => moedas > 0;

  ResultadoFase comAreaLiberada(String? area) =>
      ResultadoFase(mortes: mortes, moedas: moedas, areaLiberada: area);
}

typedef FaseDaCampanha = ({String id, String nome, int ordem, bool concluida});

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

  Future<List<FaseDaCampanha>?> campanha() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final rows = await db.rawQuery(
      'SELECT f.id, f.nome, f.ordem, p.id_fase IS NOT NULL AS concluida '
      'FROM fase f LEFT JOIN progresso p ON p.id_fase = f.id '
      'WHERE f.ordem IS NOT NULL AND f.ordem > 0 ORDER BY f.ordem',
    );
    return [
      for (final row in rows)
        (
          id: row['id']! as String,
          nome: row['nome']! as String,
          ordem: (row['ordem']! as num).toInt(),
          concluida: (row['concluida']! as num) != 0,
        ),
    ];
  }
}
