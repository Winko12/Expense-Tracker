// Opens a real SQLite database (desktop engine) for tests.
import 'package:expense_tracker/data/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Opens (or creates) the database file at [path] and installs it as
/// `AppDatabase.instance`. Use `inMemoryDatabasePath` for a throw-away one.
Future<AppDatabase> openTestDatabase(String path) async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: AppDatabase.schemaVersion,
      onCreate: AppDatabase.createSchema,
      onUpgrade: AppDatabase.upgradeSchema,
    ),
  );
  return AppDatabase.attach(db);
}
