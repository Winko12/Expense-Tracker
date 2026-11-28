import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../l10n/app_strings.dart';
import '../logic/budget_alerts.dart';
import '../logic/budget_math.dart';
import '../logic/goal_math.dart';
import '../logic/money.dart';
import '../logic/recurring_math.dart';
import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/stats_filter.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';

/// Income / expense totals of one calendar month (for the trend chart).
class MonthTotals {
  final DateTime month;
  final double income;
  final double expense;
  const MonthTotals(this.month, this.income, this.expense);
}

/// Schedules (or cancels) the daily reminder. Returns false when the
/// notification permission was refused.
typedef ReminderScheduler = Future<bool> Function(
  bool enabled,
  int hour,
  int minute,
  String title,
  String body,
);

/// Shows an immediate notification (budget alerts).
typedef AlertNotifier = Future<void> Function(String title, String body);

class ExpenseProvider extends ChangeNotifier {
  // ==========================================
  // BOXES
  // ==========================================
  Box<Transaction> get _txBox => Hive.box<Transaction>('transactionsBox');
  Box<CategoryItem> get _catBox => Hive.box<CategoryItem>('categoriesBox');
  Box<DebtItem> get _debtBox => Hive.box<DebtItem>('debtsBox');
  Box<WalletItem> get _walletBox => Hive.box<WalletItem>('walletsBox');
  Box<RecurringItem> get _recurringBox =>
      Hive.box<RecurringItem>('recurringBox');
  Box<GoalItem> get _goalBox => Hive.box<GoalItem>('goalsBox');
  Box get _settings => Hive.box('settingsBox');

  /// Set from main.dart (keeps this class free of platform plugins).
  ReminderScheduler? reminderScheduler;
  AlertNotifier? alertNotifier;

  // ==========================================
  // SETTINGS STATE
  // ==========================================
  bool _isBurmese = false;
  String _currencySymbol = 'Ks';
  double _savingsValue = 20.0;
  bool _isSavingsPercentage = true;
  int _reminderHour = 20; // Default 8 PM
  int _reminderMinute = 0;
  bool _reminderEnabled = false;
  bool _appLockEnabled = false;
  bool _onboardingDone = true;
  DateTime? _customTargetDate;
  DateTime? _budgetStartDate;
  int? _budgetDurationDays;
  StatsFilter _statsFilter = StatsFilter.thisMonth;
  DateTimeRange? _statsDateRange;

  bool get isBurmese => _isBurmese;
  String get currencySymbol => _currencySymbol;
  double get savingsValue => _savingsValue;
  bool get isSavingsPercentage => _isSavingsPercentage;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;
  bool get reminderEnabled => _reminderEnabled;
  bool get appLockEnabled => _appLockEnabled;
  bool get onboardingDone => _onboardingDone;
  bool get hasCustomDays => _customTargetDate != null;
  StatsFilter get statsFilterMode => _statsFilter;
  DateTimeRange? get statsDateRange => _statsDateRange;

  ExpenseProvider() {
    _loadSettings();
  }

  void _loadSettings() {
    final box = _settings;
    _isBurmese = box.get('isBurmese', defaultValue: false) as bool;
    _currencySymbol = box.get('currencySymbol', defaultValue: 'Ks') as String;
    _savingsValue = (box.get('savingsValue', defaultValue: 20.0) as num)
        .toDouble();
    _isSavingsPercentage =
        box.get('isSavingsPercentage', defaultValue: true) as bool;
    _reminderHour = box.get('reminderHour', defaultValue: 20) as int;
    _reminderMinute = box.get('reminderMinute', defaultValue: 0) as int;
    _reminderEnabled = box.get('reminderEnabled', defaultValue: false) as bool;
    _appLockEnabled = box.get('appLockEnabled', defaultValue: false) as bool;
    // People who already have data never see the first-run tour.
    final onboarding = box.get('onboardingDone');
    _onboardingDone = onboarding is bool ? onboarding : _txBox.isNotEmpty;

    // Stats period
    _statsFilter = StatsFilter.fromLabel(box.get('statsFilterMode') as String?);
    final int? startMs = box.get('statsStartDate') as int?;
    final int? endMs = box.get('statsEndDate') as int?;
    final bool isEndToday =
        box.get('isStatsEndToday', defaultValue: false) as bool;
    _statsDateRange = null;
    if (startMs != null) {
      final start = DateTime.fromMillisecondsSinceEpoch(startMs);
      final end = isEndToday
          ? DateTime.now()
          : DateTime.fromMillisecondsSinceEpoch(endMs ?? startMs);
      _statsDateRange = DateTimeRange(start: start, end: end);
    }

    // Budget cycle (was saved before but never read back -> reset on restart)
    final int? budgetStartMs = box.get('budgetStartDateMs') as int?;
    _budgetStartDate = budgetStartMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(budgetStartMs);
    _budgetDurationDays = box.get('budgetDurationDays') as int?;

    // Custom target date (cleared once it has passed)
    final int? targetMs = box.get('customTargetDateMs') as int?;
    _customTargetDate = null;
    if (targetMs != null) {
      final target = DateTime.fromMillisecondsSinceEpoch(targetMs);
      final today = BudgetMath.dateOnly(DateTime.now());
      if (target.isAfter(today)) {
        _customTargetDate = target;
      } else {
        box.delete('customTargetDateMs');
      }
    }
  }

  /// Reloads everything from disk (used after a backup restore / import).
  void reloadAll() {
    _loadSettings();
    loadCategories();
    loadWallets();
    loadTransactions();
    loadDebts();
    loadRecurring();
    loadGoals();
  }

  void completeOnboarding() {
    _onboardingDone = true;
    _settings.put('onboardingDone', true);
    notifyListeners();
  }

  // Every state change goes through notifyListeners(), so this is the one
  // place where cached lists are invalidated.
  List<Transaction>? _filteredCache;
  List<Transaction>? _statsCache;

  @override
  void notifyListeners() {
    _filteredCache = null;
    _statsCache = null;
    super.notifyListeners();
  }

  // ==========================================
  // BUDGET CYCLE
  // ==========================================
  DateTime get budgetStartDate {
    if (_budgetStartDate != null) return _budgetStartDate!;
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  int get budgetDuration =>
      _budgetDurationDays ?? BudgetMath.daysInMonth(budgetStartDate);

  DateTime get budgetEndDate =>
      budgetStartDate.add(Duration(days: budgetDuration - 1));

  void updateBudgetCycle({DateTime? startDate, int? durationDays}) {
    if (startDate != null) {
      _budgetStartDate = startDate;
      _settings.put('budgetStartDateMs', startDate.millisecondsSinceEpoch);
    }
    if (durationDays != null) {
      _budgetDurationDays = durationDays;
      _settings.put('budgetDurationDays', durationDays);
    }
    notifyListeners();
  }

  /// Caps at 31 days.
  void updateCustomRemainingDays(int? days) {
    if (days == null || days <= 0) {
      _customTargetDate = null;
      _settings.delete('customTargetDateMs');
    } else {
      final capped = days > 31 ? 31 : days;
      final today = BudgetMath.dateOnly(DateTime.now());
      _customTargetDate = today.add(Duration(days: capped));
      _settings.put(
        'customTargetDateMs',
        _customTargetDate!.millisecondsSinceEpoch,
      );
    }
    notifyListeners();
  }

  // ==========================================
  // SETTINGS ACTIONS
  // ==========================================
  String t(String enText) => AppStrings.tr(enText, _isBurmese);

  void toggleLanguage() {
    _isBurmese = !_isBurmese;
    _settings.put('isBurmese', _isBurmese);
    notifyListeners();
    syncReminder(); // the notification text follows the language
  }

  void updateCurrencySymbol(String symbol) {
    _currencySymbol = symbol;
    _settings.put('currencySymbol', symbol);
    notifyListeners();
  }

  void updateSavings(double value, bool isPercentage) {
    _savingsValue = value;
    _isSavingsPercentage = isPercentage;
    _settings.put('savingsValue', value);
    _settings.put('isSavingsPercentage', isPercentage);
    notifyListeners();
  }

  void setAppLockEnabled(bool enabled) {
    _appLockEnabled = enabled;
    _settings.put('appLockEnabled', enabled);
    notifyListeners();
  }

  // ----- Daily reminder -----
  void updateReminderTime(int hour, int minute) {
    _reminderHour = hour;
    _reminderMinute = minute;
    _settings.put('reminderHour', hour);
    _settings.put('reminderMinute', minute);
    notifyListeners();
    syncReminder();
  }

  /// Returns false when the user refused the notification permission.
  Future<bool> setReminderEnabled(bool enabled) async {
    final scheduler = reminderScheduler;
    if (enabled && scheduler != null) {
      final ok = await scheduler(
        true,
        _reminderHour,
        _reminderMinute,
        'Expense Tracker',
        t("Don't forget to record today's expenses!"),
      );
      if (!ok) return false;
    }
    _reminderEnabled = enabled;
    _settings.put('reminderEnabled', enabled);
    notifyListeners();
    if (!enabled) await syncReminder();
    return true;
  }

  /// Re-applies the reminder (call on start, time change, language change).
  Future<void> syncReminder() async {
    final scheduler = reminderScheduler;
    if (scheduler == null) return;
    await scheduler(
      _reminderEnabled,
      _reminderHour,
      _reminderMinute,
      'Expense Tracker',
      t("Don't forget to record today's expenses!"),
    );
  }

  // ==========================================
  // FILTERS & PAGINATION
  // ==========================================
  DateTime _selectedMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    1,
  );
  DateTime? _selectedDay;
  String _searchQuery = '';
  int _displayedLimit = 15;

  DateTime get selectedMonth => _selectedMonth;
  DateTime? get selectedDay => _selectedDay;
  String get searchQuery => _searchQuery;
  bool get hasMore => filteredTransactions.length > _displayedLimit;

  List<Transaction> _transactions = [];
  List<Transaction> get transactions => _transactions;

  List<Transaction> get filteredTransactions =>
      _filteredCache ??= _computeFiltered();

  List<Transaction> _computeFiltered() {
    final query = _searchQuery.toLowerCase();
    return _transactions.where((tx) {
      final matchesMonth =
          tx.date.year == _selectedMonth.year &&
          tx.date.month == _selectedMonth.month;
      final matchesDay =
          _selectedDay == null ||
          (tx.date.day == _selectedDay!.day &&
              tx.date.month == _selectedDay!.month &&
              tx.date.year == _selectedDay!.year);
      final matchesSearch =
          query.isEmpty ||
          tx.title.toLowerCase().contains(query) ||
          tx.category.toLowerCase().contains(query) ||
          tx.note.toLowerCase().contains(query) ||
          tx.paymentMethod.toLowerCase().contains(query);
      return matchesMonth && matchesDay && matchesSearch;
    }).toList();
  }

  List<Transaction> get paginatedTransactions =>
      filteredTransactions.take(_displayedLimit).toList();

  void changeMonth(int offset) {
    _selectedMonth = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + offset,
      1,
    );
    _selectedDay = null;
    _displayedLimit = 15;
    notifyListeners();
  }

  void pickDay(DateTime? day) {
    _selectedDay = day;
    if (day != null) {
      _selectedMonth = DateTime(day.year, day.month, 1);
    }
    _displayedLimit = 15;
    notifyListeners();
  }

  void search(String query) {
    _searchQuery = query;
    _displayedLimit = 15;
    notifyListeners();
  }

  void loadMore() {
    _displayedLimit += 15;
    notifyListeners();
  }

  // ==========================================
  // DASHBOARD MATH (selected month / day)
  // Transfers move money between wallets, so they never count as
  // income or expense.
  // ==========================================
  static double _flow(Iterable<Transaction> txs, {required bool expense}) =>
      sumMoney(
        txs
            .where((tx) => tx.isExpense == expense && !tx.isTransfer)
            .map((tx) => tx.amount),
      );

  double get monthlyIncome => _flow(filteredTransactions, expense: false);
  double get monthlyExpense => _flow(filteredTransactions, expense: true);
  double get monthlyBalance => roundMoney(monthlyIncome - monthlyExpense);

  double get searchTotalIncome => monthlyIncome;
  double get searchTotalExpense => monthlyExpense;
  double get searchNetBalance => monthlyBalance;

  double get selectedDayExpense {
    final day = _selectedDay;
    if (day == null) return 0;
    return _flow(
      _transactions.where(
        (tx) =>
            tx.date.year == day.year &&
            tx.date.month == day.month &&
            tx.date.day == day.day,
      ),
      expense: true,
    );
  }

  /// Net of everything before [targetDate] (transfers cancel out).
  double _calculateRollover(DateTime targetDate) {
    final start = BudgetMath.dateOnly(targetDate);
    return sumMoney(
      _transactions
          .where((tx) => tx.date.isBefore(start))
          .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
    );
  }

  double get filteredLockedSavings => BudgetMath.lockedSavings(
    income: monthlyIncome,
    available: monthlyIncome,
    savingsValue: _savingsValue,
    isPercentage: _isSavingsPercentage,
  );

  double get filteredSpendableBalance => roundMoney(
    _calculateRollover(_selectedMonth) +
        monthlyIncome -
        filteredLockedSavings -
        monthlyExpense,
  );

  double get monthlyAverage {
    if (_selectedDay != null) return monthlyExpense;
    final now = DateTime.now();
    final daysPassed =
        (_selectedMonth.year == now.year && _selectedMonth.month == now.month)
        ? now.day
        : BudgetMath.daysInMonth(_selectedMonth);
    if (daysPassed == 0) return 0;
    return roundMoney(monthlyExpense / daysPassed);
  }

  double get totalBalance => sumMoney(
    _transactions.map((tx) => tx.isExpense ? -tx.amount : tx.amount),
  );

  // ==========================================
  // WALLETS
  // ==========================================
  List<WalletItem> _wallets = [];
  List<String> get activeWallets => _wallets.map((w) => w.name).toList();
  List<WalletItem> rawWallets() => _wallets;

  /// Real balance of one wallet up to the end of the selected month.
  double walletBalance(String walletName) {
    final endExclusive = DateTime(
      _selectedMonth.year,
      _selectedMonth.month + 1,
      1,
    );
    return sumMoney(
      _transactions
          .where(
            (tx) =>
                tx.paymentMethod == walletName &&
                tx.date.isBefore(endExclusive),
          )
          .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
    );
  }

  void loadWallets() {
    final box = _walletBox;
    if (box.isEmpty) {
      box.addAll([
        WalletItem(id: '1', name: 'Cash'),
        WalletItem(id: '2', name: 'KBZPay'),
        WalletItem(id: '3', name: 'AYA Pay'),
        WalletItem(id: '4', name: 'CB Pay'),
        WalletItem(id: '5', name: 'Bank Transfer'),
      ]);
    }
    _wallets = box.values.toList();
    notifyListeners();
  }

  bool _walletNameTaken(String name, {WalletItem? except}) => _wallets.any(
    (w) => w != except && w.name.toLowerCase() == name.toLowerCase(),
  );

  /// Returns false when the name is empty or already used.
  Future<bool> addWallet(WalletItem wallet) async {
    wallet.name = wallet.name.trim();
    if (wallet.name.isEmpty || _walletNameTaken(wallet.name)) return false;
    await _walletBox.add(wallet);
    loadWallets();
    return true;
  }

  Future<bool> updateWallet(WalletItem wallet, String newName) async {
    final name = newName.trim();
    if (name.isEmpty || _walletNameTaken(name, except: wallet)) return false;
    await _moveWalletReferences(wallet.name, name);
    wallet.name = name;
    await wallet.save();
    loadWallets();
    loadTransactions();
    loadDebts();
    loadRecurring();
    return true;
  }

  bool canDeleteWallet(WalletItem wallet) => _wallets.length > 1;

  bool canDeleteCategory(CategoryItem category) => category.name != 'Other';

  /// Items that used this wallet move to another wallet. The last wallet
  /// cannot be deleted (returns false).
  Future<bool> deleteWallet(WalletItem wallet) async {
    final others = _wallets.where((w) => w != wallet).toList();
    if (others.isEmpty) return false;
    await _moveWalletReferences(wallet.name, others.first.name);
    await wallet.delete();
    loadWallets();
    loadTransactions();
    loadDebts();
    loadRecurring();
    return true;
  }

  Future<void> _moveWalletReferences(String from, String to) async {
    if (from == to) return;
    for (final tx in _txBox.values) {
      if (tx.paymentMethod == from) {
        tx.paymentMethod = to;
        await tx.save();
      }
    }
    for (final debt in _debtBox.values) {
      if (debt.paymentMethod == from) {
        debt.paymentMethod = to;
        await debt.save();
      }
    }
    for (final item in _recurringBox.values) {
      if (item.paymentMethod == from) {
        item.paymentMethod = to;
        await item.save();
      }
    }
  }

  // ==========================================
  // BUDGET (current cycle)
  // ==========================================
  bool _inBudgetCycle(Transaction tx) =>
      BudgetMath.inRange(tx.date, budgetStartDate, budgetEndDate);

  double get realCurrentMonthIncome =>
      _flow(_transactions.where(_inBudgetCycle), expense: false);

  double get realCurrentMonthExpense =>
      _flow(_transactions.where(_inBudgetCycle), expense: true);

  double get realRollover => _calculateRollover(budgetStartDate);

  double get totalAvailableFunds =>
      roundMoney(realRollover + realCurrentMonthIncome);

  double get todayExpense {
    final now = DateTime.now();
    return _flow(
      _transactions.where(
        (tx) =>
            tx.date.year == now.year &&
            tx.date.month == now.month &&
            tx.date.day == now.day,
      ),
      expense: true,
    );
  }

  /// Savings are based on this cycle's income only (old money is not
  /// "taxed" again), capped by what is available.
  double get lockedSavings => BudgetMath.lockedSavings(
    income: realCurrentMonthIncome,
    available: totalAvailableFunds,
    savingsValue: _savingsValue,
    isPercentage: _isSavingsPercentage,
  );

  double get spendableIncome => roundMoney(totalAvailableFunds - lockedSavings);

  double get realRemainingBalance =>
      roundMoney(spendableIncome - realCurrentMonthExpense);

  int get effectiveRemainingDays =>
      BudgetMath.daysLeft(DateTime.now(), budgetEndDate);

  double get safeDailyLimit =>
      BudgetMath.safeDailyLimit(realRemainingBalance, effectiveRemainingDays);

  // ----- Per-category limits (current budget cycle) -----
  Map<String, double> get categoryBudgets {
    final raw = _settings.get('categoryBudgets');
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        e.key.toString(): (e.value as num).toDouble(),
    };
  }

  /// Pass null (or 0) to remove the limit.
  void setCategoryBudget(String category, double? amount) {
    final map = categoryBudgets;
    if (amount == null || amount <= 0) {
      map.remove(category);
    } else {
      map[category] = roundMoney(amount);
    }
    _settings.put('categoryBudgets', map);
    notifyListeners();
  }

  double categorySpent(String category) => sumMoney(
    _transactions
        .where(
          (tx) =>
              tx.isExpense &&
              !tx.isTransfer &&
              tx.category == category &&
              _inBudgetCycle(tx),
        )
        .map((tx) => tx.amount),
  );

  // ==========================================
  // STATS
  // ==========================================
  List<Transaction> get statsTransactions =>
      _statsCache ??= _computeStatsTransactions();

  List<Transaction> _computeStatsTransactions() {
    final now = DateTime.now();
    final today = BudgetMath.dateOnly(now);
    return _transactions.where((tx) {
      if (tx.isTransfer) return false;
      switch (_statsFilter) {
        case StatsFilter.allTime:
          return true;
        case StatsFilter.thisMonth:
          return tx.date.year == now.year && tx.date.month == now.month;
        case StatsFilter.last30Days:
          return BudgetMath.inRange(
            tx.date,
            today.subtract(const Duration(days: 29)),
            today,
          );
        case StatsFilter.budgetCycle:
          return _inBudgetCycle(tx);
        case StatsFilter.customRange:
          final range = _statsDateRange;
          if (range == null) return true;
          return BudgetMath.inRange(tx.date, range.start, range.end);
      }
    }).toList();
  }

  double get statsTotalIncome => _flow(statsTransactions, expense: false);
  double get statsTotalExpense => _flow(statsTransactions, expense: true);

  Map<String, double> get statsCategoryExpenses => getStatsCategoryData(true);

  Map<String, double> getStatsCategoryData(bool isExpense) {
    final data = <String, double>{};
    for (final tx in statsTransactions) {
      if (tx.isExpense == isExpense) {
        data[tx.category] = roundMoney((data[tx.category] ?? 0) + tx.amount);
      }
    }
    return data;
  }

  void setStatsDateRange(DateTimeRange? range) {
    _statsDateRange = range;
    final box = _settings;
    if (range == null) {
      box.delete('statsStartDate');
      box.delete('statsEndDate');
      box.delete('isStatsEndToday');
    } else {
      final today = BudgetMath.dateOnly(DateTime.now());
      final pickedEnd = BudgetMath.dateOnly(range.end);
      box.put('statsStartDate', range.start.millisecondsSinceEpoch);
      box.put('statsEndDate', range.end.millisecondsSinceEpoch);
      box.put('isStatsEndToday', pickedEnd.isAtSameMomentAs(today));
    }
    notifyListeners();
  }

  void setStatsFilterMode(StatsFilter mode, {DateTimeRange? customRange}) {
    _statsFilter = mode;
    _settings.put('statsFilterMode', mode.label);
    if (customRange != null) {
      _statsDateRange = customRange;
      _settings.put('statsStartDate', customRange.start.millisecondsSinceEpoch);
      _settings.put('statsEndDate', customRange.end.millisecondsSinceEpoch);
    }
    notifyListeners();
  }

  /// End-of-month balance of one wallet for the last [months] months
  /// (oldest first). Used by the wallet trend chart.
  List<MapEntry<DateTime, double>> walletBalanceHistory(
    String wallet, {
    int months = 6,
  }) {
    final now = DateTime.now();
    final result = <MapEntry<DateTime, double>>[];
    for (var i = months - 1; i >= 0; i--) {
      final start = DateTime(now.year, now.month - i, 1);
      final endExclusive = DateTime(start.year, start.month + 1, 1);
      final balance = sumMoney(
        _transactions
            .where(
              (tx) =>
                  tx.paymentMethod == wallet && tx.date.isBefore(endExclusive),
            )
            .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
      );
      result.add(MapEntry(start, balance));
    }
    return result;
  }

  /// Income / expense per month for the last [months] months (oldest first).
  List<MonthTotals> monthlyTrend({int months = 6}) {
    final now = DateTime.now();
    final result = <MonthTotals>[];
    for (var i = months - 1; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i, 1);
      final inMonth = _transactions.where(
        (tx) => tx.date.year == month.year && tx.date.month == month.month,
      );
      result.add(
        MonthTotals(
          month,
          _flow(inMonth, expense: false),
          _flow(inMonth, expense: true),
        ),
      );
    }
    return result;
  }

  // ==========================================
  // SEARCH HELPERS
  // ==========================================
  List<String> get uniqueTitles => _transactions
      .where((tx) => !tx.isTransfer)
      .map((tx) => tx.title)
      .toSet()
      .toList();

  List<String> get searchSuggestions {
    final suggestions = <String>{};
    suggestions.addAll(uniqueTitles);
    suggestions.addAll(rawCategories.map((c) => c.name));
    suggestions.addAll(_wallets.map((w) => w.name));
    return suggestions.toList();
  }

  // ==========================================
  // TRANSACTIONS CRUD
  // ==========================================
  void loadTransactions() {
    _transactions = _txBox.values.toList();
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  Future<void> addTransaction(Transaction transaction) async {
    transaction.amount = roundMoney(transaction.amount);
    await _txBox.add(transaction);
    loadTransactions();
    await _checkBudgetAlert(transaction);
  }

  /// Notifies when a new expense pushes a category past 80% / 100% of its limit.
  Future<void> _checkBudgetAlert(Transaction tx) async {
    final notifier = alertNotifier;
    if (notifier == null || !tx.isExpense || tx.isTransfer) return;
    final limit = categoryBudgets[tx.category];
    if (limit == null || !_inBudgetCycle(tx)) return;
    final after = categorySpent(tx.category);
    final level = BudgetAlerts.crossed(
      before: roundMoney(after - tx.amount),
      after: after,
      limit: limit,
    );
    if (level == BudgetAlerts.none) return;
    final name = t(tx.category);
    final body = level == BudgetAlerts.exceeded
        ? '$name: ${t('Limit reached')}'
        : '$name: ${BudgetAlerts.warning}% ${t('of your limit used')}';
    await notifier(t('Budget alert'), body);
  }

  Future<void> updateTransaction(Transaction transaction) async {
    transaction.amount = roundMoney(transaction.amount);
    await transaction.save();
    loadTransactions();
  }

  /// Deletes the transaction (and its transfer partner, if any).
  /// Returns detached copies so the UI can offer "Undo".
  Future<List<Transaction>> deleteTransaction(Transaction transaction) async {
    final removed = <Transaction>[];
    final id = transaction.id;
    String? partnerId;
    if (id.startsWith('transfer_out_')) {
      partnerId = 'transfer_in_${id.substring('transfer_out_'.length)}';
    } else if (id.startsWith('transfer_in_')) {
      partnerId = 'transfer_out_${id.substring('transfer_in_'.length)}';
    }
    removed.add(transaction.copy());
    if (partnerId != null) {
      final partner = _txById(partnerId);
      if (partner != null) {
        removed.add(partner.copy());
        await partner.delete();
      }
    }
    await transaction.delete();
    loadTransactions();
    return removed;
  }

  Future<void> restoreTransactions(List<Transaction> items) async {
    for (final tx in items) {
      await _txBox.add(tx.copy());
    }
    loadTransactions();
  }

  Transaction? _txById(String id) {
    for (final tx in _txBox.values) {
      if (tx.id == id) return tx;
    }
    return null;
  }

  Future<void> _deleteTxById(String id) async {
    final tx = _txById(id);
    if (tx != null) await tx.delete();
  }

  /// Wipes transactions, debts and recurring rules. Categories, wallets and
  /// settings are kept.
  Future<void> clearAllData() async {
    await _txBox.clear();
    await _debtBox.clear();
    await _recurringBox.clear();
    await _goalBox.clear();
    loadTransactions();
    loadDebts();
    loadRecurring();
    loadGoals();
  }

  // ==========================================
  // TRANSFERS BETWEEN WALLETS
  // ==========================================
  Future<bool> addTransfer({
    required String fromWallet,
    required String toWallet,
    required double amount,
    required DateTime date,
  }) async {
    final value = roundMoney(amount);
    if (fromWallet == toWallet || value <= 0) return false;
    final gid = newId();
    await _txBox.add(
      Transaction(
        id: 'transfer_out_$gid',
        title: 'Transfer to $toWallet',
        amount: value,
        date: date,
        isExpense: true,
        category: 'Transfer',
        paymentMethod: fromWallet,
        isTransfer: true,
      ),
    );
    await _txBox.add(
      Transaction(
        id: 'transfer_in_$gid',
        title: 'Transfer from $fromWallet',
        amount: value,
        date: date,
        isExpense: false,
        category: 'Transfer',
        paymentMethod: toWallet,
        isTransfer: true,
      ),
    );
    loadTransactions();
    return true;
  }

  /// Title shown in lists. Debt / transfer titles are stored in English and
  /// translated here, so switching language also updates old entries.
  String displayTitle(Transaction tx) {
    if (!_isBurmese) return tx.title;
    final title = tx.title;
    if (title.startsWith('Lent to ')) {
      return '${t('Lent to')} ${title.substring('Lent to '.length)}';
    }
    if (title.startsWith('Borrowed from ')) {
      return '${t('Borrowed from')} ${title.substring('Borrowed from '.length)}';
    }
    if (title.startsWith('Transfer to ')) {
      return '${t('Transfer to')} ${title.substring('Transfer to '.length)}';
    }
    if (title.startsWith('Transfer from ')) {
      return '${t('Transfer from')} ${title.substring('Transfer from '.length)}';
    }
    if (title.endsWith(' paid me back')) {
      final name = title.substring(0, title.length - ' paid me back'.length);
      return '$name ပြန်ဆပ်ပြီးပါပြီ';
    }
    if (title.startsWith('I paid back ')) {
      return '${title.substring('I paid back '.length)} ကို ပြန်ဆပ်ခဲ့သည်';
    }
    return title;
  }

  // ==========================================
  // CATEGORIES
  // ==========================================
  List<CategoryItem> _categories = [];

  List<String> get expenseCategories =>
      _categories.where((c) => c.isExpense).map((c) => c.name).toList();
  List<String> get incomeCategories =>
      _categories.where((c) => !c.isExpense).map((c) => c.name).toList();
  List<CategoryItem> get rawCategories => _categories;

  void loadCategories() {
    final box = _catBox;
    if (box.isEmpty) {
      box.addAll([
        CategoryItem(id: '1', name: 'Food', isExpense: true),
        CategoryItem(id: '2', name: 'Transport', isExpense: true),
        CategoryItem(id: '3', name: 'Shopping', isExpense: true),
        CategoryItem(id: '4', name: 'Bills', isExpense: true),
        CategoryItem(id: '5', name: 'Entertainment', isExpense: true),
        CategoryItem(id: '6', name: 'Other', isExpense: true),
        CategoryItem(id: '7', name: 'Salary', isExpense: false),
        CategoryItem(id: '8', name: 'Gift', isExpense: false),
        CategoryItem(id: '9', name: 'Investment', isExpense: false),
      ]);
    }
    _categories = box.values.toList();
    notifyListeners();
  }

  bool _categoryNameTaken(
    String name,
    bool isExpense, {
    CategoryItem? except,
  }) => _categories.any(
    (c) =>
        c != except &&
        c.isExpense == isExpense &&
        c.name.toLowerCase() == name.toLowerCase(),
  );

  /// Returns false when the name is empty or already used for that type.
  Future<bool> addCategory(CategoryItem category) async {
    category.name = category.name.trim();
    if (category.name.isEmpty ||
        _categoryNameTaken(category.name, category.isExpense)) {
      return false;
    }
    await _catBox.add(category);
    loadCategories();
    return true;
  }

  /// Renames the category everywhere (transactions, recurring rules, limits).
  Future<bool> updateCategory(CategoryItem category, String newName) async {
    final name = newName.trim();
    if (name.isEmpty ||
        _categoryNameTaken(name, category.isExpense, except: category)) {
      return false;
    }
    final old = category.name;
    if (old != name) {
      await _moveCategoryReferences(old, name, category.isExpense);
      final budgets = categoryBudgets;
      if (category.isExpense && budgets.containsKey(old)) {
        final limit = budgets.remove(old)!;
        budgets[name] = limit;
        await _settings.put('categoryBudgets', budgets);
      }
    }
    category.name = name;
    await category.save();
    loadCategories();
    loadTransactions();
    loadRecurring();
    return true;
  }

  /// Items that used this category move to "Other". "Other" itself cannot be
  /// deleted (returns false).
  Future<bool> deleteCategory(CategoryItem category) async {
    const fallback = 'Other';
    if (category.name == fallback) return false;
    if (!_categoryNameTaken(fallback, category.isExpense)) {
      await _catBox.add(
        CategoryItem(
          id: newId(),
          name: fallback,
          isExpense: category.isExpense,
        ),
      );
    }
    await _moveCategoryReferences(category.name, fallback, category.isExpense);
    if (category.isExpense) {
      final budgets = categoryBudgets;
      if (budgets.remove(category.name) != null) {
        await _settings.put('categoryBudgets', budgets);
      }
    }
    await category.delete();
    loadCategories();
    loadTransactions();
    loadRecurring();
    return true;
  }

  Future<void> _moveCategoryReferences(
    String from,
    String to,
    bool isExpense,
  ) async {
    for (final tx in _txBox.values) {
      if (tx.category == from && tx.isExpense == isExpense && !tx.isTransfer) {
        tx.category = to;
        await tx.save();
      }
    }
    for (final item in _recurringBox.values) {
      if (item.category == from && item.isExpense == isExpense) {
        item.category = to;
        await item.save();
      }
    }
  }

  // ==========================================
  // SAVINGS GOALS
  // ==========================================
  List<GoalItem> _goals = [];
  List<GoalItem> get goals => _goals;

  void loadGoals() {
    _goals = _goalBox.values.toList();
    notifyListeners();
  }

  Future<void> addGoal(GoalItem goal) async {
    goal.name = goal.name.trim();
    goal.targetAmount = roundMoney(goal.targetAmount);
    if (goal.name.isEmpty || goal.targetAmount <= 0) return;
    await _goalBox.add(goal);
    loadGoals();
  }

  Future<void> updateGoal(
    GoalItem goal, {
    required String name,
    required double target,
    required DateTime? deadline,
  }) async {
    final n = name.trim();
    if (n.isEmpty || target <= 0) return;
    goal.name = n;
    goal.targetAmount = roundMoney(target);
    goal.deadline = deadline;
    await goal.save();
    loadGoals();
  }

  /// Adds (positive) or withdraws (negative) saved money.
  Future<void> changeGoalSaved(GoalItem goal, double change) async {
    goal.savedAmount = GoalMath.applyChange(goal.savedAmount, change);
    await goal.save();
    loadGoals();
  }

  Future<void> deleteGoal(GoalItem goal) async {
    await goal.delete();
    loadGoals();
  }

  // ==========================================
  // RECURRING TRANSACTIONS
  // ==========================================
  List<RecurringItem> _recurring = [];
  List<RecurringItem> get recurringItems => _recurring;

  void loadRecurring() {
    _recurring = _recurringBox.values.toList();
    _recurring.sort((a, b) => a.title.compareTo(b.title));
    notifyListeners();
  }

  DateTime nextOccurrenceOf(RecurringItem item) => RecurringMath.nextOccurrence(
    start: item.startDate,
    frequency: item.frequency,
    now: DateTime.now(),
  );

  Future<void> addRecurring(RecurringItem item) async {
    item.amount = roundMoney(item.amount);
    await _recurringBox.add(item);
    loadRecurring();
    await applyRecurring();
  }

  Future<void> updateRecurring(RecurringItem item) async {
    item.amount = roundMoney(item.amount);
    await item.save();
    loadRecurring();
    await applyRecurring();
  }

  Future<void> deleteRecurring(RecurringItem item) async {
    await item.delete();
    loadRecurring();
  }

  /// Creates a transaction for every occurrence that is due and not yet
  /// generated. Safe to call often. Returns how many were created.
  Future<int> applyRecurring({DateTime? now}) async {
    final existingIds = _txBox.values.map((tx) => tx.id).toSet();
    var created = 0;
    for (final item in _recurringBox.values.toList()) {
      if (!item.isActive) continue;
      final due = RecurringMath.dueDates(
        start: item.startDate,
        frequency: item.frequency,
        lastGenerated: item.lastGenerated,
        now: now ?? DateTime.now(),
      );
      if (due.isEmpty) continue;
      for (final date in due) {
        final id = 'rec_${item.id}_${date.year}${date.month}${date.day}';
        if (existingIds.contains(id)) continue;
        await _txBox.add(
          Transaction(
            id: id,
            title: item.title,
            amount: item.amount,
            date: date,
            isExpense: item.isExpense,
            category: item.category,
            paymentMethod: item.paymentMethod,
          ),
        );
        existingIds.add(id);
        created++;
      }
      item.lastGenerated = due.last;
      await item.save();
    }
    if (created > 0) loadTransactions();
    return created;
  }

  // ==========================================
  // DEBTS (linked to the ledger)
  // ==========================================
  List<DebtItem> _debts = [];
  List<DebtItem> get activeDebts => _debts.where((d) => !d.isSettled).toList();
  List<DebtItem> get settledDebts => _debts.where((d) => d.isSettled).toList();

  double _debtSum(Iterable<DebtItem> debts, bool owedToMe) => sumMoney(
    debts.where((d) => d.isOwedToMe == owedToMe).map((d) => d.amount),
  );

  double get activeOwedToMe => _debtSum(activeDebts, true);
  double get activeIOwe => _debtSum(activeDebts, false);
  double get activeNetDebt => roundMoney(activeOwedToMe - activeIOwe);

  double get settledOwedToMe => _debtSum(settledDebts, true);
  double get settledIOwe => _debtSum(settledDebts, false);
  double get settledNetDebt => roundMoney(settledOwedToMe - settledIOwe);

  void loadDebts() {
    _debts = _debtBox.values.toList();
    _debts.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  // Titles are stored in English; displayTitle() translates them.
  String _debtTitle(DebtItem d) => d.isOwedToMe
      ? 'Lent to ${d.personName}'
      : 'Borrowed from ${d.personName}';
  String _settleTitle(DebtItem d) => d.isOwedToMe
      ? '${d.personName} paid me back'
      : 'I paid back ${d.personName}';

  Future<void> addDebt(DebtItem debt) async {
    debt.amount = roundMoney(debt.amount);
    await _debtBox.add(debt);
    await addTransaction(
      Transaction(
        id: 'debt_${debt.id}',
        title: _debtTitle(debt),
        amount: debt.amount,
        date: debt.date,
        isExpense: debt.isOwedToMe, // Lending = expense, borrowing = income
        category: 'Other',
        paymentMethod: debt.paymentMethod,
      ),
    );
    loadDebts();
  }

  Future<void> updateDebt(
    DebtItem debt,
    String newName,
    double newAmount,
    bool newIsOwedToMe,
    DateTime newDate,
    String newPaymentMethod,
    DateTime? newSettledDate,
  ) async {
    debt.personName = newName;
    debt.amount = roundMoney(newAmount);
    debt.isOwedToMe = newIsOwedToMe;
    debt.date = newDate;
    debt.paymentMethod = newPaymentMethod;
    if (newSettledDate != null) debt.settledDate = newSettledDate;
    await debt.save();

    final linked = _txById('debt_${debt.id}');
    if (linked != null) {
      linked.title = _debtTitle(debt);
      linked.amount = debt.amount;
      linked.date = debt.date;
      linked.isExpense = debt.isOwedToMe;
      linked.paymentMethod = debt.paymentMethod;
      await linked.save();
    }

    final settled = _txById('settle_${debt.id}');
    if (settled != null) {
      settled.title = _settleTitle(debt);
      settled.amount = debt.amount;
      if (newSettledDate != null) settled.date = newSettledDate;
      settled.isExpense = !debt.isOwedToMe;
      settled.paymentMethod = debt.paymentMethod;
      await settled.save();
    }

    loadDebts();
    loadTransactions();
  }

  Future<void> settleDebt(DebtItem debt) async {
    debt.isSettled = true;
    debt.settledDate = DateTime.now();
    await debt.save();
    await addTransaction(
      Transaction(
        id: 'settle_${debt.id}',
        title: _settleTitle(debt),
        amount: debt.amount,
        date: debt.settledDate!,
        isExpense: !debt.isOwedToMe, // opposite of the original
        category: 'Other',
        paymentMethod: debt.paymentMethod,
      ),
    );
    loadDebts();
  }

  Future<void> unsettleDebt(DebtItem debt) async {
    debt.isSettled = false;
    debt.settledDate = null;
    await debt.save();
    await _deleteTxById('settle_${debt.id}');
    loadDebts();
    loadTransactions();
  }

  Future<void> deleteDebt(DebtItem debt) async {
    final debtId = debt.id;
    await debt.delete();
    await _deleteTxById('debt_$debtId');
    await _deleteTxById('settle_$debtId');
    loadDebts();
    loadTransactions();
  }
}
