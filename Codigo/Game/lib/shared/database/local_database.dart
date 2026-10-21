// Banco local SQLite (sqflite) para o jogo funcionar offline.

import 'dart:developer' as developer;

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
  'V15__insert_npc_theldo.sql',
  'V16__insert_conquista_arvore_binaria.sql',
  'V17__insert_npc_silvio.sql',
];

const String _kMigrationsDir = 'assets/database/migrations/';
const String _kDatabaseName = 'fightcodex.db';

class LocalDatabase {
  LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  Future<Database?>? _opening;

  Future<Database?> get database => _opening ??= _open();

  Future<Database?> _open() async {
    final factory = platformDatabaseFactory();
    if (factory == null) {
      developer.log('SQLite indisponível nesta plataforma', name: 'LocalDatabase');
      return null;
    }
    try {
      final path = p.join(await platformDatabasesPath(factory), _kDatabaseName);
      return await factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: kMigrations.length,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, version) => _migrate(db, 0, version),
          onUpgrade: _migrate,
        ),
      );
    } catch (e, st) {
      developer.log('Falha ao abrir o banco', name: 'LocalDatabase', error: e, stackTrace: st);
      return null;
    }
  }

  static Future<void> _migrate(Database db, int from, int to) async {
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
