import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../services/app_log.dart';

/// Wraps the app. When "App Lock" is on, the content is hidden behind a lock
/// screen until the user authenticates (biometrics or the device PIN/pattern).
/// It locks again after the app was in the background for a short while.
/// It also creates due recurring transactions whenever the app comes back.
class AppLockGate extends StatefulWidget {
  final Widget child;
  const AppLockGate({super.key, required this.child});

  /// True while the lock screen is showing (read by the quick-actions handler
  /// so a shortcut cannot bypass the lock).
  static final ValueNotifier<bool> locked = ValueNotifier<bool>(false);

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  void _setLocked(bool value) {
    _locked = value;
    AppLockGate.locked.value = value;
  }

  final LocalAuthentication _auth = LocalAuthentication();
  bool _locked = false;
  bool _covered = false; // hides the app in the app switcher
  bool _authenticating = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final enabled = context.read<ExpenseProvider>().appLockEnabled;
    _setLocked(enabled);
    if (enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final provider = context.read<ExpenseProvider>();
    // With "Block Screenshots" on, hide the content as soon as the app is no
    // longer in front (this is what iOS shows in the app switcher).
    if (provider.screenSecure &&
        (state == AppLifecycleState.inactive ||
            state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      if (!_covered) setState(() => _covered = true);
    }
    if (state == AppLifecycleState.paused) {
      if (!_authenticating) _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_covered) setState(() => _covered = false);
      provider.applyRecurring();
      if (_authenticating) return;
      final since = _backgroundedAt;
      _backgroundedAt = null;
      if (provider.appLockEnabled &&
          since != null &&
          DateTime.now().difference(since) >=
              Duration(seconds: provider.autoLockSeconds)) {
        setState(() => _setLocked(true));
        _authenticate();
      }
    }
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    final provider = context.read<ExpenseProvider>();
    _authenticating = true;
    var ok = false;
    try {
      if (!await _auth.isDeviceSupported()) {
        // The phone has no screen lock any more, so there is nothing to check
        // against. Do not lock the user out of their own data.
        ok = true;
      } else {
        ok = await _auth.authenticate(
          localizedReason: provider.t('Authenticate to open the app'),
        );
      }
    } catch (e, s) {
      // The screen lock could not be shown; the app stays locked.
      AppLog.error('app lock', e, s);
      ok = false;
    }
    _authenticating = false;
    if (!mounted) return;
    if (ok) setState(() => _setLocked(false));
  }

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<ExpenseProvider, bool>(
      (p) => p.appLockEnabled,
    );
    final provider = context.read<ExpenseProvider>();
    final secure = context.select<ExpenseProvider, bool>((p) => p.screenSecure);
    return Stack(
      children: [
        widget.child,
        if (secure && _covered && !(enabled && _locked))
          Positioned.fill(
            child: ColoredBox(
              color: Theme.of(context).scaffoldBackgroundColor,
              child: const Center(child: Icon(Icons.lock_outline, size: 48)),
            ),
          ),
        if (enabled && _locked)
          Positioned.fill(
            child: Scaffold(
              body: SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_rounded, size: 64),
                      const SizedBox(height: 16),
                      Text(
                        provider.t('Locked'),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: _authenticate,
                        icon: const Icon(Icons.fingerprint_rounded),
                        label: Text(provider.t('Unlock')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
