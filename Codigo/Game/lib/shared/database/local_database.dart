// Banco local SQLite (sqflite) para o jogo funcionar offline.

import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'platform_database_factory.dart';

const List<String> kMigrations = [
  'V1__create_perfil.sql',
  'V2__create_fase.sql',
  'V3__create_progresso.sql',
  'V4__create_item.sql',
  'V5__create_inventario.sql',
  'V6__create_conquista.sql',
  'V7__create_player_conquista.sql',
  'V8__create_npc.sql',
  'V9__create_quiz.sql',
  'V10__create_pergunta.sql',
  'V11__create_alternativa.sql',
  'V12__create_resposta.sql',
  'V13__insert_npc_max.sql',
  'V14__insert_perfil_default.sql',
  'V15__insert_npc_felipe_belem.sql',
  'V16__insert_conquista_arvore_binaria.sql',
  'V17__insert_npc_silvio.sql',
  'V18__alter_pergunta_explicacao.sql',
  'V19__insert_quiz_lista_encadeada.sql',
  'V20__insert_quiz_arvore_binaria.sql',
  'V21__insert_quiz_grafos.sql',
  'V22__insert_npc_ilo.sql',
  'V23__insert_quiz_fundamentos.sql',
  'V24__update_npc_posicoes.sql',
  'V25__create_sync_pendente.sql',
  'V26__insert_fase.sql',
  'V27__insert_conquista_lista_encadeada.sql',
  'V28__insert_fase_logica.sql',
  'V29__alter_fase_ordem.sql',
  'V30__insert_npc_ane.sql',
  'V31__insert_npcs_alunos.sql',
  'V32__update_pedro_and_insert_hector_pedro_augusto.sql',
  'V33__insert_npc_raphael_jamil.sql',
  'V34__insert_npc_lucas_coelho.sql',
  'V35__insert_period_achievements.sql',
  'V36__insert_conquista_logica.sql',
  'V37__repair_npc_raphael_jamil.sql',
  'V38__insert_quest_achievements.sql',
  'V39__dedupe_period_achievements.sql',
  'V40__rename_professor_felipe_belem.sql',
  'V41__insert_22_new_npcs.sql',
  'V42__update_student_full_names.sql',
  'V43__insert_matheus_magalhaes_and_yasmin_torres.sql',
  'V44__insert_conquista_easter_claude.sql',
  'V45__insert_new_easter_egg_achievements.sql',
];

const String _kMigrationsDir = 'assets/database/migrations/';
const String _kDefaultDatabaseName = 'fightcodex.db';

class LocalDatabase {
  LocalDatabase._();

  /// Banco já aberto, para os testes usarem um SQLite em memória.
  @visibleForTesting
  LocalDatabase.withDatabase(Database db) : _opening = Future.value(db);

  static final LocalDatabase instance = LocalDatabase._();

  static String databaseNameForSlot(int slot) => 'fightcodex_slot$slot.db';

  String _databaseName = _kDefaultDatabaseName;
  Future<Database?>? _opening;

  String get databaseName => _databaseName;

  Future<Database?> get database => _opening ??= _open();

  /// Troca o arquivo SQLite ativo (um banco isolado por slot de save).
  Future<void> useDatabase(String dbName) async {
    if (_databaseName == dbName && _opening != null) return;
    final previous = _opening;
    _opening = null;
    _databaseName = dbName;
    if (previous != null) {
      try {
        final db = await previous;
        await db?.close();
      } catch (_) {}
    }
  }

  /// Remove o arquivo SQLite de um slot (usado ao apagar um save ou iniciar novo jogo).
  Future<void> deleteDatabaseFile(String dbName) async {
    if (_databaseName == dbName) {
      final previous = _opening;
      _opening = null;
      if (previous != null) {
        try {
          final db = await previous;
          await db?.close();
        } catch (_) {}
      }
    }
    final factory = platformDatabaseFactory();
    if (factory == null) return;
    try {
      final path = p.join(await platformDatabasesPath(factory), dbName);
      await factory.deleteDatabase(path);
    } catch (e, st) {
      developer.log('Falha ao apagar o banco $dbName', name: 'LocalDatabase', error: e, stackTrace: st);
    }
  }

  Future<Database?> _open() async {
    final factory = platformDatabaseFactory();
    if (factory == null) {
      developer.log('SQLite indisponível nesta plataforma', name: 'LocalDatabase');
      return null;
    }
    try {
      final path = p.join(await platformDatabasesPath(factory), _databaseName);
      return await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: kMigrations.length,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, version) => migrate(db, 0, version),
          onUpgrade: migrate,
        ),
      );
    } catch (e, st) {
      developer.log('Falha ao abrir o banco', name: 'LocalDatabase', error: e, stackTrace: st);
      return null;
    }
  }

  @visibleForTesting
  static Future<void> migrate(Database db, int from, int to) async {
    for (var i = from; i < to; i++) {
      final sql = await rootBundle.loadString('$_kMigrationsDir${kMigrations[i]}');
      for (final statement in _splitStatements(sql)) {
        await db.execute(statement);
      }
    }
  }

  static Iterable<String> _splitStatements(String sql) => sql
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('--'))
      .join('\n')
      .split(';')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);
}
