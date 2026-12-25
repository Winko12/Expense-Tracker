import 'dart:io';

import 'package:csv/csv.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_database.dart';
import '../guide/guide_content.dart';
import '../logic/app_fonts.dart';
import '../logic/csv_import.dart';
import '../providers/expense_provider.dart';
import '../services/backup_codec.dart';
import '../services/backup_service.dart';
import '../services/backup_share.dart';
import '../theme/app_colors.dart';
import '../widgets/common/app_toast.dart';
import 'category_settings_screen.dart';
import 'font_settings_screen.dart';
import 'guide_screen.dart';
import 'templates_screen.dart';
import 'wallet_settings_screen.dart';
import '../services/app_log.dart';

/// The four groups on the Settings tab.
enum SettingsGroup { appearance, money, security, data }

class SettingsScreen extends StatelessWidget {
  /// null = the Settings tab itself; otherwise the page of that group.
  final SettingsGroup? group;
  const SettingsScreen({super.key, this.group});

  Future<void> _exportAndShareCSV(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    // Transfers only move money between wallets, they are not part of a report.
    final transactions = provider.transactions
        .where((tx) => !tx.isTransfer)
        .toList();
    if (transactions.isEmpty) {
      _snack(context, provider.t('Nothing to export'));
      return;
    }
    List<List<dynamic>> csvData = [
      ['Date', 'Title', 'Category', 'Wallet', 'Type', 'Amount', 'Note'],
    ];
    for (var tx in transactions) {
      csvData.add([
        DateFormat('yyyy-MM-dd').format(tx.date),
        tx.title,
        tx.category,
        tx.paymentMethod,
        tx.isExpense ? 'Expense' : 'Income',
        tx.amount,
        tx.note,
      ]);
    }
    String csvString = Csv().encode(csvData);
    final directory = await getTemporaryDirectory();
    final path = '${directory.path}/My_Expenses_Report.csv';
    // BOM so Excel opens Burmese text correctly.
    await File(path).writeAsString('\uFEFF$csvString');
    if (!context.mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        text: 'Here is my latest expense report!',
        sharePositionOrigin: box != null
            ? box.localToGlobal(Offset.zero) & box.size
            : null,
      ),
    );
  }

  /// Read-only check of the saved data (see AppDatabase.checkHealth).
  Future<void> _checkDataHealth(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    final report = await AppDatabase.instance.checkHealth();
    if (!context.mounted) return;
    final message = report.isHealthy
        ? provider.tf('Your data looks healthy ({count} transactions).', {
            'count': '${report.rowCounts['transactions'] ?? 0}',
          })
        : '${provider.t('Some problems were found. Export a backup first.')}\n'
              '${provider.tf('Duplicates: {dup}, unpaired transfers: {unp}, orphan payments: {orp}', {'dup': '${report.duplicateIds}', 'unp': '${report.unpairedTransfers}', 'orp': '${report.orphanPayments}'})}';
    await showCupertinoDialog<void>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Check data health')),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(ctx),
            child: Text(provider.t('OK')),
          ),
        ],
      ),
    );
  }

  void _confirmClearData(BuildContext context, ExpenseProvider provider) {
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Are you sure?')),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(provider.t('This action cannot be undone.')),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              provider.clearAllData();
              Navigator.pop(ctx);
            },
            child: Text(provider.t('Delete All')),
          ),
        ],
      ),
    );
  }

  // NEW: Currency Edit Dialog
  void _showCurrencyDialog(BuildContext context, ExpenseProvider provider) {
    final controller = TextEditingController(text: provider.currencySymbol);
    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Currency Symbol')),
        content: Padding(
          padding: const EdgeInsets.only(top: 10.0),
          child: CupertinoTextField(
            controller: controller,
            placeholder: '\$, Ks, MMK, €...',
            autofocus: true,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                provider.updateCurrencySymbol(controller.text.trim());
              }
              Navigator.pop(ctx);
            },
            child: Text(provider.t('Save')),
          ),
        ],
      ),
    );
  }

  /// Most messages here are problems; pass `isError: false` for good news.
  void _snack(BuildContext context, String message, {bool isError = true}) {
    AppToast.show(ScaffoldMessenger.of(context), message, isError: isError);
  }

  // ---------- App lock ----------
  Future<void> _toggleAppLock(
    BuildContext context,
    ExpenseProvider provider,
    bool enable,
  ) async {
    final auth = LocalAuthentication();
    try {
      if (!await auth.isDeviceSupported()) {
        if (context.mounted) {
          _snack(
            context,
            provider.t('Set up a screen lock on your device first.'),
          );
        }
        return;
      }
      // Both turning the lock on and off requires authentication.
      final ok = await auth.authenticate(
        localizedReason: provider.t('Authenticate to turn on App Lock'),
      );
      if (ok) provider.setAppLockEnabled(enable);
    } catch (e, s) {
      // Cancelled or failed: keep the current setting.
      AppLog.error('app lock setting', e, s);
    }
  }

  // ---------- Report reminder ----------
  String _reportReminderLabel(ExpenseProvider provider) {
    switch (provider.reportReminder) {
      case 1:
        return provider.t('Every Monday');
      case 2:
        return provider.t('Every 1st of the month');
    }
    return provider.t('Off');
  }

  void _pickReportReminder(BuildContext context, ExpenseProvider provider) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(provider.t('Report Reminder')),
        actions: [
          for (final mode in [0, 1, 2])
            CupertinoActionSheetAction(
              isDefaultAction: mode == provider.reportReminder,
              onPressed: () async {
                Navigator.pop(ctx);
                final ok = await provider.setReportReminder(mode);
                if (!ok && context.mounted) {
                  _snack(
                    context,
                    provider.t(
                      'Notifications are blocked. Allow them in system settings.',
                    ),
                  );
                }
              },
              child: Text(
                mode == 0
                    ? provider.t('Off')
                    : mode == 1
                    ? provider.t('Every Monday')
                    : provider.t('Every 1st of the month'),
              ),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(provider.t('Cancel')),
        ),
      ),
    );
  }

  // ---------- Auto-lock ----------
  static const List<int> _autoLockChoices = [0, 30, 60, 300, 900];

  String _autoLockLabel(ExpenseProvider provider, int seconds) {
    switch (seconds) {
      case 0:
        return provider.t('Immediately');
      case 30:
        return provider.t('30 seconds');
      case 60:
        return provider.t('1 minute');
      case 300:
        return provider.t('5 minutes');
      case 900:
        return provider.t('15 minutes');
    }
    return '$seconds s';
  }

  void _pickAutoLock(BuildContext context, ExpenseProvider provider) {
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(provider.t('Auto-lock')),
        actions: [
          for (final s in _autoLockChoices)
            CupertinoActionSheetAction(
              isDefaultAction: s == provider.autoLockSeconds,
              onPressed: () {
                provider.setAutoLockSeconds(s);
                Navigator.pop(ctx);
              },
              child: Text(_autoLockLabel(provider, s)),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(provider.t('Cancel')),
        ),
      ),
    );
  }

  // ---------- Daily reminder ----------
  Future<void> _toggleReminder(
    BuildContext context,
    ExpenseProvider provider,
    bool enable,
  ) async {
    final ok = await provider.setReminderEnabled(enable);
    if (!ok && context.mounted) {
      _snack(
        context,
        provider.t('Notifications are blocked. Allow them in system settings.'),
      );
    }
  }

  void _pickReminderTime(BuildContext context, ExpenseProvider provider) {
    var picked = DateTime(
      2000,
      1,
      1,
      provider.reminderHour,
      provider.reminderMinute,
    );
    showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 300,
        color: CupertinoColors.systemBackground.resolveFrom(ctx),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: CupertinoButton(
                child: Text(provider.t('Done')),
                onPressed: () {
                  provider.updateReminderTime(picked.hour, picked.minute);
                  Navigator.pop(ctx);
                },
              ),
            ),
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                initialDateTime: picked,
                onDateTimeChanged: (value) => picked = value,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Backup / restore / import ----------
  Future<void> _exportBackup(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    try {
      await shareBackup(context, provider);
    } catch (e, s) {
      AppLog.error('backup export', e, s);
      if (context.mounted) _snack(context, provider.t('Invalid file'));
    }
  }

  /// Copies the list of quietly handled problems so it can be pasted into a
  /// message. Holds no amounts or entries (see AppLog).
  Future<void> _copyDiagnostics(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    if (AppLog.isEmpty) {
      _snack(context, provider.t('No problems recorded'), isError: false);
      return;
    }
    await Clipboard.setData(ClipboardData(text: AppLog.dump()));
    if (context.mounted) {
      _snack(context, provider.t('Copied'), isError: false);
    }
  }

  String _backupSubtitle(ExpenseProvider provider) {
    final last = provider.lastBackupAt;
    if (last == null) return provider.t('No backup yet');
    return '${provider.t('Last backup')}: '
        '${DateFormat('MMM dd, yyyy').format(last)}';
  }

  Future<void> _restoreBackup(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    final text = await BackupService.pickTextFile();
    if (text == null || !context.mounted) return;
    final BackupData data;
    try {
      data = BackupCodec.decode(text);
    } catch (e) {
      AppLog.error('backup file check', e);
      _snack(context, provider.t('Invalid file'));
      return;
    }
    final choice = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Restore Backup (JSON)')),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(
            '${provider.t('Merge keeps your current data and adds the new items.')}\n\n'
            '${provider.t('Replace deletes your current data first.')}',
          ),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            child: Text(provider.t('Merge')),
            onPressed: () => Navigator.pop(ctx, 'merge'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            child: Text(provider.t('Replace')),
            onPressed: () => Navigator.pop(ctx, 'replace'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    final summary = await BackupService.restore(
      data,
      replace: choice == 'replace',
      provider: provider,
    );
    if (!context.mounted) return;
    _snack(context, _summaryText(provider, summary), isError: false);
  }

  Future<void> _importCsv(
    BuildContext context,
    ExpenseProvider provider,
  ) async {
    final text = await BackupService.pickTextFile();
    if (text == null || !context.mounted) return;
    final CsvImportResult parsed;
    try {
      parsed = parseTransactionsCsv(text);
    } catch (e) {
      AppLog.error('csv file check', e);
      _snack(context, provider.t('Invalid file'));
      return;
    }
    final summary = await BackupService.importCsv(parsed, provider);
    if (!context.mounted) return;
    _snack(context, _summaryText(provider, summary), isError: false);
  }

  String _summaryText(ExpenseProvider provider, ImportSummary s) =>
      '${provider.t('Import complete')}: ${provider.t('Imported')} ${s.imported}, '
      '${provider.t('Skipped')} ${s.skipped}';

  // NEW: Open Telegram Function
  Future<void> _launchTelegram() async {
    final Uri url = Uri.parse('https://t.me/winko6');
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      debugPrint('Could not launch $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    switch (group) {
      case null:
        return _buildHome(context, provider);
      case SettingsGroup.appearance:
        return _groupPage(context, provider.t('Appearance'), [
          _section(context, [
            _buildIOSListTile(
              icon: CupertinoIcons.globe,
              iconColor: AppColors.accent,
              title: provider.t('Language'),
              trailingText: provider.isBurmese ? 'မြန်မာ' : 'English',
              onTap: () => provider.toggleLanguage(),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.textformat,
              iconColor: Colors.deepOrange,
              title: provider.t('Fonts'),
              trailingText: AppFonts.englishById(provider.englishFontId).label,
              onTap: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) => const FontSettingsScreen(),
                ),
              ),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.money_dollar_circle_fill,
              iconColor: AppColors.positive,
              title: provider.t('Currency Symbol'),
              trailingText: provider.currencySymbol,
              onTap: () => _showCurrencyDialog(context, provider),
            ),
            _buildSwitchTile(
              icon: CupertinoIcons.square_grid_2x2_fill,
              iconColor: AppColors.accent,
              title: provider.t('Simple view'),
              value: provider.simpleMode,
              onChanged: provider.setSimpleMode,
            ),
          ]).animate().fade(delay: 50.ms).slideY(begin: 0.1, end: 0),
        ]);
      case SettingsGroup.money:
        return _groupPage(context, provider.t('Money Setup'), [
          _section(context, [
            _buildIOSListTile(
              icon: CupertinoIcons.square_list_fill,
              iconColor: AppColors.accent,
              title: provider.t('Manage Categories'),
              onTap: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) => const CategorySettingsScreen(),
                ),
              ),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.creditcard_fill,
              iconColor: AppColors.accent,
              title: provider.t('Manage Wallets'),
              onTap: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) => const WalletSettingsScreen(),
                ),
              ),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.star_fill,
              iconColor: AppColors.accent,
              title: provider.t('Templates'),
              onTap: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (context) => const TemplatesScreen(),
                ),
              ),
            ),
          ]).animate().fade(delay: 100.ms).slideY(begin: 0.1, end: 0),
        ]);
      case SettingsGroup.security:
        return _groupPage(context, provider.t('Reminders & Security'), [
          _sectionTitle(provider.t('Reminders')),
          _section(context, [
            _buildIOSListTile(
              icon: CupertinoIcons.bell_circle_fill,
              iconColor: AppColors.accent,
              title: provider.t('Report Reminder'),
              trailingText: _reportReminderLabel(provider),
              onTap: () => _pickReportReminder(context, provider),
            ),
            _buildSwitchTile(
              icon: CupertinoIcons.bell_fill,
              iconColor: AppColors.accent,
              title: provider.t('Daily Reminder'),
              value: provider.reminderEnabled,
              onChanged: (v) => _toggleReminder(context, provider, v),
            ),
            if (provider.reminderEnabled)
              _buildIOSListTile(
                icon: CupertinoIcons.clock_fill,
                iconColor: Colors.blueGrey,
                title: provider.t('Reminder Time'),
                trailingText: TimeOfDay(
                  hour: provider.reminderHour,
                  minute: provider.reminderMinute,
                ).format(context),
                onTap: () => _pickReminderTime(context, provider),
              ),
          ]).animate().fade(delay: 150.ms).slideY(begin: 0.1, end: 0),

          const SizedBox(height: 28),
          _sectionTitle(provider.t('Privacy & Security')),
          _section(context, [
            _buildSwitchTile(
              icon: CupertinoIcons.lock_fill,
              iconColor: Colors.grey,
              title: provider.t('App Lock'),
              value: provider.appLockEnabled,
              onChanged: (v) => _toggleAppLock(context, provider, v),
            ),
            if (provider.appLockEnabled)
              _buildIOSListTile(
                icon: CupertinoIcons.timer,
                iconColor: Colors.blueGrey,
                title: provider.t('Auto-lock'),
                trailingText: _autoLockLabel(
                  provider,
                  provider.autoLockSeconds,
                ),
                onTap: () => _pickAutoLock(context, provider),
              ),
            _buildSwitchTile(
              icon: CupertinoIcons.eye_slash_fill,
              iconColor: Colors.deepPurple,
              title: provider.t('Privacy Mode'),
              value: provider.privacyMode,
              onChanged: provider.setPrivacyMode,
            ),
            _buildSwitchTile(
              icon: CupertinoIcons.camera_viewfinder,
              iconColor: AppColors.negative,
              title: provider.t('Block Screenshots'),
              value: provider.screenSecure,
              onChanged: provider.setScreenSecure,
            ),
          ]).animate().fade(delay: 200.ms).slideY(begin: 0.1, end: 0),
        ]);
      case SettingsGroup.data:
        return _groupPage(context, provider.t('Data'), [
          _section(context, [
            _buildIOSListTile(
              icon: CupertinoIcons.share_up,
              iconColor: AppColors.accent,
              title: provider.t('Export Data (CSV)'),
              onTap: () => _exportAndShareCSV(context, provider),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.cloud_upload_fill,
              iconColor: AppColors.accent,
              title: provider.t('Export Backup (JSON)'),
              subtitle: _backupSubtitle(provider),
              onTap: () => _exportBackup(context, provider),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.cloud_download_fill,
              iconColor: Colors.cyan,
              title: provider.t('Restore Backup (JSON)'),
              onTap: () => _restoreBackup(context, provider),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.doc_text_fill,
              iconColor: Colors.brown,
              title: provider.t('Import CSV'),
              onTap: () => _importCsv(context, provider),
            ),
            _buildIOSListTile(
              icon: CupertinoIcons.heart_fill,
              iconColor: AppColors.accent,
              title: provider.t('Check data health'),
              onTap: () => _checkDataHealth(context, provider),
            ),
          ]).animate().fade(delay: 250.ms).slideY(begin: 0.1, end: 0),

          const SizedBox(height: 28),
          _sectionTitle(provider.t('Danger Zone')),
          _section(context, [
            _buildIOSListTile(
              icon: CupertinoIcons.trash_fill,
              iconColor: AppColors.negative,
              title: provider.t('Clear All Data'),
              isDestructive: true,
              onTap: () => _confirmClearData(context, provider),
            ),
          ]).animate().fade(delay: 350.ms).slideY(begin: 0.1, end: 0),
        ]);
    }
  }

  /// The Settings tab: four groups, each opens its own page.
  Widget _buildHome(BuildContext context, ExpenseProvider provider) {
    Widget groupTile(
      IconData icon,
      Color color,
      String title,
      String summary,
      SettingsGroup g,
    ) {
      return _section(context, [
        _buildIOSListTile(
          icon: icon,
          iconColor: color,
          title: title,
          subtitle: summary,
          onTap: () => Navigator.push(
            context,
            CupertinoPageRoute(builder: (_) => SettingsScreen(group: g)),
          ),
        ),
      ]);
    }

    return ListView(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + kToolbarHeight - 30,
        left: 16,
        right: 16,
        bottom: 20,
      ),
      children: [
        groupTile(
          CupertinoIcons.paintbrush_fill,
          AppColors.accent,
          provider.t('Appearance'),
          '${provider.isBurmese ? 'မြန်မာ' : 'English'} · '
          '${provider.currencySymbol}',
          SettingsGroup.appearance,
        ),
        const SizedBox(height: 12),
        groupTile(
          CupertinoIcons.creditcard_fill,
          AppColors.accent,
          provider.t('Money Setup'),
          '${provider.t('Wallets')} ${provider.activeWallets.length} · '
          '${provider.t('Templates')} ${provider.templates.length}',
          SettingsGroup.money,
        ),
        const SizedBox(height: 12),
        groupTile(
          CupertinoIcons.lock_shield_fill,
          AppColors.accent,
          provider.t('Reminders & Security'),
          '${provider.t('App Lock')}: '
          '${provider.t(provider.appLockEnabled ? 'On' : 'Off')}',
          SettingsGroup.security,
        ),
        const SizedBox(height: 12),
        groupTile(
          CupertinoIcons.archivebox_fill,
          AppColors.accent,
          provider.t('Data'),
          'CSV · JSON',
          SettingsGroup.data,
        ),
        const SizedBox(height: 28),
        _sectionTitle(provider.t('Help & Support')),
        _section(context, [
          _buildIOSListTile(
            icon: CupertinoIcons.book_fill,
            iconColor: Colors.indigoAccent,
            title: provider.t('User Guide'),
            trailingText: '${provider.guideDoneCount}/${guideChapters.length}',
            onTap: () => Navigator.push(
              context,
              CupertinoPageRoute(builder: (context) => const GuideScreen()),
            ),
          ),
          _buildIOSListTile(
            icon: CupertinoIcons.paperplane_fill,
            iconColor: Colors.blueAccent,
            title: provider.t('Contact Me'),
            // trailingText: '@winko6',
            onTap: _launchTelegram,
          ),
          _buildIOSListTile(
            icon: CupertinoIcons.doc_on_clipboard,
            iconColor: AppColors.accent,
            title: provider.t('Copy diagnostic info'),
            onTap: () => _copyDiagnostics(context, provider),
          ),
        ]).animate().fade(delay: 300.ms).slideY(begin: 0.1, end: 0),
      ],
    );
  }

  /// A page for one group: same background as the other pushed screens.
  Widget _groupPage(BuildContext context, String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(color: AppColors.pageOf(isDark)),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: children,
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: Colors.grey[600],
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// A rounded group of tiles with dividers between them.
  Widget _section(BuildContext context, List<Widget> tiles) {
    final bgColor = AppColors.of(context).card;
    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const Divider(height: 0, indent: 56),
            tiles[i],
          ],
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required bool value,
    bool isDestructive = false,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(
          icon,
          color: isDestructive ? AppColors.negative : Colors.grey,
          size: 22,
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
        ),
        trailing: CupertinoSwitch(value: value, onChanged: onChanged),
      ),
    );
  }

  Widget _buildIOSListTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? trailingText,
    String? subtitle,
    bool isDestructive = false,
    required VoidCallback onTap,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Icon(
          icon,
          color: isDestructive ? AppColors.negative : Colors.grey,
          size: 22,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w600,

            fontSize: 16,
            color: isDestructive ? AppColors.negative : null,
          ),
        ),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingText != null)
              Text(
                trailingText,
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
            if (trailingText != null) const SizedBox(width: 8),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 18,
              color: Colors.grey,
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
