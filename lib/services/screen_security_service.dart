import 'package:flutter/services.dart';

/// Blocks screenshots and screen recording and blanks the app in the
/// recent-apps list (Android FLAG_SECURE). On iOS the platform has no such
/// switch; the app covers its content while it is inactive instead (see
/// AppLockGate).
class ScreenSecurityService {
  ScreenSecurityService._();

  static const MethodChannel _channel = MethodChannel('expense_tracker/secure');

  static Future<void> apply(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setSecure', {'enabled': enabled});
    } on MissingPluginException {
      // iOS / desktop: nothing to do
    }
  }
}
