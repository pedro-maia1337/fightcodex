import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'local_database.dart';

enum TipoPendente { conquista, resposta, progresso }

class Pendente {
  const Pendente({required this.tipo, required this.chave, required this.versao});

  final TipoPendente tipo;
  final String chave;
  final int versao;
}

class SyncPendenteRepository {
  const SyncPendenteRepository([this._db]);

  final LocalDatabase? _db;

  static final ValueNotifier<int> mudancas = ValueNotifier(0);

  static void avisar() => mudancas.value++;

  static Future<void> marcar(DatabaseExecutor db, TipoPendente tipo, String chave) async {
    final atualizadas = await db.rawUpdate(
      'UPDATE sync_pendente SET versao = versao + 1 WHERE tipo = ? AND chave = ?',
      [tipo.name, chave],
    );
    if (atualizadas == 0) {
      await db.insert('sync_pendente', {'tipo': tipo.name, 'chave': chave});
    }
  }

  Future<List<Pendente>> findAll() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return const [];
    final rows = await db.query('sync_pendente', orderBy: 'rowid');
    final tipos = TipoPendente.values.asNameMap();
    return [
      for (final row in rows)
        if (tipos[row['tipo']] case final tipo?)
          Pendente(tipo: tipo, chave: row['chave']! as String, versao: row['versao']! as int),
    ];
  }

  Future<int> count() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return 0;
    final rows = await db.rawQuery('SELECT COUNT(*) AS total FROM sync_pendente');
    return (rows.first['total']! as num).toInt();
  }

  Future<void> concluir(Pendente pendente) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.delete(
      'sync_pendente',
      where: 'tipo = ? AND chave = ? AND versao = ?',
      whereArgs: [pendente.tipo.name, pendente.chave, pendente.versao],
    );
  }
}
