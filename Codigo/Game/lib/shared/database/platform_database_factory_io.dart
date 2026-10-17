import 'dart:io' show Platform;

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool get _isDesktopFfi => Platform.isWindows || Platform.isLinux;

DatabaseFactory? platformDatabaseFactory() {
  if (_isDesktopFfi) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return sqflite.databaseFactory;
}

Future<String> platformDatabasesPath(DatabaseFactory factory) async {
  if (_isDesktopFfi) return (await getApplicationSupportDirectory()).path;
  return factory.getDatabasesPath();
}
