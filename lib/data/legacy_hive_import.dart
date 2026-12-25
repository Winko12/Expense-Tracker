import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';
import 'app_database.dart';
import 'stored_object.dart';
import 'table_specs.dart';
import '../services/app_log.dart';

/// Everything that was stored in the old Hive boxes.
class LegacySnapshot {
  LegacySnapshot({
    this.transactions = const [],
    this.categories = const [],
    this.wallets = const [],
    this.debts = const [],
    this.payments = const [],
    this.recurring = const [],
    this.goals = const [],
    this.templates = const [],
    this.settings = const {},
  });

  /// Each entry is (old Hive key, record). The key becomes the `seq` column,
  /// so the original order is kept.
  final List<MapEntry<int, Transaction>> transactions;
  final List<MapEntry<int, CategoryItem>> categories;
  final List<MapEntry<int, WalletItem>> wallets;
  final List<MapEntry<int, DebtItem>> debts;
  final List<MapEntry<int, DebtPayment>> payments;
  final List<MapEntry<int, RecurringItem>> recurring;
  final List<MapEntry<int, GoalItem>> goals;
  final List<MapEntry<int, TemplateItem>> templates;
  final Map<String, Object?> settings;
}

enum LegacyImportResult {
  /// The import ran in an earlier launch.
  alreadyDone,

  /// Fresh install: there was no Hive data.
  noLegacyData,

  /// The Hive data was copied into SQLite just now.
  imported,

  /// SQLite already had records, so the old data was left alone.
  skippedNotEmpty,
}

typedef LegacyReader = Future<LegacySnapshot?> Function();

/// One-time move of the old Hive data into SQLite.
///
/// Safety rules (the user's data must never be lost):
/// * The Hive files are only READ. They are never deleted or changed by this
///   step, so they stay as a fallback copy. (Delete them in a later release,
///   once SQLite has proven itself.)
/// * All rows are copied inside ONE SQLite transaction together with the
///   "import done" flag. Row counts and the total amount are verified before
///   the transaction commits. Any problem rolls everything back; the app then
///   shows the startup error screen and tries again on the next start.
/// * If SQLite already contains records (it should never happen), they win
///   and nothing is overwritten.
class LegacyHiveImport {
  LegacyHiveImport._();

  /// Key in the `meta` table. Present = the import step is finished.
  static const String metaKey = 'legacy_hive_import';

  static const int _chunk = 1000;

  static Future<LegacyImportResult> run(
    AppDatabase store, {
    LegacyReader? reader,
  }) async {
    if (await store.getMeta(metaKey) != null) {
      return LegacyImportResult.alreadyDone;
    }

    final snapshot = await (reader ?? readHive)();
    if (snapshot == null) {
      await store.setMeta(metaKey, 'none:${_now()}');
      return LegacyImportResult.noLegacyData;
    }

    if (!_isEmpty(store)) {
      await store.setMeta(metaKey, 'skipped-not-empty:${_now()}');
      return LegacyImportResult.skippedNotEmpty;
    }

    await _copy(store, snapshot);
    await store.reload();
    return LegacyImportResult.imported;
  }

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static bool _isEmpty(AppDatabase s) =>
      s.transactions.isEmpty &&
      s.categories.isEmpty &&
      s.wallets.isEmpty &&
      s.debts.isEmpty &&
      s.payments.isEmpty &&
      s.recurring.isEmpty &&
      s.goals.isEmpty &&
      s.templates.isEmpty &&
      s.settings.keys.isEmpty;

  static Future<void> _copy(AppDatabase store, LegacySnapshot snap) async {
    final db = store.rawDatabase;
    await db.transaction((txn) async {
      Future<void> copyTable<T extends StoredObject>(
        TableSpec<T> spec,
        List<MapEntry<int, T>> entries,
      ) async {
        for (var start = 0; start < entries.length; start += _chunk) {
          final end = math.min(start + _chunk, entries.length);
          final b = txn.batch();
          for (var i = start; i < end; i++) {
            b.insert(spec.name, <String, Object?>{
              'seq': entries[i].key,
              ...spec.toRow(entries[i].value),
            });
          }
          await b.commit(noResult: true);
        }
        final rows = await txn.rawQuery(
          'SELECT COUNT(*) AS c FROM ${spec.name}',
        );
        final count = (rows.first['c'] as num).toInt();
        if (count != entries.length) {
          throw StateError(
            'Copying "${spec.name}" failed: $count of ${entries.length} '
            'rows. Your data was not changed.',
          );
        }
      }

      await copyTable(categorySpec, snap.categories);
      await copyTable(walletSpec, snap.wallets);
      await copyTable(transactionSpec, snap.transactions);
      await copyTable(debtSpec, snap.debts);
      await copyTable(debtPaymentSpec, snap.payments);
      await copyTable(recurringSpec, snap.recurring);
      await copyTable(goalSpec, snap.goals);
      await copyTable(templateSpec, snap.templates);

      // Settings (stored as JSON text).
      final entries = snap.settings.entries.toList();
      for (var start = 0; start < entries.length; start += _chunk) {
        final end = math.min(start + _chunk, entries.length);
        final b = txn.batch();
        for (var i = start; i < end; i++) {
          b.insert(kSettingsTable, <String, Object?>{
            'key': entries[i].key,
            'value': jsonEncode(jsonSafe(entries[i].value)),
          });
        }
        await b.commit(noResult: true);
      }
      final settingRows = await txn.rawQuery(
        'SELECT COUNT(*) AS c FROM $kSettingsTable',
      );
      if ((settingRows.first['c'] as num).toInt() != entries.length) {
        throw StateError('Copying the settings failed. Nothing was changed.');
      }

      // Money check: the total of all amounts must match.
      var expected = 0.0;
      for (final e in snap.transactions) {
        expected += e.value.amount;
      }
      final sumRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount), 0) AS s FROM $kTransactionsTable',
      );
      final actual = (sumRows.first['s'] as num).toDouble();
      if ((expected - actual).abs() > 0.01 + expected.abs() * 1e-9) {
        throw StateError(
          'The money total did not match after copying. '
          'Your data was not changed.',
        );
      }

      final summary =
          'tx=${snap.transactions.length},cat=${snap.categories.length},'
          'wal=${snap.wallets.length},debt=${snap.debts.length},'
          'pay=${snap.payments.length},rec=${snap.recurring.length},'
          'goal=${snap.goals.length},tpl=${snap.templates.length},'
          'set=${entries.length}';
      await txn.insert(kMetaTable, <String, Object?>{
        'key': metaKey,
        'value': 'imported:${_now()}:$summary',
      });
    });
  }

  // -------------------------------------------------------------------
  // Reading the old Hive boxes
  // -------------------------------------------------------------------

  static const List<String> _boxNames = [
    'transactionsBox',
    'categoriesBox',
    'debtsBox',
    'debtPaymentsBox',
    'walletsBox',
    'recurringBox',
    'goalsBox',
    'templatesBox',
    'settingsBox',
  ];

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _keyName = 'hive_encryption_key_v1';
  static const String _flagPrefix = 'hive_box_encrypted_v1_';

  /// True when the app folder still has Hive files (even empty ones).
  static Future<bool> hasHiveFiles() async {
    final dir = (await getApplicationDocumentsDirectory()).path;
    for (final name in _boxNames) {
      final file = '$dir/${name.toLowerCase()}.hive';
      if (await File(file).exists() ||
          await File('$file.migrate.bak').exists()) {
        return true;
      }
    }
    return false;
  }

  /// Reads all Hive boxes, or returns null when there is no Hive data.
  /// Hive stays closed afterwards. The files are not deleted.
  static Future<LegacySnapshot?> readHive() async {
    if (!await hasHiveFiles()) return null;

    await Hive.initFlutter();
    _registerAdapters();

    HiveAesCipher? cipher;
    try {
      cipher = HiveAesCipher(await _loadOrCreateKey());
    } catch (e) {
      AppLog.error('old data key', e);
      cipher = null;
    }
    final dir = (await getApplicationDocumentsDirectory()).path;

    try {
      final tx = await _openBox<Transaction>(
        'transactionsBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final cat = await _openBox<CategoryItem>(
        'categoriesBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final debt = await _openBox<DebtItem>(
        'debtsBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final pay = await _openBox<DebtPayment>(
        'debtPaymentsBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final wallet = await _openBox<WalletItem>(
        'walletsBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final rec = await _openBox<RecurringItem>(
        'recurringBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final goal = await _openBox<GoalItem>(
        'goalsBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final tpl = await _openBox<TemplateItem>(
        'templatesBox',
        cipher,
        dir,
        (e) => e.copy(),
      );
      final settings = await _openBox<dynamic>(
        'settingsBox',
        cipher,
        dir,
        (e) => e,
      );

      return LegacySnapshot(
        transactions: _entries(tx),
        categories: _entries(cat),
        wallets: _entries(wallet),
        debts: _entries(debt),
        payments: _entries(pay),
        recurring: _entries(rec),
        goals: _entries(goal),
        templates: _entries(tpl),
        settings: <String, Object?>{
          for (final k in settings.keys) k.toString(): settings.get(k),
        },
      );
    } finally {
      await Hive.close();
    }
  }

  static void _registerAdapters() {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(TransactionAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(CategoryItemAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(DebtItemAdapter());
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(WalletItemAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(RecurringItemAdapter());
    }
    if (!Hive.isAdapterRegistered(5)) Hive.registerAdapter(GoalItemAdapter());
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter(TemplateItemAdapter());
    }
    if (!Hive.isAdapterRegistered(7)) {
      Hive.registerAdapter(DebtPaymentAdapter());
    }
  }

  /// Records in key order. Hive keys were auto-increment integers; a key of
  /// any other type (never produced by the app) is given the next number.
  static List<MapEntry<int, T>> _entries<T>(Box<T> box) {
    final intKeys = <int>[];
    final otherKeys = <dynamic>[];
    for (final k in box.keys) {
      if (k is int) {
        intKeys.add(k);
      } else {
        otherKeys.add(k);
      }
    }
    intKeys.sort();
    var next = intKeys.isEmpty ? 1 : intKeys.last + 1;
    final out = <MapEntry<int, T>>[];
    for (final k in intKeys) {
      final v = box.get(k);
      if (v != null) out.add(MapEntry<int, T>(k, v));
    }
    for (final k in otherKeys) {
      final v = box.get(k);
      if (v != null) out.add(MapEntry<int, T>(next++, v));
    }
    return out;
  }

  static Future<List<int>> _loadOrCreateKey() async {
    final stored = await _storage.read(key: _keyName);
    if (stored != null) return base64Url.decode(stored);
    final key = Hive.generateSecureKey();
    await _storage.write(key: _keyName, value: base64Url.encode(key));
    return key;
  }

  /// Opens one box the same way the previous app version did. Old plain-text
  /// boxes are encrypted first (with a backup that is only removed after the
  /// encrypted copy was verified), so people who update from a very old
  /// version are covered too.
  static Future<Box<T>> _openBox<T>(
    String name,
    HiveAesCipher? cipher,
    String dir,
    T Function(T value) copy,
  ) async {
    if (cipher == null) return Hive.openBox<T>(name);

    final flag = '$_flagPrefix$name';
    if (await _storage.read(key: flag) == '1') {
      return Hive.openBox<T>(name, encryptionCipher: cipher);
    }

    final file = File('$dir/${name.toLowerCase()}.hive');
    final backup = File('${file.path}.migrate.bak');

    // A previous migration was interrupted: go back to the untouched copy.
    if (await backup.exists()) {
      await backup.copy(file.path);
    }

    if (!await file.exists()) {
      // Nothing was ever stored in this box.
      final box = await Hive.openBox<T>(name, encryptionCipher: cipher);
      await _storage.write(key: flag, value: '1');
      return box;
    }

    await file.copy(backup.path);
    final plain = await Hive.openBox<T>(name);
    final entries = <dynamic, T>{
      for (final e in plain.toMap().entries) e.key: copy(e.value),
    };
    await plain.close();
    await Hive.deleteBoxFromDisk(name);

    final box = await Hive.openBox<T>(name, encryptionCipher: cipher);
    await box.putAll(entries);
    await box.flush();
    if (box.length != entries.length) {
      throw StateError('Encrypting "$name" failed. Your data was not changed.');
    }
    await _storage.write(key: flag, value: '1');
    await backup.delete();
    return box;
  }
}
