import 'dart:collection';
import 'dart:convert';

// `show`: sqflite also exports a class named Transaction (our model has that name).
import 'package:sqflite_common/sqlite_api.dart'
    show Batch, ConflictAlgorithm, Database;

import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';
import 'stored_object.dart';
import 'table_specs.dart';
import '../services/app_log.dart';

/// The app's SQLite database.
///
/// How it works
/// * Every record table is read into memory once, when the app starts, so
///   screens keep reading lists synchronously (no `await` in build code).
/// * Every change updates the in-memory list immediately and is written to
///   SQLite right away (write-through). SQLite is the single source of truth:
///   closing and reopening the database gives back exactly the same data.
/// * [batch] groups many changes into ONE SQLite transaction: they are all
///   saved or none are (restore, CSV import, "clear all data", transfers).
/// * The schema is versioned ([schemaVersion] + [upgradeSchema]) so future
///   features (new columns, new tables) can migrate existing data safely.
///
/// The database file itself is opened (and encrypted) by SecurityService;
/// this class only needs an open [Database].
class AppDatabase {
  AppDatabase._(this._db) {
    transactions = SqlTable<Transaction>(this, transactionSpec);
    categories = SqlTable<CategoryItem>(this, categorySpec);
    wallets = SqlTable<WalletItem>(this, walletSpec);
    debts = SqlTable<DebtItem>(this, debtSpec);
    payments = SqlTable<DebtPayment>(this, debtPaymentSpec);
    recurring = SqlTable<RecurringItem>(this, recurringSpec);
    goals = SqlTable<GoalItem>(this, goalSpec);
    templates = SqlTable<TemplateItem>(this, templateSpec);
    settings = SettingsTable(this);
  }

  /// Current schema version. Raise it and add a step to [upgradeSchema]
  /// whenever a table changes.
  static const int schemaVersion = 2;

  static AppDatabase? _instance;

  /// The open database. Throws if [attach] was not called yet.
  static AppDatabase get instance {
    final i = _instance;
    if (i == null) {
      throw StateError('AppDatabase is not open. Call AppDatabase.attach().');
    }
    return i;
  }

  static bool get isOpen => _instance != null;

  final Database _db;

  late final SqlTable<Transaction> transactions;
  late final SqlTable<CategoryItem> categories;
  late final SqlTable<WalletItem> wallets;
  late final SqlTable<DebtItem> debts;
  late final SqlTable<DebtPayment> payments;
  late final SqlTable<RecurringItem> recurring;
  late final SqlTable<GoalItem> goals;
  late final SqlTable<TemplateItem> templates;
  late final SettingsTable settings;

  /// The raw sqflite database (for the one-time Hive import and for tests).
  Database get rawDatabase => _db;

  // -------------------------------------------------------------------
  // Schema (pass these to openDatabase as onCreate / onUpgrade)
  // -------------------------------------------------------------------

  /// Creates every table of the current version.
  static Future<void> createSchema(Database db, int version) async {
    final b = db.batch();
    for (final spec in _specs) {
      b.execute(spec.createSql);
      for (final sql in spec.indexSql) {
        b.execute(sql);
      }
    }
    b.execute(createSettingsSql);
    b.execute(createMetaSql);
    await b.commit(noResult: true);
  }

  /// Moves an existing database to [newVersion], one version at a time.
  ///
  /// Add a new `if (oldVersion < N)` step for every future schema change.
  static Future<void> upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Version 2: recurring items can repeat "every N" days / weeks / months /
    // years. Existing rows keep their old schedule (every 1).
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE $kRecurringTable '
        'ADD COLUMN interval_count INTEGER NOT NULL DEFAULT 1',
      );
    }
  }

  /// The schema exactly as version 1 created it. Frozen on purpose: it is
  /// only used by tests to prove that an old database can be upgraded.
  static List<String> get createSchemaSqlForVersion1 => [
    for (final spec in _specs)
      if (spec.name == kRecurringTable)
        spec.createSql.replaceAll(
          '  interval_count INTEGER NOT NULL DEFAULT 1,\n',
          '',
        )
      else
        spec.createSql,
    createSettingsSql,
    createMetaSql,
  ];

  static List<TableSpec<StoredObject>> get _specs => [
    transactionSpec,
    categorySpec,
    walletSpec,
    debtSpec,
    debtPaymentSpec,
    recurringSpec,
    goalSpec,
    templateSpec,
  ];

  // -------------------------------------------------------------------
  // Opening / closing
  // -------------------------------------------------------------------

  /// Loads every table into memory and makes this the app's database.
  static Future<AppDatabase> attach(Database db) async {
    final store = AppDatabase._(db);
    await store.reload();
    _instance = store;
    return store;
  }

  /// Re-reads everything from SQLite. Used after a failed write (so memory
  /// never differs from the file) and by tests to simulate an app restart.
  Future<void> reload() async {
    // A short pause between tables lets the screen draw a frame, so the
    // start-up splash keeps moving while a large history is read.
    Future<void> breathe() => Future<void>.delayed(Duration.zero);
    await transactions._loadFromDisk();
    await breathe();
    await categories._loadFromDisk();
    await wallets._loadFromDisk();
    await breathe();
    await debts._loadFromDisk();
    await payments._loadFromDisk();
    await recurring._loadFromDisk();
    await breathe();
    await goals._loadFromDisk();
    await templates._loadFromDisk();
    await settings._loadFromDisk();
  }

  Future<void> close() async {
    if (identical(_instance, this)) _instance = null;
    await _db.close();
  }

  // -------------------------------------------------------------------
  // Meta values (migration flags etc.)
  // -------------------------------------------------------------------

  Future<String?> getMeta(String key) async {
    final rows = await _db.query(
      kMetaTable,
      where: 'key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    await _db.insert(kMetaTable, {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // -------------------------------------------------------------------
  // Health check
  // -------------------------------------------------------------------

  /// Looks for problems in the saved data. Read-only: it never changes
  /// anything. Duplicate ids are the reason `id` is not UNIQUE yet: if this
  /// reports 0 on real phones for a while, a UNIQUE index can be added in a
  /// schema upgrade.
  Future<DatabaseReport> checkHealth() async {
    Future<int> count(String sql) async {
      final rows = await _db.rawQuery(sql);
      return (rows.first.values.first as num).toInt();
    }

    final integrity = await _db.rawQuery('PRAGMA integrity_check');
    final sqliteOk =
        integrity.length == 1 && integrity.first.values.first == 'ok';

    final counts = <String, int>{};
    var duplicates = 0;
    for (final spec in _specs) {
      counts[spec.name] = await count('SELECT COUNT(*) FROM ${spec.name}');
      duplicates += await count(
        'SELECT COUNT(*) FROM (SELECT id FROM ${spec.name} '
        'GROUP BY id HAVING COUNT(*) > 1)',
      );
    }

    final orphans = await count(
      'SELECT COUNT(*) FROM $kDebtPaymentsTable '
      'WHERE debt_id NOT IN (SELECT id FROM $kDebtsTable)',
    );

    // transfer_out_<x> must have transfer_in_<x> and the other way round.
    final unpaired =
        await count(
          "SELECT COUNT(*) FROM $kTransactionsTable o "
          "WHERE o.id LIKE 'transfer_out_%' AND NOT EXISTS ("
          "SELECT 1 FROM $kTransactionsTable i "
          "WHERE i.id = 'transfer_in_' || substr(o.id, 14))",
        ) +
        await count(
          "SELECT COUNT(*) FROM $kTransactionsTable i "
          "WHERE i.id LIKE 'transfer_in_%' AND NOT EXISTS ("
          "SELECT 1 FROM $kTransactionsTable o "
          "WHERE o.id = 'transfer_out_' || substr(i.id, 13))",
        );

    return DatabaseReport(
      sqliteOk: sqliteOk,
      rowCounts: counts,
      duplicateIds: duplicates,
      orphanPayments: orphans,
      unpairedTransfers: unpaired,
    );
  }

  // -------------------------------------------------------------------
  // Writing
  // -------------------------------------------------------------------

  Batch? _scope;

  /// Runs [action] and saves every change it makes in ONE SQLite
  /// transaction. If [action] throws, nothing is written and the in-memory
  /// lists are restored from disk. Calls can be nested (the inner call joins
  /// the outer one).
  Future<T> batch<T>(Future<T> Function() action) async {
    if (_scope != null) return action();
    final b = _db.batch();
    _scope = b;
    try {
      final result = await action();
      _scope = null;
      await b.commit(noResult: true);
      return result;
    } catch (_) {
      _scope = null;
      await _reloadQuietly();
      rethrow;
    }
  }

  Future<void> _write(void Function(Batch b) fill) async {
    final scope = _scope;
    if (scope != null) {
      fill(scope);
      return;
    }
    final b = _db.batch();
    fill(b);
    try {
      await b.commit(noResult: true);
    } catch (_) {
      await _reloadQuietly();
      rethrow;
    }
  }

  Future<void> _reloadQuietly() async {
    try {
      await reload();
    } catch (e, s) {
      // Keep the original error; the next start reads the file anyway.
      AppLog.error('database reload after error', e, s);
    }
  }
}

/// Result of [AppDatabase.checkHealth].
class DatabaseReport {
  /// SQLite's own `PRAGMA integrity_check` said "ok".
  final bool sqliteOk;

  /// Rows per table.
  final Map<String, int> rowCounts;

  /// Number of ids that appear more than once (all record tables).
  final int duplicateIds;

  /// Debt payments whose debt no longer exists.
  final int orphanPayments;

  /// Transfers where only one side exists (this would break balances).
  final int unpairedTransfers;

  const DatabaseReport({
    required this.sqliteOk,
    required this.rowCounts,
    required this.duplicateIds,
    required this.orphanPayments,
    required this.unpairedTransfers,
  });

  bool get isHealthy =>
      sqliteOk &&
      duplicateIds == 0 &&
      orphanPayments == 0 &&
      unpairedTransfers == 0;
}

/// One record table. Reads are synchronous (from memory), writes go to SQLite.
///
/// The API intentionally looks like Hive's `Box` (`values`, `add`, `addAll`,
/// `putAll`, `clear`, `isEmpty`, ...) so the rest of the app stays unchanged.
class SqlTable<T extends StoredObject> implements StoredTable {
  SqlTable(this._owner, this.spec);

  final AppDatabase _owner;
  final TableSpec<T> spec;

  /// Ordered by key (insertion order).
  final List<T> _items = <T>[];
  int _nextKey = 1;

  /// All records in insertion order (a live read-only view).
  Iterable<T> get values => UnmodifiableListView<T>(_items);

  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;

  /// Stores a new record and returns its key.
  Future<int> add(T value) {
    final key = _attach(value);
    _items.add(value);
    return _owner
        ._write((b) {
          b.insert(spec.name, _row(value));
        })
        .then((_) => key);
  }

  /// Stores many records in one SQLite transaction.
  Future<Iterable<int>> addAll(Iterable<T> values) {
    final keys = <int>[];
    final rows = <Map<String, Object?>>[];
    for (final value in values) {
      keys.add(_attach(value));
      _items.add(value);
      rows.add(_row(value));
    }
    if (rows.isEmpty) return Future<Iterable<int>>.value(keys);
    return _owner
        ._write((b) {
          for (final row in rows) {
            b.insert(spec.name, row);
          }
        })
        .then((_) => keys);
  }

  /// Saves the current field values of records that are already stored.
  /// (The map keys are ignored; every record knows its own key.)
  Future<void> putAll(Map<dynamic, T> entries) {
    final rows = <Map<String, Object?>>[];
    for (final value in entries.values) {
      if (!identical(value.table, this) || value.key == null) {
        throw StateError('Cannot save an object that is not in this table.');
      }
      rows.add(_row(value));
    }
    if (rows.isEmpty) return Future<void>.value();
    return _owner._write((b) {
      for (final row in rows) {
        b.insert(spec.name, row, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Removes every record. Returns how many were removed.
  Future<int> clear() {
    final count = _items.length;
    for (final item in _items) {
      item.table = null;
      item.key = null;
    }
    _items.clear();
    return _owner
        ._write((b) {
          b.delete(spec.name);
        })
        .then((_) => count);
  }

  @override
  Future<void> saveObject(StoredObject object) {
    final value = object as T;
    return _owner._write((b) {
      b.insert(
        spec.name,
        _row(value),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> deleteObject(StoredObject object) {
    final key = object.key!;
    final index = _indexOfKey(key);
    if (index >= 0) _items.removeAt(index);
    object.table = null;
    object.key = null;
    return _owner._write((b) {
      b.delete(spec.name, where: 'seq = ?', whereArgs: [key]);
    });
  }

  // ----- internals -----

  Map<String, Object?> _row(T value) => <String, Object?>{
    'seq': value.key,
    ...spec.toRow(value),
  };

  int _attach(T value) {
    if (value.table != null) {
      throw StateError('This object is already stored. Add a copy instead.');
    }
    final key = _nextKey++;
    value.key = key;
    value.table = this;
    return key;
  }

  /// Binary search (keys are ascending).
  int _indexOfKey(int key) {
    var lo = 0;
    var hi = _items.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final k = _items[mid].key!;
      if (k == key) return mid;
      if (k < key) {
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return -1;
  }

  Future<void> _loadFromDisk() async {
    final rows = await _owner._db.query(spec.name, orderBy: 'seq ASC');
    for (final item in _items) {
      item.table = null;
      item.key = null;
    }
    _items.clear();
    var maxKey = 0;
    for (final row in rows) {
      final item = spec.fromRow(row);
      final key = (row['seq'] as num).toInt();
      item.key = key;
      item.table = this;
      _items.add(item);
      if (key > maxKey) maxKey = key;
    }
    _nextKey = maxKey + 1;
  }
}

/// The key/value settings (language, currency, budget cycle, ...).
///
/// Values are stored as JSON text, so booleans, numbers, strings, lists and
/// maps keep their type. Reads come from memory.
class SettingsTable {
  SettingsTable(this._owner);

  final AppDatabase _owner;
  final Map<String, Object?> _data = <String, Object?>{};

  /// Returns the stored value, or [defaultValue] when the key is missing.
  dynamic get(String key, {Object? defaultValue}) =>
      _data.containsKey(key) ? _data[key] : defaultValue;

  bool containsKey(String key) => _data.containsKey(key);

  Iterable<String> get keys => _data.keys;

  Future<void> put(String key, Object? value) {
    final encoded = jsonEncode(jsonSafe(value));
    // Keep exactly what a restart would read back (a private copy).
    _data[key] = jsonDecode(encoded);
    return _owner._write((b) {
      b.insert(kSettingsTable, {
        'key': key,
        'value': encoded,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> delete(String key) {
    _data.remove(key);
    return _owner._write((b) {
      b.delete(kSettingsTable, where: 'key = ?', whereArgs: [key]);
    });
  }

  Future<int> clear() {
    final count = _data.length;
    _data.clear();
    return _owner
        ._write((b) {
          b.delete(kSettingsTable);
        })
        .then((_) => count);
  }

  Future<void> _loadFromDisk() async {
    final rows = await _owner._db.query(kSettingsTable);
    _data.clear();
    for (final row in rows) {
      try {
        _data[row['key'] as String] = jsonDecode(row['value'] as String);
      } catch (e) {
        // A value that cannot be decoded is skipped (the default is used).
        AppLog.error('setting skipped: ${row['key']}', e);
      }
    }
  }
}

/// Turns a settings value into something `jsonEncode` accepts: map keys
/// become strings, sets become lists, dates become milliseconds.
Object? jsonSafe(Object? value) {
  if (value == null || value is bool || value is String) return value;
  if (value is num) return value;
  if (value is DateTime) return value.millisecondsSinceEpoch;
  if (value is Map) {
    return <String, Object?>{
      for (final e in value.entries) e.key.toString(): jsonSafe(e.value),
    };
  }
  if (value is Iterable) return [for (final e in value) jsonSafe(e)];
  return value.toString();
}
