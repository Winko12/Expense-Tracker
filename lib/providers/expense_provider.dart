import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../l10n/app_strings.dart';
import '../logic/budget_alerts.dart';
import '../logic/budget_math.dart';
import '../logic/debt_math.dart';
import '../logic/app_fonts.dart';
import '../logic/goal_math.dart';
import '../logic/savings_plan.dart';
import '../logic/envelope_math.dart';
import '../logic/insights.dart';
import '../logic/money.dart';
import '../logic/money_format.dart';
import '../logic/recurring_math.dart';
import '../logic/report_math.dart';
import '../logic/split_math.dart';
import '../logic/stable_id.dart';
import '../logic/title_index.dart';
import '../logic/tx_filter.dart';
import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/stats_filter.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';
import '../services/app_log.dart';

part 'expense_provider_debts.dart';
part 'expense_provider_ledger.dart';
part 'expense_provider_suggestions.dart';
part 'expense_provider_categories.dart';
part 'expense_provider_wallets.dart';
part 'expense_provider_envelopes.dart';
part 'expense_provider_guide.dart';
part 'expense_provider_reports.dart';
part 'expense_provider_stats.dart';
part 'expense_provider_savings_plan.dart';
part 'expense_provider_templates.dart';
part 'expense_provider_recurring.dart';
part 'expense_provider_savings.dart';

/// Income / expense totals of one calendar month (for the trend chart).
class MonthTotals {
  final DateTime month;
  final double income;
  final double expense;
  const MonthTotals(this.month, this.income, this.expense);
}

/// Schedules (or cancels) the daily reminder. Returns false when the
/// notification permission was refused.
typedef ReminderScheduler =
    Future<bool> Function(
      bool enabled,
      int hour,
      int minute,
      String title,
      String body,
    );

/// Shows an immediate notification (budget alerts).
typedef AlertNotifier = Future<void> Function(String title, String body);

/// Schedules (when != null) or cancels (when == null) the reminder of a debt.
typedef DebtReminderScheduler =
    Future<void> Function(int id, DateTime? when, String title, String body);

/// Weekly (1) / monthly (2) "your report is ready" reminder; 0 = off.
typedef ReportReminderScheduler =
    Future<bool> Function(int mode, String title, String body);

/// Everything still open with one person.
class PersonDebtSummary {
  final String key;
  final String name;
  final double owedToMe;
  final double iOwe;
  final DateTime? nextDue;
  final List<DebtItem> debts;
  const PersonDebtSummary(
    this.key,
    this.name,
    this.owedToMe,
    this.iOwe,
    this.nextDue,
    this.debts,
  );
  double get net => roundMoney(owedToMe - iOwe);
}

class ExpenseProvider extends ChangeNotifier {
  // ==========================================
  // BOXES
  // ==========================================
  SqlTable<Transaction> get _txBox => AppDatabase.instance.transactions;
  SqlTable<CategoryItem> get _catBox => AppDatabase.instance.categories;
  SqlTable<DebtItem> get _debtBox => AppDatabase.instance.debts;
  SqlTable<WalletItem> get _walletBox => AppDatabase.instance.wallets;
  SqlTable<RecurringItem> get _recurringBox => AppDatabase.instance.recurring;
  SqlTable<GoalItem> get _goalBox => AppDatabase.instance.goals;
  SqlTable<DebtPayment> get _paymentBox => AppDatabase.instance.payments;
  SqlTable<TemplateItem> get _templateBox => AppDatabase.instance.templates;
  SettingsTable get _settings => AppDatabase.instance.settings;

  /// Set from main.dart (keeps this class free of platform plugins).
  ReminderScheduler? reminderScheduler;
  AlertNotifier? alertNotifier;
  DebtReminderScheduler? debtReminderScheduler;
  ReportReminderScheduler? reportReminderScheduler;

  /// Applies / removes the screenshot block (set from main.dart).
  Future<void> Function(bool enabled)? screenSecureApplier;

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
  bool _simpleMode = false;
  String _englishFontId = AppFonts.defaultEnglishId;
  String _burmeseFontId = AppFonts.defaultBurmeseId;
  double _fontScale = 1.0;
  bool _privacyMode = false;
  bool _screenSecure = false;
  int _autoLockSeconds = 30;
  int _reportReminder = 0;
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

  /// Simple mode shows only the basics on Home. People who already had data
  /// when this setting was added keep the full app; new people start simple.
  bool get simpleMode => _simpleMode;

  // ----- backup reminder -----
  // Backups are the only way to get the data back after the app is deleted
  // or the phone is changed (the database is encrypted and not in the
  // phone's own backup), so Home reminds the person once a month.

  /// When a backup file was last created and shared (null = never).
  DateTime? get lastBackupAt {
    final raw = _settings.get('lastBackupAt');
    return raw is String ? DateTime.tryParse(raw) : null;
  }

  /// True when Home should ask for a backup: there is something worth
  /// saving (10 or more entries) and the last backup is over 30 days old
  /// or missing, and the person has not tapped "Later" in the last 7 days.
  bool get backupDue {
    if (_transactions.length < 10) return false;
    final snoozeRaw = _settings.get('backupSnoozedUntil');
    final snooze = snoozeRaw is String ? DateTime.tryParse(snoozeRaw) : null;
    if (snooze != null && snooze.isAfter(DateTime.now())) return false;
    final last = lastBackupAt;
    return last == null || DateTime.now().difference(last).inDays >= 30;
  }

  void markBackupDone() {
    _settings.put('lastBackupAt', DateTime.now().toIso8601String());
    _settings.delete('backupSnoozedUntil');
    notifyListeners();
  }

  void snoozeBackupReminder() {
    final until = DateTime.now().add(const Duration(days: 7));
    _settings.put('backupSnoozedUntil', until.toIso8601String());
    notifyListeners();
  }

  // ----- fonts and text size (Settings > Fonts) -----
  String get englishFontId => _englishFontId;
  String get burmeseFontId => _burmeseFontId;
  double get fontScale => _fontScale;

  void setEnglishFont(String id) {
    _englishFontId = AppFonts.englishById(id).id;
    _settings.put('englishFontId', _englishFontId);
    notifyListeners();
  }

  void setBurmeseFont(String id) {
    _burmeseFontId = AppFonts.burmeseById(id).id;
    _settings.put('burmeseFontId', _burmeseFontId);
    notifyListeners();
  }

  void setFontScale(double value) {
    _fontScale = AppFonts.normalizeScale(value);
    _settings.put('fontScale', _fontScale);
    notifyListeners();
  }

  void resetFonts() {
    _englishFontId = AppFonts.defaultEnglishId;
    _burmeseFontId = AppFonts.defaultBurmeseId;
    _fontScale = 1.0;
    _settings.put('englishFontId', _englishFontId);
    _settings.put('burmeseFontId', _burmeseFontId);
    _settings.put('fontScale', _fontScale);
    notifyListeners();
  }

  bool get privacyMode => _privacyMode;
  bool get screenSecure => _screenSecure;
  int get autoLockSeconds => _autoLockSeconds;
  int get reportReminder => _reportReminder;

  /// Use this instead of NumberFormat so privacy mode hides every amount.
  MoneyFormat get moneyFormat =>
      MoneyFormat(_currencySymbol, masked: _privacyMode);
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
    _privacyMode = box.get('privacyMode', defaultValue: false) as bool;
    _screenSecure = box.get('screenSecure', defaultValue: false) as bool;
    _autoLockSeconds = box.get('autoLockSeconds', defaultValue: 30) as int;
    _reportReminder = box.get('reportReminder', defaultValue: 0) as int;
    // People who already have data never see the first-run tour.
    final onboarding = box.get('onboardingDone');
    _onboardingDone = onboarding is bool ? onboarding : _txBox.isNotEmpty;
    _englishFontId = AppFonts.englishById(
      box.get('englishFontId') as String?,
    ).id;
    _burmeseFontId = AppFonts.burmeseById(
      box.get('burmeseFontId') as String?,
    ).id;
    _fontScale = AppFonts.normalizeScale(box.get('fontScale'));
    final savedMode = box.get('simpleMode');
    if (savedMode is bool) {
      _simpleMode = savedMode;
    } else {
      _simpleMode = _txBox.isEmpty;
      _settings.put('simpleMode', _simpleMode);
    }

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
    unawaited(repairDebtRows());
    loadDebts();
    loadRecurring();
    loadGoals();
    loadTemplates();
  }

  void setSimpleMode(bool value) {
    if (_simpleMode == value) return;
    _simpleMode = value;
    _settings.put('simpleMode', value);
    notifyListeners();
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
  TitleIndex? _titleIndexCache;
  List<Insight>? _insightsCache;
  // Results that are expensive with many rows are computed once per state
  // change and thrown away by notifyListeners().
  final Map<String, Object> _memoCache = {};

  T _memo<T extends Object>(String key, T Function() compute) =>
      (_memoCache[key] ??= compute()) as T;

  @override
  void notifyListeners() {
    _filteredCache = null;
    _statsCache = null;
    _titleIndexCache = null;
    _insightsCache = null;
    _memoCache.clear();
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

  void setPrivacyMode(bool enabled) {
    _privacyMode = enabled;
    _settings.put('privacyMode', enabled);
    notifyListeners();
  }

  Future<void> setScreenSecure(bool enabled) async {
    _screenSecure = enabled;
    await _settings.put('screenSecure', enabled);
    notifyListeners();
    await applyScreenSecure();
  }

  /// Applies the saved screenshot-block setting (call at start-up).
  Future<void> applyScreenSecure() async {
    final applier = screenSecureApplier;
    if (applier == null) return;
    try {
      await applier(_screenSecure);
    } catch (e, s) {
      // The screenshot block may not be applied: worth a record.
      AppLog.error('screen security', e, s);
    }
  }

  /// 0 = lock immediately when the app goes to the background.
  void setAutoLockSeconds(int seconds) {
    _autoLockSeconds = seconds < 0 ? 0 : seconds;
    _settings.put('autoLockSeconds', _autoLockSeconds);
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
  TxFilter _txFilter = TxFilter.none;
  String _searchQuery = '';
  int _displayedLimit = 15;

  DateTime get selectedMonth => _selectedMonth;
  DateTime? get selectedDay => _selectedDay;
  String get searchQuery => _searchQuery;
  TxFilter get txFilter => _txFilter;

  /// True when the list is narrowed by search, a day or the advanced filter.
  bool get isFiltering =>
      _searchQuery.isNotEmpty || _selectedDay != null || _txFilter.isActive;

  void setTxFilter(TxFilter filter) {
    _txFilter = filter;
    _displayedLimit = 15;
    notifyListeners();
  }

  void clearTxFilter() => setTxFilter(TxFilter.none);
  bool get hasMore => filteredTransactions.length > _displayedLimit;

  List<Transaction> _transactions = [];
  List<Transaction> get transactions => _transactions;

  List<Transaction> get filteredTransactions =>
      _filteredCache ??= _computeFiltered();

  /// Index range [lo, hi) of [_transactions] (sorted newest first) whose day
  /// lies between [minKey] and [maxKey] (yyyymmdd, inclusive, null = open).
  /// Binary search, so a month is found without scanning the whole ledger.
  (int, int) _dayWindow(int? minKey, int? maxKey) {
    final list = _transactions;
    var lo = 0;
    if (maxKey != null) {
      var a = 0;
      var b = list.length;
      while (a < b) {
        final mid = (a + b) >> 1;
        if (BudgetMath.dayKey(list[mid].date) > maxKey) {
          a = mid + 1;
        } else {
          b = mid;
        }
      }
      lo = a;
    }
    var hi = list.length;
    if (minKey != null) {
      var a = lo;
      var b = list.length;
      while (a < b) {
        final mid = (a + b) >> 1;
        if (BudgetMath.dayKey(list[mid].date) >= minKey) {
          a = mid + 1;
        } else {
          b = mid;
        }
      }
      hi = a;
    }
    return (lo, hi);
  }

  List<Transaction> _computeFiltered() {
    final query = _searchQuery.toLowerCase();
    final filter = _txFilter;
    // A date range in the advanced filter replaces the month selector.
    final int? minKey;
    final int? maxKey;
    if (filter.hasDateRange) {
      minKey = filter.from == null ? null : BudgetMath.dayKey(filter.from!);
      maxKey = filter.to == null ? null : BudgetMath.dayKey(filter.to!);
    } else {
      final base = _selectedMonth.year * 10000 + _selectedMonth.month * 100;
      minKey = base + 1;
      maxKey = base + 31;
    }
    final (lo, hi) = _dayWindow(minKey, maxKey);
    final day = _selectedDay;
    final out = <Transaction>[];
    for (var i = lo; i < hi; i++) {
      final tx = _transactions[i];
      if (day != null &&
          !(tx.date.day == day.day &&
              tx.date.month == day.month &&
              tx.date.year == day.year)) {
        continue;
      }
      if (query.isNotEmpty &&
          !(tx.title.toLowerCase().contains(query) ||
              tx.category.toLowerCase().contains(query) ||
              tx.note.toLowerCase().contains(query) ||
              tx.paymentMethod.toLowerCase().contains(query))) {
        continue;
      }
      if (!filter.matches(tx)) continue;
      out.add(tx);
    }
    return out;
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
    final limit = BudgetMath.dayKey(targetDate);
    final suffix = _suffixNet;
    // _transactions is newest first: everything from [lo] on is older.
    var lo = 0;
    var hi = _transactions.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (BudgetMath.dayKey(_transactions[mid].date) >= limit) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return roundMoney(suffix[lo]);
  }

  /// suffix[i] = net money of rows i..end (the older ones). One pass per
  /// state change, then any "balance before date X" is a binary search.
  List<double> get _suffixNet => _memo<List<double>>('suffixNet', () {
    final n = _transactions.length;
    final suffix = List<double>.filled(n + 1, 0.0);
    for (var i = n - 1; i >= 0; i--) {
      final tx = _transactions[i];
      suffix[i] = suffix[i + 1] + (tx.isExpense ? -tx.amount : tx.amount);
    }
    return suffix;
  });

  double get filteredLockedSavings => BudgetMath.lockedSavings(
    income: monthlyIncome,
    available: monthlyIncome,
    savingsValue: _savingsValue,
    isPercentage: _isSavingsPercentage,
  );

  double get monthlyOther => sumMoney(
    filteredTransactions
        .where((tx) => tx.isTransfer)
        .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
  );

  double get filteredSpendableBalance => roundMoney(
    _calculateRollover(_selectedMonth) -
        reservedSavingsBefore(_selectedMonth) +
        monthlyIncome +
        monthlyOther -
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

  // ==========================================
  // BUDGET (current cycle)
  // ==========================================
  /// [startKey, endKey] of the budget cycle as yyyymmdd ints.
  List<int> get _cycleKeys => _memo<List<int>>(
    'cycleKeys',
    () => [
      BudgetMath.dayKey(budgetStartDate),
      BudgetMath.dayKey(budgetEndDate),
    ],
  );

  bool _inBudgetCycle(Transaction tx) {
    final keys = _cycleKeys;
    final d = BudgetMath.dayKey(tx.date);
    return d >= keys[0] && d <= keys[1];
  }

  /// [income, expense, other] of the budget cycle, one pass. "other" is the
  /// net of entries that move money without being income or expense (money
  /// lent or borrowed). Wallet transfers cancel out inside it.
  List<double> get _cycleTotals => _memo<List<double>>('cycleTotals', () {
    final keys = _cycleKeys;
    var income = 0.0;
    var expense = 0.0;
    var other = 0.0;
    for (final tx in _transactions) {
      final d = BudgetMath.dayKey(tx.date);
      if (d < keys[0] || d > keys[1]) continue;
      if (tx.isTransfer) {
        other += tx.isExpense ? -tx.amount : tx.amount;
        continue;
      }
      if (tx.isExpense) {
        expense += tx.amount;
      } else {
        income += tx.amount;
      }
    }
    return [roundMoney(income), roundMoney(expense), roundMoney(other)];
  });

  double get realCurrentMonthIncome => _cycleTotals[0];

  double get realCurrentMonthExpense => _cycleTotals[1];

  /// Net money lent (-) / borrowed (+) in this cycle.
  double get realCurrentMonthOther => _cycleTotals[2];

  /// Money carried over from before this cycle. Savings you confirmed in
  /// earlier cycles are set aside, so they do not come back as spendable.
  double get realRollover => roundMoney(
    _calculateRollover(budgetStartDate) -
        reservedSavingsBefore(budgetStartDate),
  );

  double get totalAvailableFunds =>
      roundMoney(realRollover + realCurrentMonthIncome + realCurrentMonthOther);

  double get todayExpense {
    final now = DateTime.now();
    final key = BudgetMath.dayKey(now);
    return _memo<double>('today:$key', () {
      var total = 0.0;
      for (final tx in _transactions) {
        if (tx.isExpense &&
            !tx.isTransfer &&
            BudgetMath.dayKey(tx.date) == key) {
          total += tx.amount;
        }
      }
      return roundMoney(total);
    });
  }

  /// Savings are based on this cycle's income only (old money is not
  /// "taxed" again), capped by what is available.
  /// Once the person confirms the savings, the confirmed amount is what is
  /// set aside; before that it is the plan from the Budget page.
  double get lockedSavings {
    if (confirmedSavings != null) return roundMoney(confirmedSavingsTotal);
    return _plannedLocked;
  }

  double get _plannedLocked => BudgetMath.lockedSavings(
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
  Map<String, double> get categoryBudgets =>
      _memo<Map<String, double>>('budgets', () {
        final raw = _settings.get('categoryBudgets');
        if (raw is! Map) return const <String, double>{};
        return Map.unmodifiable({
          for (final e in raw.entries)
            e.key.toString(): (e.value as num).toDouble(),
        });
      });

  /// Pass null (or 0) to remove the limit.
  void setCategoryBudget(String category, double? amount) {
    final map = Map<String, double>.of(categoryBudgets);
    if (amount == null || amount <= 0) {
      map.remove(category);
    } else {
      map[category] = roundMoney(amount);
    }
    _settings.put('categoryBudgets', map);
    notifyListeners();
  }

  double categorySpent(String category) => _memo<double>('spent:$category', () {
    final keys = _cycleKeys;
    var total = 0.0;
    for (final tx in _transactions) {
      if (!tx.isExpense || tx.isTransfer || tx.category != category) {
        continue;
      }
      final d = BudgetMath.dayKey(tx.date);
      if (d >= keys[0] && d <= keys[1]) total += tx.amount;
    }
    return roundMoney(total);
  });

  // ==========================================
  // STATS
  // ==========================================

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
    _insertSorted(transaction);
    notifyListeners();
    await _checkBudgetAlert(transaction);
  }

  /// Keeps [_transactions] sorted (newest first) without re-sorting 50k rows.
  void _insertSorted(Transaction tx) {
    var lo = 0;
    var hi = _transactions.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_transactions[mid].date.compareTo(tx.date) > 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    _transactions.insert(lo, tx);
  }

  /// Notifies when a new expense pushes a category past 80% / 100% of its limit.
  Future<void> _checkBudgetAlert(Transaction tx) async {
    final notifier = alertNotifier;
    if (notifier == null || !tx.isExpense || tx.isTransfer) return;
    final limit = categoryBudgets[tx.category] == null
        ? null
        : categoryAvailable(tx.category);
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
    var needsReload = false;
    final removed = <Transaction>[];
    final id = transaction.id;
    String? partnerId;
    if (id.startsWith('transfer_out_')) {
      partnerId = 'transfer_in_${id.substring('transfer_out_'.length)}';
    } else if (id.startsWith('transfer_in_')) {
      partnerId = 'transfer_out_${id.substring('transfer_in_'.length)}';
    }
    removed.add(transaction.copy());
    final pid = partnerId;
    // One SQLite transaction: both sides of a transfer go together.
    await AppDatabase.instance.batch(() async {
      if (pid != null) {
        final partner = _txById(pid);
        if (partner != null) {
          removed.add(partner.copy());
          await partner.delete();
          if (!_transactions.remove(partner)) needsReload = true;
        }
      }
      await transaction.delete();
      if (!_transactions.remove(transaction)) needsReload = true;
    });
    if (needsReload) {
      needsReload = false;
      loadTransactions();
    } else {
      notifyListeners();
    }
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
    // One SQLite transaction: either everything is wiped or nothing is.
    await AppDatabase.instance.batch(() async {
      await _txBox.clear();
      await _debtBox.clear();
      await _recurringBox.clear();
      await _goalBox.clear();
      await _paymentBox.clear();
    });
    loadTransactions();
    loadDebts();
    loadRecurring();
    loadGoals();
  }

  // ==========================================
  // TRANSFERS BETWEEN WALLETS
  // ==========================================

  // ==========================================
  // CATEGORIES
  // ==========================================
  List<CategoryItem> _categories = [];

  // ==========================================
  // SMART SUGGESTIONS (title -> category / wallet / amount)
  // ==========================================

  // ==========================================
  // TEMPLATES (favourite entries)
  // ==========================================
  List<TemplateItem> _templates = [];

  // ==========================================
  // INSIGHTS
  // ==========================================
  List<Insight> get insights => _insightsCache ??= _computeInsights();

  List<Insight> _computeInsights() {
    final now = DateTime.now();
    // The engine only looks ~100 days back (and at the budget cycle), so
    // hand it just that slice of a large ledger.
    final prevMonth = DateTime(now.year, now.month - 1, 1);
    final cutoff = [
      BudgetMath.dayKey(budgetStartDate),
      BudgetMath.dayKey(now.subtract(const Duration(days: 101))),
      BudgetMath.dayKey(prevMonth),
    ].reduce((a, b) => a < b ? a : b);
    final (lo, hi) = _dayWindow(cutoff, null);
    return InsightEngine.compute(
      transactions: _transactions.sublist(lo, hi),
      now: now,
      cycleStart: budgetStartDate,
      cycleEnd: budgetEndDate,
      remainingBalance: realRemainingBalance,
    );
  }

  /// Everything you own minus what you owe: wallets + lent - borrowed.
  double get netWorth => roundMoney(totalBalance + activeOwedToMe - activeIOwe);

  /// Translates [template] and fills `{name}` style placeholders.
  String tf(String template, Map<String, String> args) {
    var text = t(template);
    args.forEach((key, value) => text = text.replaceAll('{$key}', value));
    return text;
  }

  // ==========================================
  // REPORTS
  // ==========================================

  // ==========================================
  // USER GUIDE PROGRESS
  // ==========================================

  // ==========================================
  // ENVELOPE BUDGETS (limit + unused money carried over)
  // ==========================================

  // ==========================================
  // SAVINGS GOALS
  // ==========================================
  List<GoalItem> _goals = [];

  // ==========================================
  // SAVINGS PLAN: the Budget's savings go into goals
  // ==========================================

  // ==========================================
  // RECURRING TRANSACTIONS
  // ==========================================
  List<RecurringItem> _recurring = [];

  // ==========================================
  // DEBTS (linked to the ledger)
  // ==========================================
  List<DebtItem> _debts = [];
  List<DebtPayment> _payments = [];

  /// Extensions in other files of this library can not call
  /// `notifyListeners` (it is protected), so they call this.
  void _notify() => notifyListeners();
}
