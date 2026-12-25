import 'package:flutter/foundation.dart';

/// A short record of problems that the app handles quietly (a reminder that
/// could not be scheduled, a photo that could not be deleted, ...).
///
/// Nothing leaves the phone. The last [_max] lines are kept in memory and can
/// be copied from Settings > Help ("Copy diagnostic info") to send to
/// whoever is fixing the app. Only the kind of error and a short message are
/// kept: never amounts, titles or other entries (database errors can contain
/// them, so their details are hidden).
class AppLog {
  AppLog._();

  static const int _max = 100;
  static final List<String> _entries = <String>[];

  static void error(String where, Object error, [StackTrace? stack]) {
    final line =
        '${DateTime.now().toIso8601String()} [$where] '
        '${error.runtimeType}: ${_safeMessage(error)}';
    _entries.add(line);
    if (_entries.length > _max) _entries.removeAt(0);
    if (kDebugMode) {
      debugPrint('AppLog $line');
      if (stack != null) debugPrintStack(stackTrace: stack, maxFrames: 6);
    }
  }

  static String _safeMessage(Object error) {
    final first = error.toString().split('\n').first;
    final lower = first.toLowerCase();
    // sqflite errors repeat the SQL and its values.
    if (lower.contains('sql') || lower.contains('args')) {
      return '(details hidden)';
    }
    return first.length > 160 ? '${first.substring(0, 160)}...' : first;
  }

  static bool get isEmpty => _entries.isEmpty;

  /// All recorded lines, oldest first.
  static String dump() => _entries.join('\n');

  @visibleForTesting
  static void clear() => _entries.clear();
}
