import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../data/app_database.dart';
import '../logic/csv_import.dart';
import '../logic/money.dart';
import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';
import '../providers/expense_provider.dart';
import 'backup_codec.dart';

class ImportSummary {
  final int imported;
  final int skipped;
  const ImportSummary(this.imported, this.skipped);
}

/// Reads / writes the database for backup, restore and CSV import.
class BackupService {
  BackupService._();

  static SqlTable<Transaction> get _tx => AppDatabase.instance.transactions;
  static SqlTable<CategoryItem> get _cat => AppDatabase.instance.categories;
  static SqlTable<DebtItem> get _debt => AppDatabase.instance.debts;
  static SqlTable<WalletItem> get _wallet => AppDatabase.instance.wallets;
  static SqlTable<RecurringItem> get _rec => AppDatabase.instance.recurring;
  static SqlTable<GoalItem> get _goal => AppDatabase.instance.goals;
  static SqlTable<DebtPayment> get _payment => AppDatabase.instance.payments;
  static SqlTable<TemplateItem> get _template => AppDatabase.instance.templates;
  static SettingsTable get _settings => AppDatabase.instance.settings;

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Writes a full JSON backup into the temp folder and returns the file.
  static Future<File> createBackupFile() async {
    final settings = <String, dynamic>{};
    for (final key in BackupCodec.settingKeys) {
      if (_settings.containsKey(key)) settings[key] = _settings.get(key);
    }
    final json = BackupCodec.encode(
      BackupData(
        settings: settings,
        categories: _cat.values.toList(),
        wallets: _wallet.values.toList(),
        transactions: _tx.values.toList(),
        debts: _debt.values.toList(),
        recurring: _rec.values.toList(),
        goals: _goal.values.toList(),
        templates: _template.values.toList(),
        debtPayments: _payment.values.toList(),
      ),
    );
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}${_two(now.month)}${_two(now.day)}_${_two(now.hour)}${_two(now.minute)}';
    final file = File('${dir.path}/expense_tracker_backup_$stamp.json');
    return file.writeAsString(json, flush: true);
  }

  /// Lets the user pick a file and returns its text (null = cancelled).
  static Future<String?> pickTextFile() async {
    final picked = await FilePicker.pickFile();
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    var text = utf8.decode(bytes, allowMalformed: true);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    return text;
  }

  /// Applies a backup. [replace] wipes the current data first, otherwise
  /// only items that do not exist yet are added.
  static Future<ImportSummary> restore(
    BackupData data, {
    required bool replace,
    required ExpenseProvider provider,
  }) async {
    var imported = 0;
    var skipped = 0;

    // One SQLite transaction: the whole restore is saved or nothing is
    // (a crash half way can no longer leave a wiped, half-filled database).
    await AppDatabase.instance.batch(() async {
      if (replace) {
        await _tx.clear();
        await _debt.clear();
        await _rec.clear();
        await _goal.clear();
        await _template.clear();
        await _payment.clear();
        await _cat.clear();
        await _wallet.clear();
        await _cat.addAll(data.categories.map((e) => e.copy()));
        await _wallet.addAll(data.wallets.map((e) => e.copy()));
        await _tx.addAll(data.transactions.map((e) => e.copy()));
        await _debt.addAll(data.debts.map((e) => e.copy()));
        await _rec.addAll(data.recurring.map((e) => e.copy()));
        await _goal.addAll(data.goals.map((e) => e.copy()));
        await _template.addAll(data.templates.map((e) => e.copy()));
        await _payment.addAll(data.debtPayments.map((e) => e.copy()));
        for (final entry in data.settings.entries) {
          await _settings.put(entry.key, entry.value);
        }
        imported =
            data.categories.length +
            data.wallets.length +
            data.transactions.length +
            data.debts.length +
            data.recurring.length +
            data.goals.length +
            data.templates.length +
            data.debtPayments.length;
      } else {
        final catKeys = _cat.values
            .map((c) => '${c.isExpense}|${c.name.toLowerCase()}')
            .toSet();
        for (final c in data.categories) {
          if (catKeys.add('${c.isExpense}|${c.name.toLowerCase()}')) {
            await _cat.add(c.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final walletNames = _wallet.values
            .map((w) => w.name.toLowerCase())
            .toSet();
        for (final w in data.wallets) {
          if (walletNames.add(w.name.toLowerCase())) {
            await _wallet.add(w.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final txIds = _tx.values.map((t) => t.id).toSet();
        for (final t in data.transactions) {
          if (txIds.add(t.id)) {
            await _tx.add(t.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final debtIds = _debt.values.map((d) => d.id).toSet();
        for (final d in data.debts) {
          if (debtIds.add(d.id)) {
            await _debt.add(d.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final recIds = _rec.values.map((r) => r.id).toSet();
        for (final r in data.recurring) {
          if (recIds.add(r.id)) {
            await _rec.add(r.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final goalIds = _goal.values.map((g) => g.id).toSet();
        for (final g in data.goals) {
          if (goalIds.add(g.id)) {
            await _goal.add(g.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final paymentIds = _payment.values.map((x) => x.id).toSet();
        for (final x in data.debtPayments) {
          if (paymentIds.add(x.id)) {
            await _payment.add(x.copy());
            imported++;
          } else {
            skipped++;
          }
        }
        final templateIds = _template.values.map((x) => x.id).toSet();
        for (final x in data.templates) {
          if (templateIds.add(x.id)) {
            await _template.add(x.copy());
            imported++;
          } else {
            skipped++;
          }
        }
      }
    });

    provider.reloadAll();
    return ImportSummary(imported, skipped);
  }

  /// Imports transactions from a parsed CSV. Rows that already exist (same
  /// day, title, amount, wallet and type) are skipped. Unknown categories and
  /// wallets are created.
  static Future<ImportSummary> importCsv(
    CsvImportResult parsed,
    ExpenseProvider provider,
  ) async {
    String day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
    String sig(
      DateTime d,
      String title,
      double amount,
      String wallet,
      bool e,
    ) => '${day(d)}|$title|${roundMoney(amount)}|$wallet|$e';

    final existing = _tx.values
        .map(
          (t) => sig(t.date, t.title, t.amount, t.paymentMethod, t.isExpense),
        )
        .toSet();
    final catKeys = _cat.values
        .map((c) => '${c.isExpense}|${c.name.toLowerCase()}')
        .toSet();
    final walletNames = _wallet.values.map((w) => w.name.toLowerCase()).toSet();

    var imported = 0;
    var skipped = parsed.invalidRows;
    await AppDatabase.instance.batch(() async {
      for (final row in parsed.rows) {
        final key = sig(
          row.date,
          row.title,
          row.amount,
          row.wallet,
          row.isExpense,
        );
        if (!existing.add(key)) {
          skipped++;
          continue;
        }
        if (catKeys.add('${row.isExpense}|${row.category.toLowerCase()}')) {
          await _cat.add(
            CategoryItem(
              id: newId(),
              name: row.category,
              isExpense: row.isExpense,
            ),
          );
        }
        if (walletNames.add(row.wallet.toLowerCase())) {
          await _wallet.add(WalletItem(id: newId(), name: row.wallet));
        }
        await _tx.add(
          Transaction(
            id: newId(),
            title: row.title,
            amount: row.amount,
            date: row.date,
            isExpense: row.isExpense,
            category: row.category,
            paymentMethod: row.wallet,
            note: row.note,
          ),
        );
        imported++;
      }
    });

    provider.reloadAll();
    return ImportSummary(imported, skipped);
  }
}
