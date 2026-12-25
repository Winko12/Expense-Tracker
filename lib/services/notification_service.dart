import 'dart:io' show Platform;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'app_log.dart';

/// Daily "record your expenses" reminder.
///
/// The reminder is scheduled in UTC at the UTC equivalent of the chosen local
/// time and repeats daily. The app re-schedules on every start (see
/// ExpenseProvider.syncReminder), so the time follows the phone's current UTC
/// offset. An inexact alarm is used on purpose: it needs no special
/// "exact alarm" permission and a reminder does not have to be to-the-second.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const int _dailyReminderId = 1001;

  static Future<void> _init() async {
    if (_ready) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    _ready = true;
  }

  /// Asks for the notification permission (only prompts if undecided).
  static Future<bool> requestPermission() async {
    await _init();
    return _requestPermission();
  }

  /// Immediate notification (budget alerts). Silently does nothing when
  /// notifications are not allowed.
  static Future<void> showAlert(String title, String body) async {
    try {
      await _init();
      await _plugin.show(
        id: DateTime.now().millisecondsSinceEpoch.remainder(100000) + 2000,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'budget_alerts',
            'Budget alerts',
            channelDescription: 'Warns you when a category limit is close',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e, s) {
      AppLog.error('alert notification', e, s);
    }
  }

  static Future<bool> _requestPermission() async {
    if (Platform.isAndroid) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (Platform.isIOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  static const int _reportReminderId = 1002;

  /// One-shot reminder for a debt's due date. [when] == null cancels it.
  /// Matches DebtReminderScheduler in expense_provider.dart.
  static Future<void> scheduleDebtReminder(
    int id,
    DateTime? when,
    String title,
    String body,
  ) async {
    try {
      await _init();
      await _plugin.cancel(id: id);
      if (when == null) return;
      final utc = when.toUtc();
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'debt_reminders',
            'Debt reminders',
            channelDescription: 'Reminds you when a debt is due',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e, s) {
      AppLog.error('debt reminder', e, s);
    }
  }

  /// "Your report is ready": mode 0 = off, 1 = every Monday, 2 = every 1st
  /// of the month, at 10:00. (A month repeat follows the UTC day, which is
  /// the local day for time zones up to UTC+10.)
  /// Matches ReportReminderScheduler in expense_provider.dart.
  static Future<bool> syncReportReminder(
    int mode,
    String title,
    String body,
  ) async {
    try {
      await _init();
      if (mode == 0) {
        await _plugin.cancel(id: _reportReminderId);
        return true;
      }
      if (!await _requestPermission()) return false;
      final now = DateTime.now();
      DateTime local;
      if (mode == 1) {
        local = DateTime(now.year, now.month, now.day, 10);
        while (local.weekday != DateTime.monday || !local.isAfter(now)) {
          local = DateTime(local.year, local.month, local.day + 1, 10);
        }
      } else {
        local = DateTime(now.year, now.month, 1, 10);
        if (!local.isAfter(now)) {
          local = DateTime(now.year, now.month + 1, 1, 10);
        }
      }
      final utc = local.toUtc();
      await _plugin.zonedSchedule(
        id: _reportReminderId,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'report_reminders',
            'Report reminders',
            channelDescription: 'Tells you when your report is ready',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: mode == 1
            ? DateTimeComponents.dayOfWeekAndTime
            : DateTimeComponents.dayOfMonthAndTime,
      );
      return true;
    } catch (e, s) {
      AppLog.error('report reminder', e, s);
      return false;
    }
  }

  /// Matches ReminderScheduler in expense_provider.dart.
  /// Returns false if notifications are not allowed.
  static Future<bool> syncDailyReminder(
    bool enabled,
    int hour,
    int minute,
    String title,
    String body,
  ) async {
    try {
      await _init();
      if (!enabled) {
        await _plugin.cancel(id: _dailyReminderId);
        return true;
      }
      if (!await _requestPermission()) return false;

      final now = DateTime.now();
      var local = DateTime(now.year, now.month, now.day, hour, minute);
      if (!local.isAfter(now)) local = local.add(const Duration(days: 1));
      final utc = local.toUtc();
      final scheduled = tz.TZDateTime.utc(
        utc.year,
        utc.month,
        utc.day,
        utc.hour,
        utc.minute,
      );

      await _plugin.zonedSchedule(
        id: _dailyReminderId,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminder',
            'Daily reminder',
            channelDescription: 'Reminds you to record your expenses',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      return true;
    } catch (e, s) {
      AppLog.error('daily reminder', e, s);
      return false;
    }
  }
}
