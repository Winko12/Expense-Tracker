import 'dart:convert';

import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../logic/recurring_math.dart';
import '../models/recurring_item.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';

/// Everything that is stored in a backup file.
class BackupData {
  final Map<String, dynamic> settings;
  final List<CategoryItem> categories;
  final List<WalletItem> wallets;
  final List<Transaction> transactions;
  final List<DebtItem> debts;
  final List<RecurringItem> recurring;
  final List<GoalItem> goals;
  final List<TemplateItem> templates;
  final List<DebtPayment> debtPayments;

  const BackupData({
    required this.settings,
    required this.categories,
    required this.wallets,
    required this.transactions,
    required this.debts,
    required this.recurring,
    this.goals = const [],
    this.templates = const [],
    this.debtPayments = const [],
  });
}

/// JSON <-> BackupData. Pure Dart, validates the file strictly so a wrong
/// file can never wipe the database.
class BackupCodec {
  const BackupCodec._();

  static const String formatName = 'expense_tracker';
  static const int version = 1;

  /// Settings that travel with a backup (device specific ones such as the
  /// app lock are intentionally left out).
  static const List<String> settingKeys = [
    'isBurmese',
    'currencySymbol',
    'savingsValue',
    'isSavingsPercentage',
    'reminderHour',
    'reminderMinute',
    'reminderEnabled',
    'budgetStartDateMs',
    'budgetDurationDays',
    'categoryBudgets',
    'categoryRollover',
    'savingsLog',
  ];

  static String encode(BackupData d, {DateTime? now}) {
    final map = <String, dynamic>{
      'app': formatName,
      'version': version,
      'exportedAt': (now ?? DateTime.now()).toIso8601String(),
      'settings': d.settings,
      'categories': [
        for (final c in d.categories)
          {'id': c.id, 'name': c.name, 'isExpense': c.isExpense},
      ],
      'wallets': [
        for (final w in d.wallets) {'id': w.id, 'name': w.name},
      ],
      'transactions': [
        for (final t in d.transactions)
          {
            'id': t.id,
            'title': t.title,
            'amount': t.amount,
            'date': t.date.toIso8601String(),
            'isExpense': t.isExpense,
            'category': t.category,
            'paymentMethod': t.paymentMethod,
            'isTransfer': t.isTransfer,
            'note': t.note,
          },
      ],
      'debts': [
        for (final x in d.debts)
          {
            'id': x.id,
            'personName': x.personName,
            'amount': x.amount,
            'date': x.date.toIso8601String(),
            'isOwedToMe': x.isOwedToMe,
            'isSettled': x.isSettled,
            'paymentMethod': x.paymentMethod,
            'settledDate': x.settledDate?.toIso8601String(),
            'dueDate': x.dueDate?.toIso8601String(),
            'note': x.note,
          },
      ],
      'debtPayments': [
        for (final p in d.debtPayments)
          {
            'id': p.id,
            'debtId': p.debtId,
            'amount': p.amount,
            'date': p.date.toIso8601String(),
            'paymentMethod': p.paymentMethod,
          },
      ],
      'recurring': [
        for (final r in d.recurring)
          {
            'id': r.id,
            'title': r.title,
            'amount': r.amount,
            'isExpense': r.isExpense,
            'category': r.category,
            'paymentMethod': r.paymentMethod,
            'frequency': r.frequency,
            'intervalCount': r.intervalCount,
            'startDate': r.startDate.toIso8601String(),
            'lastGenerated': r.lastGenerated?.toIso8601String(),
            'isActive': r.isActive,
          },
      ],
      'templates': [
        for (final x in d.templates)
          {
            'id': x.id,
            'title': x.title,
            'amount': x.amount,
            'isExpense': x.isExpense,
            'category': x.category,
            'paymentMethod': x.paymentMethod,
            'uses': x.uses,
          },
      ],
      'goals': [
        for (final g in d.goals)
          {
            'id': g.id,
            'name': g.name,
            'targetAmount': g.targetAmount,
            'savedAmount': g.savedAmount,
            'deadline': g.deadline?.toIso8601String(),
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  /// Throws [FormatException] for anything that is not a valid backup.
  static BackupData decode(String text) {
    Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const FormatException('Not JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Not a backup');
    }
    final Map<String, dynamic> root = decoded;
    if (root['app'] != formatName) {
      throw const FormatException('Not a backup of this app');
    }
    final v = root['version'];
    if (v is! int || v > version) {
      throw const FormatException('Unsupported version');
    }

    List<Map<String, dynamic>> list(String key) {
      final raw = root[key];
      if (raw == null) return const [];
      if (raw is! List) throw FormatException('Bad $key');
      return [
        for (final e in raw)
          if (e is Map<String, dynamic>)
            e
          else
            throw FormatException('Bad $key'),
      ];
    }

    return BackupData(
      settings: _settings(root['settings']),
      categories: [
        for (final m in list('categories'))
          CategoryItem(
            id: _str(m, 'id'),
            name: _str(m, 'name'),
            isExpense: _bool(m, 'isExpense'),
          ),
      ],
      wallets: [
        for (final m in list('wallets'))
          WalletItem(id: _str(m, 'id'), name: _str(m, 'name')),
      ],
      transactions: [
        for (final m in list('transactions'))
          Transaction(
            id: _str(m, 'id'),
            title: _str(m, 'title'),
            amount: _num(m, 'amount'),
            date: _date(m, 'date'),
            isExpense: _bool(m, 'isExpense'),
            category: _str(m, 'category'),
            paymentMethod: _str(m, 'paymentMethod'),
            isTransfer: m['isTransfer'] == true,
            note: m['note'] is String ? m['note'] as String : '',
          ),
      ],
      debts: [
        for (final m in list('debts'))
          DebtItem(
            id: _str(m, 'id'),
            personName: _str(m, 'personName'),
            amount: _num(m, 'amount'),
            date: _date(m, 'date'),
            isOwedToMe: _bool(m, 'isOwedToMe'),
            isSettled: m['isSettled'] == true,
            paymentMethod: _str(m, 'paymentMethod'),
            settledDate: m['settledDate'] == null
                ? null
                : _date(m, 'settledDate'),
            dueDate: m['dueDate'] == null ? null : _date(m, 'dueDate'),
            note: m['note'] is String ? m['note'] as String : '',
          ),
      ],
      debtPayments: [
        for (final m in list('debtPayments'))
          DebtPayment(
            id: _str(m, 'id'),
            debtId: _str(m, 'debtId'),
            amount: _num(m, 'amount'),
            date: _date(m, 'date'),
            paymentMethod: _str(m, 'paymentMethod'),
          ),
      ],
      recurring: [
        for (final m in list('recurring'))
          RecurringItem(
            id: _str(m, 'id'),
            title: _str(m, 'title'),
            amount: _num(m, 'amount'),
            isExpense: _bool(m, 'isExpense'),
            category: _str(m, 'category'),
            paymentMethod: _str(m, 'paymentMethod'),
            frequency: _int(m, 'frequency'),
            // older backups have no interval: that means every 1
            intervalCount: m['intervalCount'] is int
                ? RecurringMath.clampInterval(m['intervalCount'] as int)
                : 1,
            startDate: _date(m, 'startDate'),
            lastGenerated: m['lastGenerated'] == null
                ? null
                : _date(m, 'lastGenerated'),
            isActive: m['isActive'] != false,
          ),
      ],
      templates: [
        for (final m in list('templates'))
          TemplateItem(
            id: _str(m, 'id'),
            title: _str(m, 'title'),
            amount: _num(m, 'amount'),
            isExpense: _bool(m, 'isExpense'),
            category: _str(m, 'category'),
            paymentMethod: _str(m, 'paymentMethod'),
            uses: m['uses'] is int ? m['uses'] as int : 0,
          ),
      ],
      goals: [
        for (final m in list('goals'))
          GoalItem(
            id: _str(m, 'id'),
            name: _str(m, 'name'),
            targetAmount: _num(m, 'targetAmount'),
            savedAmount: _num(m, 'savedAmount'),
            deadline: m['deadline'] == null ? null : _date(m, 'deadline'),
          ),
      ],
    );
  }

  static Map<String, dynamic> _settings(Object? raw) {
    final out = <String, dynamic>{};
    if (raw is! Map) return out;
    for (final key in settingKeys) {
      if (!raw.containsKey(key)) continue;
      final value = raw[key];
      if (key == 'categoryRollover') {
        if (value is List) {
          out[key] = <String>[for (final e in value) e.toString()];
        }
      } else if (key == 'categoryBudgets') {
        if (value is Map) {
          out[key] = <String, double>{
            for (final e in value.entries)
              if (e.value is num) e.key.toString(): (e.value as num).toDouble(),
          };
        }
      } else if (key == 'savingsLog') {
        // cycle -> {total, parts: {goalId: amount}}
        if (value is Map) {
          final log = <String, Object?>{};
          for (final e in value.entries) {
            final entry = e.value;
            if (entry is! Map || entry['parts'] is! Map) continue;
            final parts = <String, double>{
              for (final p in (entry['parts'] as Map).entries)
                if (p.value is num)
                  p.key.toString(): (p.value as num).toDouble(),
            };
            log[e.key.toString()] = <String, Object?>{
              'total': parts.values.fold<double>(0, (a, b) => a + b),
              'parts': parts,
            };
          }
          out[key] = log;
        }
      } else if (value is bool || value is String) {
        out[key] = value;
      } else if (value is num) {
        // keep ints as ints (hours, ms) and doubles as doubles
        out[key] = (key == 'savingsValue') ? value.toDouble() : value.toInt();
      }
    }
    return out;
  }

  static String _str(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v is String) return v;
    throw FormatException('Bad field $k');
  }

  static double _num(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v is num) return v.toDouble();
    throw FormatException('Bad field $k');
  }

  static int _int(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v is int) return v;
    throw FormatException('Bad field $k');
  }

  static bool _bool(Map<String, dynamic> m, String k) {
    final v = m[k];
    if (v is bool) return v;
    throw FormatException('Bad field $k');
  }

  static DateTime _date(Map<String, dynamic> m, String k) {
    final v = m[k];
    final d = v is String ? DateTime.tryParse(v) : null;
    if (d == null) throw FormatException('Bad field $k');
    return d;
  }
}
