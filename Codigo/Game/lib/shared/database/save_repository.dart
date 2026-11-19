import 'package:flutter/foundation.dart';

import 'local_database.dart';
import 'progresso_repository.dart';
import 'sync_pendente_repository.dart';

typedef ProgressoRemoto = ({String idFase, String nomeFase, String? data, int quantidadeMortes});
typedef InventarioRemoto = ({String idItem, String nome, String tipo, int valor, String? dataCompra});
typedef FaseRemota = ({String id, String nome, int ordem});

class SaveRemoto {
  const SaveRemoto({
    required this.nome,
    required this.saldo,
    required this.conquistas,
    required this.respostas,
    required this.progressos,
    required this.inventario,
  });

  final String nome;
  final int saldo;

  final Map<String, String?> conquistas;

  final Map<String, String> respostas;

  final List<ProgressoRemoto> progressos;
  final List<InventarioRemoto> inventario;
}

class SaveRepository {
  const SaveRepository([this._db]);

  final LocalDatabase? _db;

  static final ValueNotifier<int> aplicado = ValueNotifier(0);

  Future<void> aplicarCampanha(List<FaseRemota> fases) async {
    if (fases.isEmpty) return;
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.transaction((txn) async {
      for (final fase in fases) {
        await txn.rawInsert('INSERT OR IGNORE INTO fase (id, nome) VALUES (?, ?)', [fase.id, fase.nome]);
        await txn.update('fase', {'nome': fase.nome, 'ordem': fase.ordem}, where: 'id = ?', whereArgs: [fase.id]);
      }
    });
  }

  Future<Map<String, int>> ordemDasFases() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return const {};
    final rows = await db.query('fase', columns: ['id', 'ordem'], where: 'ordem IS NOT NULL');
    return {for (final row in rows) row['id']! as String: (row['ordem']! as num).toInt()};
  }

  Future<bool> conquistaDesbloqueada(String idConquista) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return false;
    final rows = await db.query('player_conquista', where: 'id_conquista = ?', whereArgs: [idConquista], limit: 1);
    return rows.isNotEmpty;
  }

  Future<String?> alternativaRespondida(String idPergunta) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return null;
    final rows = await db.query('resposta', where: 'id_pergunta = ?', whereArgs: [idPergunta], limit: 1);
    return rows.isEmpty ? null : rows.first['id_alternativa'] as String?;
  }

  Future<int?> mortesNaFase(String idFase) => ProgressoRepository(_db).mortes(idFase);

  Future<void> marcarTudoParaEnvio() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.transaction((txn) async {
      for (final row in await txn.query('player_conquista', columns: ['id_conquista'])) {
        await SyncPendenteRepository.marcar(txn, TipoPendente.conquista, row['id_conquista']! as String);
      }
      for (final row in await txn.query('resposta', columns: ['id_pergunta'])) {
        await SyncPendenteRepository.marcar(txn, TipoPendente.resposta, row['id_pergunta']! as String);
      }
      for (final row in await txn.query('progresso', columns: ['id_fase'])) {
        await SyncPendenteRepository.marcar(txn, TipoPendente.progresso, row['id_fase']! as String);
      }
    });
  }

  Future<void> limpar() async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.transaction((txn) async {
      for (final tabela in const ['player_conquista', 'resposta', 'progresso', 'inventario', 'sync_pendente']) {
        await txn.delete(tabela);
      }
      await txn.update('perfil', {'nome': 'Jogador', 'saldo': 0});
    });
    aplicado.value++;
  }

  Future<void> aplicar(SaveRemoto remoto) async {
    final db = await (_db ?? LocalDatabase.instance).database;
    if (db == null) return;
    await db.transaction((txn) async {
      final pendentes = {for (final tipo in TipoPendente.values) tipo: <String>{}};
      for (final row in await txn.query('sync_pendente')) {
        final tipo = TipoPendente.values.asNameMap()[row['tipo']];
        if (tipo != null) pendentes[tipo]!.add(row['chave']! as String);
      }
      final conquistasPendentes = pendentes[TipoPendente.conquista]!;
      final respostasPendentes = pendentes[TipoPendente.resposta]!;
      final progressosPendentes = pendentes[TipoPendente.progresso]!;

      final fasesRemotas = {for (final p in remoto.progressos) p.idFase};
      final locais = await txn.query('progresso', columns: ['id_fase']);
      final aCreditar = locais
          .map((row) => row['id_fase']! as String)
          .where((id) => progressosPendentes.contains(id) && !fasesRemotas.contains(id))
          .length;
      await txn.update('perfil', {'nome': remoto.nome, 'saldo': remoto.saldo + aCreditar * kMoedasPorFase});

      for (final row in await txn.query('player_conquista', columns: ['id_conquista'])) {
        final id = row['id_conquista']! as String;
        if (!conquistasPendentes.contains(id) && !remoto.conquistas.containsKey(id)) {
          await txn.delete('player_conquista', where: 'id_conquista = ?', whereArgs: [id]);
        }
      }
      for (final MapEntry(key: id, value: data) in remoto.conquistas.entries) {
        if (conquistasPendentes.contains(id)) continue;
        await txn.rawInsert(
          'INSERT OR REPLACE INTO player_conquista (id_conquista, data) SELECT id, ? FROM conquista WHERE id = ?',
          [_utc(data), id],
        );
      }

      for (final row in await txn.query('resposta', columns: ['id_pergunta'])) {
        final id = row['id_pergunta']! as String;
        if (!respostasPendentes.contains(id) && !remoto.respostas.containsKey(id)) {
          await txn.delete('resposta', where: 'id_pergunta = ?', whereArgs: [id]);
        }
      }
      for (final MapEntry(key: pergunta, value: alternativa) in remoto.respostas.entries) {
        if (respostasPendentes.contains(pergunta)) continue;
        await txn.rawInsert(
          'INSERT OR REPLACE INTO resposta (id_pergunta, id_alternativa) '
          'SELECT id_pergunta, id FROM alternativa WHERE id = ? AND id_pergunta = ?',
          [alternativa, pergunta],
        );
      }

      for (final row in locais) {
        final id = row['id_fase']! as String;
        if (!progressosPendentes.contains(id) && !fasesRemotas.contains(id)) {
          await txn.delete('progresso', where: 'id_fase = ?', whereArgs: [id]);
        }
      }
      for (final p in remoto.progressos) {
        if (progressosPendentes.contains(p.idFase)) continue;
        await txn.rawInsert('INSERT OR IGNORE INTO fase (id, nome) VALUES (?, ?)', [p.idFase, p.nomeFase]);
        await txn.rawInsert(
          'INSERT OR REPLACE INTO progresso (id_fase, data, quantidade_mortes) VALUES (?, ?, ?)',
          [p.idFase, _utc(p.data), p.quantidadeMortes],
        );
      }

      await txn.delete('inventario');
      for (final i in remoto.inventario) {
        await txn.rawInsert(
          'INSERT OR IGNORE INTO item (id, nome, tipo, valor) VALUES (?, ?, ?, ?)',
          [i.idItem, i.nome, i.tipo, i.valor],
        );
        await txn.update('item', {'nome': i.nome, 'tipo': i.tipo, 'valor': i.valor}, where: 'id = ?', whereArgs: [i.idItem]);
        await txn.insert('inventario', {'id_item': i.idItem, 'data_compra': _utc(i.dataCompra)});
      }
    });
    aplicado.value++;
  }

  static String _utc(String? iso) =>
      (DateTime.tryParse(iso ?? '') ?? DateTime.now()).toUtc().toIso8601String();
}
