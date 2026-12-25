import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../data/app_database.dart';
import '../data/legacy_hive_import.dart';

/// Opens the encrypted SQLite database (SQLCipher, AES-256).
///
/// * The key is generated once and kept in the platform keystore
///   (Android Keystore / iOS Keychain) via flutter_secure_storage.
/// * The first time the new version starts, the old Hive data is copied into
///   SQLite once ([LegacyHiveImport]). The Hive files are kept untouched as a
///   fallback copy.
/// * If the key is missing while the database file exists, the app stops with
///   a clear message instead of creating a new empty database. That would
///   make the existing data unreadable for good.
class SecurityService {
  SecurityService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _keyName = 'sqlite_encryption_key_v1';

  /// File name inside the app documents folder.
  static const String databaseFileName = 'expense_tracker.db';

  /// Opens the database, imports the old Hive data once, and installs it as
  /// [AppDatabase.instance].
  static Future<AppDatabase> openDatabaseEncrypted() async {
    final watch = Stopwatch()..start();
    // Debug builds print how long each start-up step takes.
    void mark(String step) {
      if (kDebugMode) {
        debugPrint('startup/db: $step at ${watch.elapsedMilliseconds} ms');
      }
    }

    final dir = (await getApplicationDocumentsDirectory()).path;
    final path = '$dir/$databaseFileName';
    mark('folder found');
    final key = await _loadOrCreateKey(path);
    mark('key read');

    final db = await openDatabase(
      path,
      password: key,
      version: AppDatabase.schemaVersion,
      onCreate: AppDatabase.createSchema,
      onUpgrade: AppDatabase.upgradeSchema,
    );
    mark('database opened (SQLCipher)');
    final store = await AppDatabase.attach(db);
    mark('tables loaded');
    try {
      await LegacyHiveImport.run(store);
    } catch (_) {
      await store.close();
      rethrow;
    }
    mark('legacy check done');
    return store;
  }

  static Future<String> _loadOrCreateKey(String dbPath) async {
    final stored = await _storage.read(key: _keyName);
    if (stored != null && stored.isNotEmpty) return stored;

    if (await File(dbPath).exists()) {
      throw StateError(
        'The database key was not found on this phone, so the database '
        'cannot be opened.',
      );
    }

    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = base64Url.encode(bytes);
    await _storage.write(key: _keyName, value: key);
    return key;
  }
}
