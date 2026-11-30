import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../models/category_item.dart';
import '../models/debt_item.dart';
import '../models/debt_payment.dart';
import '../models/goal_item.dart';
import '../models/recurring_item.dart';
import '../models/template_item.dart';
import '../models/transaction.dart';
import '../models/wallet_item.dart';

/// Opens every Hive box encrypted (AES-256).
///
/// * The key is generated once and kept in the platform keystore
///   (Android Keystore / iOS Keychain) via flutter_secure_storage.
/// * Existing plain-text boxes are migrated automatically. Each box is
///   backed up to `<box>.hive.migrate.bak` first; the backup is only deleted
///   after the encrypted copy was verified, and an interrupted migration is
///   restarted from that backup.
/// * If the keystore is unavailable the app still opens (unencrypted) rather
///   than losing access to the user's data.
class SecurityService {
  SecurityService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _keyName = 'hive_encryption_key_v1';
  static const String _flagPrefix = 'hive_box_encrypted_v1_';

  /// Opens all boxes. Adapters must be registered before calling.
  /// Returns true when the data is encrypted.
  static Future<bool> openAllBoxes() async {
    HiveAesCipher? cipher;
    try {
      cipher = HiveAesCipher(await _loadOrCreateKey());
    } catch (_) {
      cipher = null;
    }
    final dir = (await getApplicationDocumentsDirectory()).path;

    await _openBox<Transaction>(
      'transactionsBox',
      cipher,
      dir,
      (e) => e.copy(),
    );
    await _openBox<CategoryItem>('categoriesBox', cipher, dir, (e) => e.copy());
    await _openBox<DebtItem>('debtsBox', cipher, dir, (e) => e.copy());
    await _openBox<DebtPayment>(
      'debtPaymentsBox',
      cipher,
      dir,
      (e) => e.copy(),
    );
    await _openBox<WalletItem>('walletsBox', cipher, dir, (e) => e.copy());
    await _openBox<RecurringItem>('recurringBox', cipher, dir, (e) => e.copy());
    await _openBox<GoalItem>('goalsBox', cipher, dir, (e) => e.copy());
    await _openBox<TemplateItem>('templatesBox', cipher, dir, (e) => e.copy());
    await _openBox<dynamic>('settingsBox', cipher, dir, (e) => e);
    return cipher != null;
  }

  static Future<List<int>> _loadOrCreateKey() async {
    final stored = await _storage.read(key: _keyName);
    if (stored != null) return base64Url.decode(stored);
    final key = Hive.generateSecureKey();
    await _storage.write(key: _keyName, value: base64Url.encode(key));
    return key;
  }

  static Future<Box<T>> _openBox<T>(
    String name,
    HiveAesCipher? cipher,
    String dir,
    T Function(T value) copy,
  ) async {
    if (cipher == null) return Hive.openBox<T>(name);

    final flag = '$_flagPrefix$name';
    if (await _storage.read(key: flag) == '1') {
      return Hive.openBox<T>(name, encryptionCipher: cipher);
    }

    final file = File('$dir/${name.toLowerCase()}.hive');
    final backup = File('${file.path}.migrate.bak');

    // A previous migration was interrupted: go back to the untouched copy.
    if (await backup.exists()) {
      await backup.copy(file.path);
    }

    if (!await file.exists()) {
      // Fresh install, nothing to migrate.
      final box = await Hive.openBox<T>(name, encryptionCipher: cipher);
      await _storage.write(key: flag, value: '1');
      return box;
    }

    await file.copy(backup.path);
    final plain = await Hive.openBox<T>(name);
    final entries = <dynamic, T>{
      for (final e in plain.toMap().entries) e.key: copy(e.value),
    };
    await plain.close();
    await Hive.deleteBoxFromDisk(name);

    final box = await Hive.openBox<T>(name, encryptionCipher: cipher);
    await box.putAll(entries);
    await box.flush();
    if (box.length != entries.length) {
      throw StateError('Encrypting "$name" failed. Your data was not changed.');
    }
    await _storage.write(key: flag, value: '1');
    await backup.delete();
    return box;
  }
}
