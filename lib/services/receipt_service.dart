import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/money.dart';
import 'app_log.dart';

/// Receipt photos: picked from the camera / gallery, shrunk, and copied into
/// the app's private folder. Photos are stored next to (not inside) the
/// encrypted database and are not part of JSON backups.
class ReceiptService {
  ReceiptService._();

  static final ImagePicker _picker = ImagePicker();

  /// Returns the stored file path, or null if the user cancelled.
  static Future<String?> pick(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked == null) return null;
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/receipts');
    await folder.create(recursive: true);
    final ext = picked.path.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
    final dest = File('${folder.path}/${newId()}.$ext');
    await File(picked.path).copy(dest.path);
    return dest.path;
  }

  /// Deletes a stored photo (ignores missing files).
  static Future<void> delete(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (e, s) {
      AppLog.error('receipt delete', e, s);
    }
  }
}
