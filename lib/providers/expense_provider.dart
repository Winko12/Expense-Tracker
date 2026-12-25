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
    // One batched write instead of one disk write per transaction.
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.paymentMethod == from) {
        tx.paymentMethod = to;
        changed[tx.key] = tx;
      }
    }
    if (changed.isNotEmpty) await _txBox.putAll(changed);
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

  /// Spending in the period just before the selected one, over the same
  /// number of days, so the two can be compared fairly (this month so far
  /// against the same days of last month). null for "All Time".
  double? get statsPreviousExpense {
    final now = DateTime.now();
    final today = BudgetMath.dateOnly(now);
    final DateTime start;
    final DateTime end;
    switch (_statsFilter) {
      case StatsFilter.allTime:
        return null;
      case StatsFilter.thisMonth:
        final prevFirst = DateTime(now.year, now.month - 1, 1);
        final days = BudgetMath.daysInMonth(prevFirst);
        start = prevFirst;
        end = DateTime(
          prevFirst.year,
          prevFirst.month,
          now.day < days ? now.day : days,
        );
      case StatsFilter.last30Days:
        start = today.subtract(const Duration(days: 59));
        end = today.subtract(const Duration(days: 30));
      case StatsFilter.budgetCycle:
        final cycleStart = BudgetMath.dateOnly(budgetStartDate);
        final cycleLength = budgetDuration;
        final elapsed = (today.difference(cycleStart).inDays + 1).clamp(
          1,
          cycleLength,
        );
        start = cycleStart.subtract(Duration(days: cycleLength));
        end = start.add(Duration(days: elapsed - 1));
      case StatsFilter.customRange:
        final range = _statsDateRange;
        if (range == null) return null;
        final first = BudgetMath.dateOnly(range.start);
        final last = BudgetMath.dateOnly(range.end);
        final rangeLength = last.difference(first).inDays + 1;
        start = first.subtract(Duration(days: rangeLength));
        end = first.subtract(const Duration(days: 1));
    }
    return _flow(
      _transactions.where((tx) => BudgetMath.inRange(tx.date, start, end)),
      expense: true,
    );
  }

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
    final first = DateTime(now.year, now.month - (months - 1), 1);
    final firstIndex = first.year * 12 + first.month;
    var running = 0.0; // everything before the window
    final deltas = List<double>.filled(months, 0.0);
    for (final tx in _transactions) {
      if (tx.paymentMethod != wallet) continue;
      final signed = tx.isExpense ? -tx.amount : tx.amount;
      final index = tx.date.year * 12 + tx.date.month - firstIndex;
      if (index < 0) {
        running += signed;
      } else if (index < months) {
        deltas[index] += signed;
      }
    }
    final result = <MapEntry<DateTime, double>>[];
    for (var i = 0; i < months; i++) {
      running += deltas[i];
      result.add(
        MapEntry(DateTime(first.year, first.month + i, 1), roundMoney(running)),
      );
    }
    return result;
  }

  /// Income / expense per month for the last [months] months (oldest first).
  List<MonthTotals> monthlyTrend({int months = 6}) {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month - (months - 1), 1);
    final firstIndex = first.year * 12 + first.month;
    final income = List<double>.filled(months, 0.0);
    final expense = List<double>.filled(months, 0.0);
    // Only the rows newer than the first month of the window.
    final (lo, hi) = _dayWindow(BudgetMath.dayKey(first), null);
    for (var i = lo; i < hi; i++) {
      final tx = _transactions[i];
      if (tx.isTransfer) continue;
      final index = tx.date.year * 12 + tx.date.month - firstIndex;
      if (index < 0 || index >= months) continue;
      if (tx.isExpense) {
        expense[index] += tx.amount;
      } else {
        income[index] += tx.amount;
      }
    }
    return [
      for (var i = 0; i < months; i++)
        MonthTotals(
          DateTime(first.year, first.month + i, 1),
          roundMoney(income[i]),
          roundMoney(expense[i]),
        ),
    ];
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
  Future<bool> addTransfer({
    required String fromWallet,
    required String toWallet,
    required double amount,
    required DateTime date,
  }) async {
    final value = roundMoney(amount);
    if (fromWallet == toWallet || value <= 0) return false;
    final gid = newId();
    // One SQLite transaction: a half-saved transfer would break the balances.
    await AppDatabase.instance.batch(() async {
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
    });
    loadTransactions();
    return true;
  }

  /// Older versions saved lent / borrowed / paid-back rows as normal income
  /// and expense, which inflated every report. Marks them once so they only
  /// move wallet balances. Safe to run again (rows already marked are skipped).
  Future<void> repairDebtRows() async {
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.isTransfer) continue;
      final id = tx.id;
      if (id.startsWith('debt_') ||
          id.startsWith('dpay_') ||
          id.startsWith('settle_')) {
        tx.isTransfer = true;
        changed[tx.key] = tx;
      }
    }
    if (changed.isEmpty) return;
    await _txBox.putAll(changed);
    loadTransactions();
  }

  /// Real balance of a wallet today (all entries, not just up to a month).
  double walletBalanceNow(String walletName) => sumMoney(
    _transactions
        .where((tx) => tx.paymentMethod == walletName)
        .map((tx) => tx.isExpense ? -tx.amount : tx.amount),
  );

  /// Money a wallet already held before the app was used. It is dated before
  /// everything else, so it counts as money carried over, not as income.
  /// Calling it again changes the same entry instead of adding a second one.
  Future<void> setOpeningBalance(WalletItem wallet, double amount) async {
    final value = roundMoney(amount);
    final id = 'opening_${wallet.id}';
    final existing = _txById(id);
    if (value == 0) {
      if (existing != null) {
        await existing.delete();
        loadTransactions();
      }
      return;
    }
    var first = budgetStartDate;
    for (final tx in _transactions) {
      if (tx.date.isBefore(first)) first = tx.date;
    }
    final date = DateTime(first.year, first.month, first.day - 1);
    if (existing != null) {
      existing.amount = value.abs();
      existing.isExpense = value < 0;
      existing.date = date;
      existing.paymentMethod = wallet.name;
      await existing.save();
      loadTransactions();
      return;
    }
    await addTransaction(
      Transaction(
        id: id,
        title: 'Opening balance',
        amount: value.abs(),
        date: date,
        isExpense: value < 0,
        category: 'Transfer',
        paymentMethod: wallet.name,
        isTransfer: true,
      ),
    );
  }

  /// Makes the app match the real money: records the difference as a
  /// "Balance adjustment" (income if the wallet holds more than the app
  /// thought, expense if less). Returns the difference (0 = already equal).
  Future<double> adjustWalletBalance(WalletItem wallet, double actual) async {
    final diff = roundMoney(roundMoney(actual) - walletBalanceNow(wallet.name));
    if (diff == 0) return 0;
    await addTransaction(
      Transaction(
        id: 'adjust_${newId()}',
        title: 'Balance adjustment',
        amount: diff.abs(),
        date: DateTime.now(),
        isExpense: diff < 0,
        category: 'Other',
        paymentMethod: wallet.name,
      ),
    );
    return diff;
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
    if (title == 'Opening balance' || title == 'Balance adjustment') {
      return t(title);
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
      final budgets = Map<String, double>.of(categoryBudgets);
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
      final budgets = Map<String, double>.of(categoryBudgets);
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
    final changed = <dynamic, Transaction>{};
    for (final tx in _txBox.values) {
      if (tx.category == from && tx.isExpense == isExpense && !tx.isTransfer) {
        tx.category = to;
        changed[tx.key] = tx;
      }
    }
    if (changed.isNotEmpty) await _txBox.putAll(changed);
    for (final item in _recurringBox.values) {
      if (item.category == from && item.isExpense == isExpense) {
        item.category = to;
        await item.save();
      }
    }
  }

  // ==========================================
  // SMART SUGGESTIONS (title -> category / wallet / amount)
  // ==========================================
  TitleIndex get _titleIndex {
    final cached = _titleIndexCache;
    if (cached != null) return cached;
    final index = TitleIndex();
    // Habits of the last two years are plenty and keep this fast.
    final cutoff = BudgetMath.dayKey(
      DateTime.now().subtract(const Duration(days: 730)),
    );
    final (lo, hi) = _dayWindow(cutoff, null);
    for (var i = lo; i < hi; i++) {
      final tx = _transactions[i];
      if (tx.isTransfer) continue;
      index.add(
        title: tx.title,
        isExpense: tx.isExpense,
        category: tx.category,
        wallet: tx.paymentMethod,
        amount: tx.amount,
        date: tx.date,
      );
    }
    return _titleIndexCache = index;
  }

  /// Best guess for what the user is typing, or null. Only returns a
  /// category / wallet that still exists.
  TitleSuggestion? suggestFor(String title) {
    final s = _titleIndex.suggest(title);
    if (s == null) return null;
    final categories = s.isExpense ? expenseCategories : incomeCategories;
    if (!categories.contains(s.category) ||
        !_wallets.any((w) => w.name == s.wallet)) {
      return null;
    }
    return s;
  }

  // ==========================================
  // TEMPLATES (favourite entries)
  // ==========================================
  List<TemplateItem> _templates = [];
  List<TemplateItem> get templates => _templates;

  void loadTemplates() {
    _templates = _templateBox.values.toList()
      ..sort((a, b) {
        final byUse = b.uses.compareTo(a.uses);
        return byUse != 0 ? byUse : a.title.compareTo(b.title);
      });
    notifyListeners();
  }

  Future<void> addTemplate(TemplateItem template) async {
    template.title = template.title.trim();
    template.amount = roundMoney(template.amount);
    if (template.title.isEmpty) return;
    await _templateBox.add(template);
    loadTemplates();
  }

  /// Saves a transaction as a template (does nothing if an identical one exists).
  /// True when a template with the same title, type, category, wallet and
  /// amount is already saved (the Add screen fills its star from this).
  bool hasTemplateLike(Transaction tx) => _templates.any(
    (t) =>
        t.title.toLowerCase() == tx.title.trim().toLowerCase() &&
        t.category == tx.category &&
        t.paymentMethod == tx.paymentMethod &&
        t.isExpense == tx.isExpense &&
        t.amount == roundMoney(tx.amount),
  );

  Future<bool> saveAsTemplate(Transaction tx) async {
    if (hasTemplateLike(tx)) return false;
    await addTemplate(
      TemplateItem(
        id: newId(),
        title: tx.title,
        amount: tx.amount,
        isExpense: tx.isExpense,
        category: tx.category,
        paymentMethod: tx.paymentMethod,
      ),
    );
    return true;
  }

  Future<void> updateTemplate(
    TemplateItem template, {
    required String title,
    required double amount,
  }) async {
    final name = title.trim();
    if (name.isEmpty) return;
    template.title = name;
    template.amount = roundMoney(amount);
    await template.save();
    loadTemplates();
  }

  Future<void> deleteTemplate(TemplateItem template) async {
    await template.delete();
    loadTemplates();
  }

  /// One-tap add. A template with amount 0 needs an [amount].
  Future<bool> useTemplate(
    TemplateItem template, {
    double? amount,
    DateTime? date,
  }) async {
    final value = roundMoney(amount ?? template.amount);
    if (value <= 0) return false;
    await addTransaction(
      Transaction(
        id: newId(),
        title: template.title,
        amount: value,
        date: date ?? DateTime.now(),
        isExpense: template.isExpense,
        category: template.category,
        paymentMethod: template.paymentMethod,
      ),
    );
    template.uses++;
    await template.save();
    loadTemplates();
    return true;
  }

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
  /// Weekly / monthly / yearly report for the period that contains [anchor].
  PeriodReport reportFor(ReportPeriod period, DateTime anchor) {
    final key = 'report:${period.index}:${BudgetMath.dayKey(anchor)}';
    return _memo<PeriodReport>(key, () {
      final prevStart = ReportMath.periodStart(
        period,
        ReportMath.shift(period, anchor, -1),
      );
      final (lo, hi) = _dayWindow(
        BudgetMath.dayKey(prevStart),
        BudgetMath.dayKey(ReportMath.periodEnd(period, anchor)),
      );
      return ReportMath.build(
        transactions: _transactions.sublist(lo, hi),
        period: period,
        anchor: anchor,
        now: DateTime.now(),
      );
    });
  }

  /// 0 = off, 1 = weekly (Monday), 2 = monthly (1st). Returns false when
  /// the notification permission was refused.
  Future<bool> setReportReminder(int mode) async {
    final scheduler = reportReminderScheduler;
    if (scheduler != null) {
      final ok = await scheduler(
        mode,
        t('Your report is ready'),
        t('Open Expense Tracker to see how your spending went.'),
      );
      if (!ok && mode != 0) return false;
    }
    _reportReminder = mode;
    await _settings.put('reportReminder', mode);
    notifyListeners();
    return true;
  }

  /// Re-applies the saved report reminder (call at start-up).
  Future<void> syncReportReminder() async {
    final scheduler = reportReminderScheduler;
    if (scheduler == null) return;
    await scheduler(
      _reportReminder,
      t('Your report is ready'),
      t('Open Expense Tracker to see how your spending went.'),
    );
  }

  // ==========================================
  // USER GUIDE PROGRESS
  // ==========================================
  Map<String, int> get _guidePages => _memo<Map<String, int>>('guidePages', () {
    final raw = _settings.get('guidePages');
    if (raw is! Map) return <String, int>{};
    return {
      for (final e in raw.entries)
        if (e.value is int) e.key.toString(): e.value as int,
    };
  });

  Set<String> get _guideDone => _memo<Set<String>>('guideDone', () {
    final raw = _settings.get('guideDone');
    if (raw is! List) return <String>{};
    return {for (final e in raw) e.toString()};
  });

  int guidePage(String chapterId) => _guidePages[chapterId] ?? 0;

  bool isGuideDone(String chapterId) => _guideDone.contains(chapterId);

  int get guideDoneCount => _guideDone.length;

  void setGuidePage(String chapterId, int page) {
    final map = Map<String, int>.of(_guidePages)..[chapterId] = page;
    _settings.put('guidePages', map);
    notifyListeners();
  }

  void markGuideDone(String chapterId) {
    final set = Set<String>.of(_guideDone)..add(chapterId);
    _settings.put('guideDone', set.toList());
    notifyListeners();
  }

  void resetGuideProgress() {
    _settings.delete('guidePages');
    _settings.delete('guideDone');
    notifyListeners();
  }

  // ==========================================
  // ENVELOPE BUDGETS (limit + unused money carried over)
  // ==========================================
  Set<String> get _rolloverSet => _memo<Set<String>>('rollover', () {
    final raw = _settings.get('categoryRollover');
    if (raw is! List) return const <String>{};
    return {for (final e in raw) e.toString()};
  });

  bool isRollover(String category) => _rolloverSet.contains(category);

  void setCategoryRollover(String category, bool enabled) {
    final set = Set<String>.of(_rolloverSet);
    if (enabled) {
      set.add(category);
    } else {
      set.remove(category);
    }
    _settings.put('categoryRollover', set.toList());
    notifyListeners();
  }

  double? categoryLimit(String category) => categoryBudgets[category];

  /// Unused money from earlier cycles (0 when carry-over is off).
  double categoryCarry(String category) => _carries[category] ?? 0;

  /// Carry-over of every category that has a limit and the switch on.
  /// One pass over the ledger buckets spending into earlier cycles (up to 24).
  Map<String, double> get _carries => _memo<Map<String, double>>('carries', () {
    final budgets = categoryBudgets;
    final rollover = _rolloverSet;
    final active = <String>{
      for (final e in budgets.entries)
        if (e.value > 0 && rollover.contains(e.key)) e.key,
    };
    if (active.isEmpty) return const <String, double>{};

    const maxCycles = 24;
    final buckets = {
      for (final c in active) c: List<double>.filled(maxCycles + 1, 0.0),
    };
    final deepest = <String, int>{};
    final calendarMonths = _budgetStartDate == null;
    final start = budgetStartDate;
    final duration = budgetDuration;
    for (final tx in _transactions) {
      if (!tx.isExpense || tx.isTransfer) continue;
      final bucket = buckets[tx.category];
      if (bucket == null) continue;
      final k = EnvelopeMath.cycleIndex(
        currentStart: start,
        date: tx.date,
        durationDays: duration,
        calendarMonths: calendarMonths,
      );
      if (k < 1 || k > maxCycles) continue;
      bucket[k] += tx.amount;
      if (k > (deepest[tx.category] ?? 0)) deepest[tx.category] = k;
    }
    final result = <String, double>{};
    for (final c in active) {
      final depth = deepest[c] ?? 0;
      if (depth == 0) continue;
      final spent = [for (var k = depth; k >= 1; k--) buckets[c]![k]];
      result[c] = EnvelopeMath.carryIn(
        limit: budgets[c]!,
        spentPreviousCycles: spent,
      );
    }
    return result;
  });

  /// Limit + carried-over money for the current cycle.
  double categoryAvailable(String category) {
    final limit = categoryBudgets[category];
    if (limit == null) return 0;
    return roundMoney(limit + categoryCarry(category));
  }

  /// Sum of all category limits (money handed out to envelopes).
  double get totalAllocated => sumMoney(categoryBudgets.values);

  /// Money you can spend this cycle that no envelope has claimed yet.
  /// Negative = more is allocated than is available.
  double get unallocated => roundMoney(spendableIncome - totalAllocated);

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
  // SAVINGS PLAN: the Budget's savings go into goals
  // ==========================================
  // Each budget cycle the person confirms "I saved this month" and chooses
  // how much goes into each goal (a suggestion is prefilled). What was
  // confirmed is kept in the 'savingsLog' setting, so it can be undone and
  // is not added twice for the same cycle.

  String get _savingsCycleKey => '${BudgetMath.dayKey(budgetStartDate)}';

  Map<String, dynamic> get _savingsLog {
    final raw = _settings.get('savingsLog');
    return raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
  }

  /// This cycle's savings amount from the Budget page.
  double get plannedSavings => _plannedLocked;

  /// Savings confirmed in cycles that started before [date]. That money is
  /// set aside for good: it is not part of what can be spent later.
  double reservedSavingsBefore(DateTime date) {
    final limit = BudgetMath.dayKey(date);
    var total = 0.0;
    for (final e in _savingsLog.entries) {
      final key = int.tryParse(e.key);
      final value = e.value;
      if (key == null || key >= limit || value is! Map) continue;
      final amount = value['total'];
      if (amount is num) total += amount.toDouble();
    }
    return roundMoney(total);
  }

  /// Amount per goal id that was confirmed for this cycle, or null.
  Map<String, double>? get confirmedSavings {
    final entry = _savingsLog[_savingsCycleKey];
    if (entry is! Map) return null;
    final parts = entry['parts'];
    if (parts is! Map) return null;
    return <String, double>{
      for (final e in parts.entries)
        if (e.value is num) e.key.toString(): (e.value as num).toDouble(),
    };
  }

  double get confirmedSavingsTotal =>
      (confirmedSavings?.values ?? const <double>[]).fold<double>(
        0,
        (a, b) => a + b,
      );

  /// Prefilled split for the confirm sheet (the person can change it).
  Map<String, double> suggestedSavingsSplit() => SavingsPlan.suggest(
    budget: plannedSavings,
    goals: [
      for (final g in _goals)
        SavingsGoalInfo(
          id: g.id,
          saved: g.savedAmount,
          target: g.targetAmount,
          deadline: g.deadline,
        ),
    ],
    now: DateTime.now(),
  );

  /// Adds [amounts] (goal id -> money) to the goals and remembers it for this
  /// cycle. Returns false if nothing was saved (already confirmed, or no
  /// amount above zero for an existing goal).
  Future<bool> confirmSavings(Map<String, double> amounts) async {
    if (confirmedSavings != null) return false;
    final parts = <String, double>{};
    for (final g in _goals) {
      final v = roundMoney(amounts[g.id] ?? 0);
      if (v > 0) parts[g.id] = v;
    }
    if (parts.isEmpty) return false;

    await AppDatabase.instance.batch(() async {
      for (final g in _goals) {
        final v = parts[g.id];
        if (v == null) continue;
        g.savedAmount = GoalMath.applyChange(g.savedAmount, v);
        await g.save();
      }
      final log = _savingsLog;
      log[_savingsCycleKey] = <String, Object?>{
        'total': roundMoney(parts.values.fold<double>(0, (a, b) => a + b)),
        'parts': parts,
      };
      await _settings.put('savingsLog', log);
    });
    loadGoals();
    return true;
  }

  /// Takes this cycle's confirmed savings back out of the goals.
  Future<void> undoSavingsConfirmation() async {
    final parts = confirmedSavings;
    if (parts == null) return;
    await AppDatabase.instance.batch(() async {
      for (final g in _goals) {
        final v = parts[g.id];
        if (v == null) continue;
        g.savedAmount = GoalMath.applyChange(g.savedAmount, -v);
        await g.save();
      }
      final log = _savingsLog;
      log.remove(_savingsCycleKey);
      await _settings.put('savingsLog', log);
    });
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
    interval: item.intervalCount,
    now: DateTime.now(),
  );

  /// "Weekly", "Every 19 days", "Every 3 months", ... in the app language.
  String recurringLabel(int frequency, int interval) {
    final n = RecurringMath.clampInterval(interval);
    if (n == 1) {
      return t(switch (frequency) {
        RecurringMath.daily => 'Daily',
        RecurringMath.weekly => 'Weekly',
        RecurringMath.yearly => 'Yearly',
        _ => 'Monthly',
      });
    }
    return tf(
      switch (frequency) {
        RecurringMath.daily => 'Every {n} days',
        RecurringMath.weekly => 'Every {n} weeks',
        RecurringMath.yearly => 'Every {n} years',
        _ => 'Every {n} months',
      },
      {'n': '$n'},
    );
  }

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
        interval: item.intervalCount,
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
  List<DebtPayment> _payments = [];

  List<DebtItem> get activeDebts => _debts.where((d) => !d.isSettled).toList();
  List<DebtItem> get settledDebts => _debts.where((d) => d.isSettled).toList();

  /// Repayments of one debt, oldest first.
  List<DebtPayment> debtPayments(String debtId) => [
    for (final p in _payments)
      if (p.debtId == debtId) p,
  ]..sort((a, b) => a.date.compareTo(b.date));

  /// Call after changing [_payments] without a notifyListeners() in between.
  void _invalidateDebtMemo() {
    _memoCache.remove('paid');
    _memoCache.remove('people');
    _memoCache.remove('legacy');
  }

  Map<String, double> get _paidByDebt => _memo<Map<String, double>>('paid', () {
    final map = <String, double>{};
    for (final p in _payments) {
      map[p.debtId] = (map[p.debtId] ?? 0) + p.amount;
    }
    return map;
  });

  /// Money already paid back. Debts settled before partial payments existed
  /// count as fully paid.
  double paidOf(DebtItem d) {
    final paid = _paidByDebt[d.id];
    if (paid != null) return roundMoney(paid);
    // Settled in one step by an older version: a `settle_<id>` entry exists.
    if (d.isSettled && _legacySettled.contains(d.id)) return d.amount;
    return 0.0;
  }

  Set<String> get _legacySettled => _memo<Set<String>>('legacy', () {
    final ids = <String>{};
    for (final tx in _transactions) {
      if (tx.id.startsWith('settle_')) ids.add(tx.id.substring(7));
    }
    return ids;
  });

  double remainingOf(DebtItem d) => DebtMath.remaining(d.amount, paidOf(d));

  double _debtSum(
    Iterable<DebtItem> debts,
    bool owedToMe, {
    required bool openAmount,
  }) => sumMoney(
    debts
        .where((d) => d.isOwedToMe == owedToMe)
        .map((d) => openAmount ? remainingOf(d) : d.amount),
  );

  // Active totals are what is still open (after partial payments).
  double get activeOwedToMe => _debtSum(activeDebts, true, openAmount: true);
  double get activeIOwe => _debtSum(activeDebts, false, openAmount: true);
  double get activeNetDebt => roundMoney(activeOwedToMe - activeIOwe);

  double get settledOwedToMe => _debtSum(settledDebts, true, openAmount: false);
  double get settledIOwe => _debtSum(settledDebts, false, openAmount: false);
  double get settledNetDebt => roundMoney(settledOwedToMe - settledIOwe);

  void loadDebts() {
    _debts = _debtBox.values.toList();
    _debts.sort((a, b) => b.date.compareTo(a.date));
    _payments = _paymentBox.values.toList();
    notifyListeners();
  }

  /// Open debts grouped by person (largest first).
  List<PersonDebtSummary> get debtsByPerson =>
      _memo<List<PersonDebtSummary>>('people', () {
        final groups = <String, List<DebtItem>>{};
        for (final d in _debts) {
          if (d.isSettled) continue;
          groups.putIfAbsent(DebtMath.personKey(d.personName), () => []).add(d);
        }
        final result = <PersonDebtSummary>[];
        groups.forEach((key, list) {
          var owed = 0.0;
          var iOwe = 0.0;
          DateTime? nextDue;
          for (final d in list) {
            if (d.isOwedToMe) {
              owed += remainingOf(d);
            } else {
              iOwe += remainingOf(d);
            }
            final due = d.dueDate;
            if (due != null && (nextDue == null || due.isBefore(nextDue))) {
              nextDue = due;
            }
          }
          result.add(
            PersonDebtSummary(
              key,
              list.first.personName,
              roundMoney(owed),
              roundMoney(iOwe),
              nextDue,
              list,
            ),
          );
        });
        result.sort(
          (a, b) => (b.owedToMe + b.iOwe).compareTo(a.owedToMe + a.iOwe),
        );
        return result;
      });

  /// Names used before, most recent first (for suggestions).
  List<String> get knownPeople {
    final seen = <String>{};
    final names = <String>[];
    for (final d in _debts) {
      if (seen.add(DebtMath.personKey(d.personName))) names.add(d.personName);
    }
    return names;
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
        isExpense: debt.isOwedToMe, // money leaves (lent) / arrives (borrowed)
        category: 'Other',
        paymentMethod: debt.paymentMethod,
        // Lending / borrowing moves money between you and another person.
        // It changes the wallet but is not income or expense.
        isTransfer: true,
      ),
    );
    loadDebts();
    await _syncDebtReminder(debt);
  }

  Future<void> updateDebt(
    DebtItem debt,
    String newName,
    double newAmount,
    bool newIsOwedToMe,
    DateTime newDate,
    String newPaymentMethod,
    DateTime? newSettledDate, {
    DateTime? dueDate,
    bool clearDueDate = false,
    String? note,
  }) async {
    final paid = paidOf(debt);
    debt.personName = newName;
    // The amount can never drop below what was already paid back.
    debt.amount = roundMoney(newAmount < paid ? paid : newAmount);
    debt.isOwedToMe = newIsOwedToMe;
    debt.date = newDate;
    debt.paymentMethod = newPaymentMethod;
    if (clearDueDate) {
      debt.dueDate = null;
    } else if (dueDate != null) {
      debt.dueDate = dueDate;
    }
    if (note != null) debt.note = note.trim();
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

    // Debts settled in one go before partial payments existed.
    final settled = _txById('settle_${debt.id}');
    if (settled != null) {
      settled.title = _settleTitle(debt);
      settled.amount = debt.amount;
      if (newSettledDate != null) settled.date = newSettledDate;
      settled.isExpense = !debt.isOwedToMe;
      settled.paymentMethod = debt.paymentMethod;
      await settled.save();
    }

    for (final payment in debtPayments(debt.id)) {
      final tx = _txById('dpay_${payment.id}');
      if (tx != null) {
        tx.title = _settleTitle(debt);
        tx.isExpense = !debt.isOwedToMe;
        await tx.save();
      }
    }

    await _refreshSettled(debt);
    loadDebts();
    loadTransactions();
    await _syncDebtReminder(debt);
  }

  /// Keeps `isSettled` / `settledDate` in line with the payments.
  Future<void> _refreshSettled(DebtItem d) async {
    final settled = remainingOf(d) <= 0;
    if (settled && !d.isSettled) {
      d.isSettled = true;
      final mine = debtPayments(d.id);
      d.settledDate = mine.isEmpty ? DateTime.now() : mine.last.date;
    } else if (!settled && d.isSettled) {
      d.isSettled = false;
      d.settledDate = null;
    }
    await d.save();
  }

  /// Records a (partial) repayment. The amount is capped at what is still
  /// open. Returns false when there is nothing to pay.
  Future<bool> addPayment(
    DebtItem debt,
    double amount, {
    DateTime? date,
    String? wallet,
  }) async {
    final left = remainingOf(debt);
    var value = roundMoney(amount);
    if (value <= 0 || left <= 0) return false;
    if (value > left) value = left;
    final when = date ?? DateTime.now();
    final payment = DebtPayment(
      id: newId(),
      debtId: debt.id,
      amount: value,
      date: when,
      paymentMethod: wallet ?? debt.paymentMethod,
    );
    await _paymentBox.add(payment);
    _payments.add(payment);
    _invalidateDebtMemo();
    await addTransaction(
      Transaction(
        id: 'dpay_${payment.id}',
        title: _settleTitle(debt),
        amount: value,
        date: when,
        isExpense: !debt.isOwedToMe, // the opposite of the original
        category: 'Other',
        paymentMethod: payment.paymentMethod,
        isTransfer: true, // paying a debt back is not an expense
      ),
    );
    await _refreshSettled(debt);
    loadDebts();
    await _syncDebtReminder(debt);
    return true;
  }

  /// Pays everything that is still open.
  Future<void> settleDebt(DebtItem debt) async {
    final left = remainingOf(debt);
    if (left > 0) {
      await addPayment(debt, left);
    } else {
      debt.isSettled = true;
      debt.settledDate ??= DateTime.now();
      await debt.save();
      loadDebts();
      await _syncDebtReminder(debt);
    }
  }

  Future<void> deletePayment(DebtPayment payment) async {
    DebtItem? debt;
    for (final d in _debts) {
      if (d.id == payment.debtId) debt = d;
    }
    await _deleteTxById('dpay_${payment.id}');
    _payments.removeWhere((p) => p.id == payment.id);
    _invalidateDebtMemo();
    await payment.delete();
    if (debt != null) {
      await _refreshSettled(debt);
      await _syncDebtReminder(debt);
    }
    loadDebts();
    loadTransactions();
  }

  Future<void> _removeAllPayments(DebtItem debt) async {
    for (final payment in debtPayments(debt.id)) {
      await _deleteTxById('dpay_${payment.id}');
      await payment.delete();
    }
    _payments.removeWhere((p) => p.debtId == debt.id);
    _invalidateDebtMemo();
    await _deleteTxById('settle_${debt.id}'); // legacy one-step settle
  }

  Future<void> unsettleDebt(DebtItem debt) async {
    await _removeAllPayments(debt);
    debt.isSettled = false;
    debt.settledDate = null;
    await debt.save();
    loadDebts();
    loadTransactions();
    await _syncDebtReminder(debt);
  }

  Future<void> deleteDebt(DebtItem debt) async {
    final debtId = debt.id;
    await _removeAllPayments(debt);
    final reminderId = notificationIdFor('debt:$debtId');
    await debt.delete();
    await _deleteTxById('debt_$debtId');
    loadDebts();
    loadTransactions();
    await debtReminderScheduler?.call(reminderId, null, '', '');
  }

  /// Pays every open debt with one person (oldest first). Returns how many.
  Future<int> settleAllWith(String personKey) async {
    final open =
        activeDebts
            .where((d) => DebtMath.personKey(d.personName) == personKey)
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    var count = 0;
    for (final d in open) {
      if (await addPayment(d, remainingOf(d))) count++;
    }
    return count;
  }

  // ----- Split a bill with friends -----
  /// I paid [total] from [wallet]. My own share becomes an expense; each
  /// friend's share becomes a debt they owe me. Returns false when the
  /// shares do not fit into the total.
  Future<bool> splitBill({
    required String title,
    required double total,
    required String wallet,
    required String category,
    required DateTime date,
    required List<SplitShare> friends,
    DateTime? dueDate,
  }) async {
    final bill = roundMoney(total);
    final shares = [
      for (final f in friends)
        if (f.name.trim().isNotEmpty && f.amount > 0) f,
    ];
    final mine = SplitMath.myShare(bill, shares.map((f) => f.amount));
    if (bill <= 0 || title.trim().isEmpty || shares.isEmpty || mine < 0) {
      return false;
    }
    if (mine > 0) {
      await addTransaction(
        Transaction(
          id: newId(),
          title: title.trim(),
          amount: mine,
          date: date,
          isExpense: true,
          category: category,
          paymentMethod: wallet,
        ),
      );
    }
    for (final f in shares) {
      await addDebt(
        DebtItem(
          id: newId(),
          personName: f.name.trim(),
          amount: f.amount,
          date: date,
          isOwedToMe: true,
          paymentMethod: wallet,
          dueDate: dueDate,
          note: title.trim(),
        ),
      );
    }
    return true;
  }

  /// A polite message to send to someone who owes me money.
  String reminderMessage(DebtItem debt, String dateText) => tf(
    'Hi {name}, a friendly reminder about {amount} that I lent you on {date}. Could you send it when you can? Thank you!',
    {
      'name': debt.personName,
      'amount': MoneyFormat(_currencySymbol).format(remainingOf(debt)),
      'date': dateText,
    },
  );

  /// Same message, for everything one person owes me in total.
  String personReminderMessage(PersonDebtSummary person, String dateText) => tf(
    'Hi {name}, a friendly reminder about {amount} that I lent you on {date}. Could you send it when you can? Thank you!',
    {
      'name': person.name,
      'amount': MoneyFormat(_currencySymbol).format(person.owedToMe),
      'date': dateText,
    },
  );

  // ----- Due-date reminders -----
  Future<void> _syncDebtReminder(DebtItem d) async {
    final scheduler = debtReminderScheduler;
    if (scheduler == null) return;
    final id = notificationIdFor('debt:${d.id}');
    DateTime? when;
    final due = d.dueDate;
    if (!d.isSettled && due != null) {
      final at = DateTime(due.year, due.month, due.day, 9);
      if (at.isAfter(DateTime.now())) when = at;
    }
    final amount = moneyFormat.format(remainingOf(d));
    final body = d.isOwedToMe
        ? tf('{name} owes you {amount}', {
            'name': d.personName,
            'amount': amount,
          })
        : tf('You owe {name} {amount}', {
            'name': d.personName,
            'amount': amount,
          });
    await scheduler(id, when, t('Debt due'), body);
  }

  /// Re-applies every reminder (call at start-up). Settled debts are cancelled.
  Future<void> syncAllDebtReminders() async {
    for (final d in List<DebtItem>.of(_debts)) {
      await _syncDebtReminder(d);
    }
  }
}
