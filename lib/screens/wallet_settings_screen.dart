import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../models/wallet_item.dart';
import '../providers/expense_provider.dart';
import '../widgets/common/transfer_bottom_sheet.dart';
import '../widgets/help_button.dart';

class WalletSettingsScreen extends StatelessWidget {
  const WalletSettingsScreen({super.key});

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  void _showWalletDialog(
    BuildContext context,
    ExpenseProvider provider, {
    WalletItem? existingWallet,
  }) {
    final controller = TextEditingController(text: existingWallet?.name ?? '');
    // New wallet: the money it already holds (opening balance).
    // Existing wallet: what it really holds now (the app records the gap).
    final balanceController = TextEditingController(
      text: existingWallet == null
          ? ''
          : _plain(provider.walletBalanceNow(existingWallet.name)),
    );

    showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          provider.t(existingWallet != null ? 'Edit Wallet' : 'Add Wallet'),
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 10.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoTextField(
                controller: controller,
                placeholder: provider.t('Wallet Name'),
                autofocus: true,
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                controller: balanceController,
                placeholder: provider.t(
                  existingWallet == null ? 'Opening balance' : 'Balance now',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          const HelpButton(chapter: 'wallets'),
          CupertinoDialogAction(
            child: Text(provider.t('Cancel')),
            onPressed: () => Navigator.pop(ctx),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              final rawBalance = balanceController.text.trim();
              final balance = parseAmount(rawBalance);
              if (rawBalance.isNotEmpty && balance == null) return;
              bool ok;
              if (existingWallet != null) {
                ok = await provider.updateWallet(existingWallet, name);
                if (ok && balance != null) {
                  await provider.adjustWalletBalance(existingWallet, balance);
                }
              } else {
                final created = WalletItem(id: newId(), name: name);
                ok = await provider.addWallet(created);
                if (ok && balance != null && balance != 0) {
                  await provider.setOpeningBalance(created, balance);
                }
              }
              if (ctx.mounted) Navigator.pop(ctx);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      provider.t('This wallet name already exists'),
                    ),
                  ),
                );
              }
            },
            child: Text(provider.t('Save')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<ExpenseProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayedWallets =
        provider.activeWallets; // Fetch directly from provider

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF0F172A), const Color(0xFF000000)]
              : [const Color(0xFFEBF4FF), const Color(0xFFFFFFFF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(
            provider.t('Manage Wallets'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
              child: Container(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.7)
                    : const Color(0xFFEBF4FF).withValues(alpha: 0.6),
              ),
            ),
          ),
          actions: [
            IconButton(
              tooltip: provider.t('Transfer Between Wallets'),
              icon: const Icon(
                CupertinoIcons.arrow_right_arrow_left,
                color: Colors.blue,
              ),
              onPressed: () => showTransferBottomSheet(context, provider),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.add, color: Colors.blue),
              onPressed: () => _showWalletDialog(context, provider),
            ),
          ],
        ),
        body: ListView.builder(
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + kToolbarHeight + 20,
            left: 16,
            right: 16,
            bottom: 20,
          ),
          itemCount: displayedWallets.length,
          itemBuilder: (context, index) {
            // Get the actual WalletItem object for CRUD
            final walletObj = provider.rawWallets()[index];

            return Dismissible(
              key: Key(walletObj.id),
              direction: DismissDirection.endToStart,
              confirmDismiss: (direction) async {
                if (!provider.canDeleteWallet(walletObj)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        provider.t('The last wallet cannot be deleted.'),
                      ),
                    ),
                  );
                  return false;
                }
                return await showCupertinoDialog<bool>(
                  context: context,
                  builder: (ctx) => CupertinoAlertDialog(
                    title: Text(provider.t('Are you sure?')),
                    content: Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        provider.t('Items using it will move to another one.'),
                      ),
                    ),
                    actions: [
                      CupertinoDialogAction(
                        child: Text(provider.t('Cancel')),
                        onPressed: () => Navigator.pop(ctx, false),
                      ),
                      CupertinoDialogAction(
                        isDestructiveAction: true,
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(provider.t('Delete')),
                      ),
                    ],
                  ),
                );
              },
              background: Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: CupertinoColors.destructiveRed,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(CupertinoIcons.trash, color: Colors.white),
              ),
              onDismissed: (_) => provider.deleteWallet(walletObj),
              child: Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: ListTile(
                    title: Text(
                      walletObj.name,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    trailing: const Icon(
                      CupertinoIcons.pencil,
                      color: Colors.grey,
                      size: 20,
                    ),
                    onTap: () => _showWalletDialog(
                      context,
                      provider,
                      existingWallet: walletObj,
                    ),
                  ),
                ),
              ),
            ).animate().fade().slideX();
          },
        ),
      ),
    );
  }
}
