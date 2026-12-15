import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_helper.dart';

abstract interface class AppSettingsRepository {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
}

class SqliteAppSettingsRepository implements AppSettingsRepository {
  SqliteAppSettingsRepository({DatabaseHelper? database})
    : _database = database ?? DatabaseHelper.instance;

  final DatabaseHelper _database;

  @override
  Future<String?> get(String key) => _database.getSetting(key);

  @override
  Future<void> set(String key, String value) =>
      _database.saveSetting(key, value);
}

final appSettingsRepositoryProvider = Provider<AppSettingsRepository>(
  (ref) => SqliteAppSettingsRepository(),
);
