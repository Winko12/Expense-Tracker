import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/expense_provider.dart';
import 'backup_service.dart';

/// Creates the backup file and opens the phone's share sheet (save to Drive,
/// Telegram, Files...). Records the date unless the person closed the sheet
/// without choosing anything. Android does not tell us what happened after
/// the sheet closes, so there the date is recorded when the sheet opens.
/// Throws when the file cannot be created.
Future<void> shareBackup(BuildContext context, ExpenseProvider provider) async {
  final file = await BackupService.createBackupFile();
  if (!context.mounted) return;
  final box = context.findRenderObject() as RenderBox?;
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      text: provider.t('Here is my backup'),
      sharePositionOrigin: box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null,
    ),
  );
  if (result.status != ShareResultStatus.dismissed) provider.markBackupDone();
}
