import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import 'stored_object.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';

/// Describes how one model class is stored in one SQLite table.
///
/// Every table has an integer primary key `seq`. It keeps the insertion order
/// of the old Hive boxes (Hive keys were auto-increment integers), so lists
/// that are shown "in the order they were created" look exactly as before.
/// The model's own `id` column is indexed but deliberately NOT unique: old
/// data was never checked for duplicates and a UNIQUE constraint could make
/// the first migration fail. Add it later, after the data has been audited.
class TableSpec<T extends StoredObject> {
  final String name;

  /// CREATE TABLE statement (must contain the `seq` primary key).
  final String createSql;

  /// CREATE INDEX statements.
  final List<String> indexSql;

  /// Column values of a record, without `seq`.
  final Map<String, Object?> Function(T value) toRow;

  /// Builds a record from a row (the caller sets key / table afterwards).
  final T Function(Map<String, Object?> row) fromRow;

  const TableSpec({
    required this.name,
    required this.createSql,
    required this.indexSql,
    required this.toRow,
    required this.fromRow,
  });
}

// ---------- row helpers ----------
int _i(bool v) => v ? 1 : 0;
bool _b(Object? v) => v is num ? v != 0 : v == true;
double _d(Object? v) => (v as num).toDouble();
int _n(Object? v) => (v as num).toInt();
int? _ms(DateTime? v) => v?.millisecondsSinceEpoch;
DateTime _dt(Object? v) => DateTime.fromMillisecondsSinceEpoch(_n(v));
DateTime? _dtOrNull(Object? v) => v == null ? null : _dt(v);

const String kTransactionsTable = 'transactions';
const String kCategoriesTable = 'categories';
const String kWalletsTable = 'wallets';
const String kDebtsTable = 'debts';
const String kDebtPaymentsTable = 'debt_payments';
const String kRecurringTable = 'recurring_items';
const String kGoalsTable = 'goals';
const String kTemplatesTable = 'templates';
const String kSettingsTable = 'settings';
const String kMetaTable = 'meta';

final TableSpec<Transaction> transactionSpec = TableSpec<Transaction>(
  name: kTransactionsTable,
  createSql:
      '''
CREATE TABLE $kTransactionsTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  title TEXT NOT NULL,
  amount REAL NOT NULL,
  date_ms INTEGER NOT NULL,
  is_expense INTEGER NOT NULL,
  category TEXT NOT NULL,
  payment_method TEXT NOT NULL,
  is_transfer INTEGER NOT NULL DEFAULT 0,
  note TEXT NOT NULL DEFAULT '',
  receipt_path TEXT
)''',
  indexSql: [
    'CREATE INDEX idx_transactions_date ON $kTransactionsTable(date_ms)',
    'CREATE INDEX idx_transactions_id ON $kTransactionsTable(id)',
    'CREATE INDEX idx_transactions_category ON $kTransactionsTable(category)',
    'CREATE INDEX idx_transactions_wallet ON $kTransactionsTable(payment_method)',
  ],
  toRow: (t) => {
    'id': t.id,
    'title': t.title,
    'amount': t.amount,
    'date_ms': _ms(t.date),
    'is_expense': _i(t.isExpense),
    'category': t.category,
    'payment_method': t.paymentMethod,
    'is_transfer': _i(t.isTransfer),
    'note': t.note,
    'receipt_path': t.receiptPath,
  },
  fromRow: (r) => Transaction(
    id: r['id'] as String,
    title: r['title'] as String,
    amount: _d(r['amount']),
    date: _dt(r['date_ms']),
    isExpense: _b(r['is_expense']),
    category: r['category'] as String,
    paymentMethod: r['payment_method'] as String,
    isTransfer: _b(r['is_transfer']),
    note: (r['note'] as String?) ?? '',
    receiptPath: r['receipt_path'] as String?,
  ),
);

final TableSpec<CategoryItem> categorySpec = TableSpec<CategoryItem>(
  name: kCategoriesTable,
  createSql:
      '''
CREATE TABLE $kCategoriesTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  name TEXT NOT NULL,
  is_expense INTEGER NOT NULL
)''',
  indexSql: ['CREATE INDEX idx_categories_id ON $kCategoriesTable(id)'],
  toRow: (c) => {'id': c.id, 'name': c.name, 'is_expense': _i(c.isExpense)},
  fromRow: (r) => CategoryItem(
    id: r['id'] as String,
    name: r['name'] as String,
    isExpense: _b(r['is_expense']),
  ),
);

final TableSpec<WalletItem> walletSpec = TableSpec<WalletItem>(
  name: kWalletsTable,
  createSql:
      '''
CREATE TABLE $kWalletsTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  name TEXT NOT NULL
)''',
  indexSql: ['CREATE INDEX idx_wallets_id ON $kWalletsTable(id)'],
  toRow: (w) => {'id': w.id, 'name': w.name},
  fromRow: (r) => WalletItem(id: r['id'] as String, name: r['name'] as String),
);

final TableSpec<DebtItem> debtSpec = TableSpec<DebtItem>(
  name: kDebtsTable,
  createSql:
      '''
CREATE TABLE $kDebtsTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  person_name TEXT NOT NULL,
  amount REAL NOT NULL,
  date_ms INTEGER NOT NULL,
  is_owed_to_me INTEGER NOT NULL,
  is_settled INTEGER NOT NULL DEFAULT 0,
  payment_method TEXT NOT NULL,
  settled_date_ms INTEGER,
  due_date_ms INTEGER,
  note TEXT NOT NULL DEFAULT ''
)''',
  indexSql: ['CREATE INDEX idx_debts_id ON $kDebtsTable(id)'],
  toRow: (d) => {
    'id': d.id,
    'person_name': d.personName,
    'amount': d.amount,
    'date_ms': _ms(d.date),
    'is_owed_to_me': _i(d.isOwedToMe),
    'is_settled': _i(d.isSettled),
    'payment_method': d.paymentMethod,
    'settled_date_ms': _ms(d.settledDate),
    'due_date_ms': _ms(d.dueDate),
    'note': d.note,
  },
  fromRow: (r) => DebtItem(
    id: r['id'] as String,
    personName: r['person_name'] as String,
    amount: _d(r['amount']),
    date: _dt(r['date_ms']),
    isOwedToMe: _b(r['is_owed_to_me']),
    isSettled: _b(r['is_settled']),
    paymentMethod: r['payment_method'] as String,
    settledDate: _dtOrNull(r['settled_date_ms']),
    dueDate: _dtOrNull(r['due_date_ms']),
    note: (r['note'] as String?) ?? '',
  ),
);

final TableSpec<DebtPayment> debtPaymentSpec = TableSpec<DebtPayment>(
  name: kDebtPaymentsTable,
  createSql:
      '''
CREATE TABLE $kDebtPaymentsTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  debt_id TEXT NOT NULL,
  amount REAL NOT NULL,
  date_ms INTEGER NOT NULL,
  payment_method TEXT NOT NULL
)''',
  indexSql: [
    'CREATE INDEX idx_debt_payments_id ON $kDebtPaymentsTable(id)',
    'CREATE INDEX idx_debt_payments_debt ON $kDebtPaymentsTable(debt_id)',
  ],
  toRow: (p) => {
    'id': p.id,
    'debt_id': p.debtId,
    'amount': p.amount,
    'date_ms': _ms(p.date),
    'payment_method': p.paymentMethod,
  },
  fromRow: (r) => DebtPayment(
    id: r['id'] as String,
    debtId: r['debt_id'] as String,
    amount: _d(r['amount']),
    date: _dt(r['date_ms']),
    paymentMethod: r['payment_method'] as String,
  ),
);

final TableSpec<RecurringItem> recurringSpec = TableSpec<RecurringItem>(
  name: kRecurringTable,
  createSql:
      '''
CREATE TABLE $kRecurringTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  title TEXT NOT NULL,
  amount REAL NOT NULL,
  is_expense INTEGER NOT NULL,
  category TEXT NOT NULL,
  payment_method TEXT NOT NULL,
  frequency INTEGER NOT NULL,
  interval_count INTEGER NOT NULL DEFAULT 1,
  start_date_ms INTEGER NOT NULL,
  last_generated_ms INTEGER,
  is_active INTEGER NOT NULL DEFAULT 1
)''',
  indexSql: ['CREATE INDEX idx_recurring_id ON $kRecurringTable(id)'],
  toRow: (r) => {
    'id': r.id,
    'title': r.title,
    'amount': r.amount,
    'is_expense': _i(r.isExpense),
    'category': r.category,
    'payment_method': r.paymentMethod,
    'frequency': r.frequency,
    'interval_count': r.intervalCount,
    'start_date_ms': _ms(r.startDate),
    'last_generated_ms': _ms(r.lastGenerated),
    'is_active': _i(r.isActive),
  },
  fromRow: (r) => RecurringItem(
    id: r['id'] as String,
    title: r['title'] as String,
    amount: _d(r['amount']),
    isExpense: _b(r['is_expense']),
    category: r['category'] as String,
    paymentMethod: r['payment_method'] as String,
    frequency: _n(r['frequency']),
    intervalCount: r['interval_count'] == null ? 1 : _n(r['interval_count']),
    startDate: _dt(r['start_date_ms']),
    lastGenerated: _dtOrNull(r['last_generated_ms']),
    isActive: _b(r['is_active']),
  ),
);

final TableSpec<GoalItem> goalSpec = TableSpec<GoalItem>(
  name: kGoalsTable,
  createSql:
      '''
CREATE TABLE $kGoalsTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  name TEXT NOT NULL,
  target_amount REAL NOT NULL,
  saved_amount REAL NOT NULL DEFAULT 0,
  deadline_ms INTEGER
)''',
  indexSql: ['CREATE INDEX idx_goals_id ON $kGoalsTable(id)'],
  toRow: (g) => {
    'id': g.id,
    'name': g.name,
    'target_amount': g.targetAmount,
    'saved_amount': g.savedAmount,
    'deadline_ms': _ms(g.deadline),
  },
  fromRow: (r) => GoalItem(
    id: r['id'] as String,
    name: r['name'] as String,
    targetAmount: _d(r['target_amount']),
    savedAmount: _d(r['saved_amount']),
    deadline: _dtOrNull(r['deadline_ms']),
  ),
);

final TableSpec<TemplateItem> templateSpec = TableSpec<TemplateItem>(
  name: kTemplatesTable,
  createSql:
      '''
CREATE TABLE $kTemplatesTable (
  seq INTEGER PRIMARY KEY,
  id TEXT NOT NULL,
  title TEXT NOT NULL,
  amount REAL NOT NULL,
  is_expense INTEGER NOT NULL,
  category TEXT NOT NULL,
  payment_method TEXT NOT NULL,
  uses INTEGER NOT NULL DEFAULT 0
)''',
  indexSql: ['CREATE INDEX idx_templates_id ON $kTemplatesTable(id)'],
  toRow: (t) => {
    'id': t.id,
    'title': t.title,
    'amount': t.amount,
    'is_expense': _i(t.isExpense),
    'category': t.category,
    'payment_method': t.paymentMethod,
    'uses': t.uses,
  },
  fromRow: (r) => TemplateItem(
    id: r['id'] as String,
    title: r['title'] as String,
    amount: _d(r['amount']),
    isExpense: _b(r['is_expense']),
    category: r['category'] as String,
    paymentMethod: r['payment_method'] as String,
    uses: _n(r['uses']),
  ),
);

/// Key/value tables that are not record tables.
const String createSettingsSql =
    'CREATE TABLE $kSettingsTable (key TEXT PRIMARY KEY, value TEXT NOT NULL)';
const String createMetaSql =
    'CREATE TABLE $kMetaTable (key TEXT PRIMARY KEY, value TEXT NOT NULL)';
