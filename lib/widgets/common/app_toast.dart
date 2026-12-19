import 'package:flutter/material.dart';

/// One look for every message at the bottom of the screen.
///
/// Why this exists: since Flutter 3.29 a SnackBar that has an action (like
/// "Undo") stays on screen until the person closes it. [AppToast] always sets
/// `persist: false` and a duration, so "Transaction deleted" goes away by
/// itself after a few seconds, and the person can also swipe it away.
class AppToast {
  const AppToast._();

  static const Duration normal = Duration(seconds: 3);
  static const Duration withUndo = Duration(seconds: 5);

  /// Shows [message]. Give [actionLabel] and [onAction] for a button such as
  /// "Undo". Use [isError] for problems. [bottomOffset] lifts the toast above
  /// a button pinned at the bottom of the screen.
  static void show(
    ScaffoldMessengerState messenger,
    String message, {
    IconData icon = Icons.check_circle_rounded,
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
    double bottomOffset = 0,
  }) {
    final hasAction = actionLabel != null && onAction != null;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                isError ? Icons.error_rounded : icon,
                size: 20,
                color: isError
                    ? const Color(0xFFF87171)
                    : const Color(0xFF4ADE80),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(message)),
            ],
          ),
          action: hasAction
              ? SnackBarAction(label: actionLabel, onPressed: onAction)
              : null,
          duration: hasAction ? withUndo : normal,
          // A floating SnackBar already sits above the bottom bar of its
          // Scaffold. Screens with their own button at the bottom (Add
          // transaction) pass [bottomOffset] so the toast clears that button.
          margin: bottomOffset > 0
              ? EdgeInsets.fromLTRB(16, 0, 16, bottomOffset)
              : null,
          persist: false, // the bug fix: never stay on screen forever
          showCloseIcon: false,
          dismissDirection: DismissDirection.horizontal,
        ),
      );
  }

  /// Shared look, used as `snackBarTheme` so every SnackBar in the app matches.
  static SnackBarThemeData theme(Brightness brightness) => SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: brightness == Brightness.dark
        ? const Color(0xFF232833)
        : const Color(0xFF111827),
    contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
    actionTextColor: const Color(0xFF93A9F8),
    insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  );
}
