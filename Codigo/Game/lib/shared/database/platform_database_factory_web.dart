import 'package:sqflite/sqflite.dart';

DatabaseFactory? platformDatabaseFactory() => null;

Future<String> platformDatabasesPath(DatabaseFactory factory) => factory.getDatabasesPath();
