import 'dart:io';
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../logic/money.dart';
import '../models/template_item.dart';
import '../services/receipt_service.dart';
import '../models/transaction.dart';
import '../providers/expense_provider.dart';
import '../widgets/common/ios_form_elements.dart'; // IMPORT EXTRACTED WIDGETS!

class AddTransactionScreen extends StatefulWidget {
  final Transaction? existingTransaction;
  const AddTransactionScreen({
    super.key,
    this.existingTransaction,
    this.initialIsExpense,
  });

  /// Used by the home-screen shortcuts ("Add expense" / "Add income").
  final bool? initialIsExpense;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  // Smart auto-fill: what the user already chose by hand is never overwritten.
  bool _typeTouched = false;
  bool _categoryTouched = false;
  bool _walletTouched = false;
  bool _amountTouched = false;
  bool _autoFilled = false;
  TextEditingController? _titleField; // the Autocomplete's own controller
  String? _receiptPath;
  String? _originalReceipt;
  bool _saved = false;
  DateTime _selectedDate = DateTime.now();
  bool _isExpense = true;
  String _selectedCategory = 'Food';
  String _selectedPaymentMethod = 'Cash';
  double _liveAmount = 0.0; // NEW

  @override
  void initState() {
    super.initState();
    if (widget.initialIsExpense != null) {
      _isExpense = widget.initialIsExpense!;
      _selectedCategory = '';
    }
    if (widget.existingTransaction != null) {
      final tx = widget.existingTransaction!;
      _titleController.text = tx.title;
      _amountController.text = tx.amount == tx.amount.roundToDouble()
          ? tx.amount.toInt().toString()
          : tx.amount.toString();
      _selectedDate = tx.date;
      _isExpense = tx.isExpense;
      _selectedCategory = tx.category;
      _selectedPaymentMethod = tx.paymentMethod;
      _liveAmount = tx.amount;
      _noteController.text = tx.note;
      _receiptPath = tx.receiptPath;
      _originalReceipt = tx.receiptPath;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _titleField?.removeListener(_onTitleChanged);
    _noteController.dispose();
    // A photo that was picked but never saved would stay on disk forever.
    if (!_saved && _receiptPath != _originalReceipt) {
      ReceiptService.delete(_receiptPath);
    }
    super.dispose();
  }

  Future<void> _saveTransaction() async {
    final provider = Provider.of<ExpenseProvider>(context, listen: false);
    final enteredTitle = _titleController.text.trim();
    final enteredAmount = parseAmount(_amountController.text);
    // Tell the user what is wrong instead of silently doing nothing.
    final String? problem = enteredTitle.isEmpty
        ? 'Please enter a title'
        : (enteredAmount == null || enteredAmount <= 0)
        ? 'Please enter a valid amount'
        : null;
    if (problem != null || enteredAmount == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(provider.t(problem ?? 'Please enter a valid amount')),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    if (widget.existingTransaction != null) {
      final tx = widget.existingTransaction!;
      tx.title = enteredTitle;
      tx.amount = enteredAmount;
      tx.date = _selectedDate;
      tx.isExpense = _isExpense;
      tx.category = _selectedCategory;
      tx.paymentMethod = _selectedPaymentMethod;
      tx.note = _noteController.text.trim();
      tx.receiptPath = _receiptPath;
      await provider.updateTransaction(tx);
      if (_originalReceipt != _receiptPath) {
        await ReceiptService.delete(_originalReceipt);
      }
    } else {
      final newTx = Transaction(
        id: newId(),
        title: enteredTitle,
        amount: enteredAmount,
        date: _selectedDate,
        isExpense: _isExpense,
        category: _selectedCategory,
        paymentMethod: _selectedPaymentMethod,
        note: _noteController.text.trim(),
        receiptPath: _receiptPath,
      );
      await provider.addTransaction(newTx);
    }
    _saved = true;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(provider.t('Transaction saved!')),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
    Navigator.pop(context);
  }

  void _onTitleChanged() {
    final field = _titleField;
    if (field == null) return;
    _titleController.text = field.text;
    _autoFill(field.text);
  }

  /// Fills type, category, wallet and the usual amount from past entries
  /// with the same / similar title. Only for new entries.
  void _autoFill(String title) {
    if (widget.existingTransaction != null || !mounted) return;
    final provider = Provider.of<ExpenseProvider>(context, listen: false);
    final s = provider.suggestFor(title);
    if (s == null) return;
    setState(() {
      if (!_typeTouched) _isExpense = s.isExpense;
      if (!_categoryTouched) _selectedCategory = s.category;
      if (!_walletTouched) _selectedPaymentMethod = s.wallet;
      if (!_amountTouched && s.lastAmount > 0) {
        _amountController.text = _plainAmount(s.lastAmount);
        _liveAmount = s.lastAmount;
      }
      _autoFilled = true;
    });
  }

  static String _plainAmount(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  void _applyTemplate(TemplateItem t) {
    _titleField?.text = t.title;
    setState(() {
      _titleController.text = t.title;
      _isExpense = t.isExpense;
      _selectedCategory = t.category;
      _selectedPaymentMethod = t.paymentMethod;
      _typeTouched = _categoryTouched = _walletTouched = true;
      if (t.amount > 0) {
        _amountController.text = _plainAmount(t.amount);
        _liveAmount = t.amount;
        _amountTouched = true;
      }
      _autoFilled = false;
    });
  }

  Future<void> _saveAsTemplate(ExpenseProvider provider) async {
    final title = _titleController.text.trim();
    final amount = parseAmount(_amountController.text) ?? 0;
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.t('Please enter a title'))),
      );
      return;
    }
    await provider.saveAsTemplate(
      Transaction(
        id: newId(),
        title: title,
        amount: amount,
        date: DateTime.now(),
        isExpense: _isExpense,
        category: _selectedCategory,
        paymentMethod: _selectedPaymentMethod,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(provider.t('Template saved'))));
  }

  Widget _buildTemplateChips(ExpenseProvider provider) {
    final format = provider.moneyFormat;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: provider.templates.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final t = provider.templates[i];
            return ActionChip(
              avatar: Icon(
                t.isExpense
                    ? CupertinoIcons.minus_circle
                    : CupertinoIcons.plus_circle,
                size: 16,
                color: t.isExpense ? Colors.red : Colors.green,
              ),
              label: Text(
                t.amount > 0
                    ? '${t.title} • ${format.format(t.amount)}'
                    : t.title,
              ),
              onPressed: () => _applyTemplate(t),
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickReceipt(ImageSource source) async {
    try {
      final path = await ReceiptService.pick(source);
      if (path == null) return;
      // Replacing an unsaved photo: remove the previous unsaved one.
      if (_receiptPath != null && _receiptPath != _originalReceipt) {
        await ReceiptService.delete(_receiptPath);
      }
      if (mounted) setState(() => _receiptPath = path);
    } catch (_) {
      // permission refused or picker unavailable: nothing to do
    }
  }

  Widget _buildNoteAndReceipt(ExpenseProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final path = _receiptPath;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: _noteController,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              border: InputBorder.none,
              icon: const Icon(
                CupertinoIcons.text_alignleft,
                color: Colors.grey,
              ),
              hintText: provider.t('Notes'),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: path == null
              ? Row(
                  children: [
                    const Icon(CupertinoIcons.paperclip, color: Colors.grey),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        provider.t('Receipt'),
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    IconButton(
                      tooltip: provider.t('Take photo'),
                      icon: const Icon(
                        CupertinoIcons.camera,
                        color: Colors.blue,
                      ),
                      onPressed: () => _pickReceipt(ImageSource.camera),
                    ),
                    IconButton(
                      tooltip: provider.t('Choose from gallery'),
                      icon: const Icon(
                        CupertinoIcons.photo,
                        color: Colors.blue,
                      ),
                      onPressed: () => _pickReceipt(ImageSource.gallery),
                    ),
                  ],
                )
              : Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(path),
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(
                          height: 80,
                          child: Center(
                            child: Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: provider.t('Remove'),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                      ),
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => setState(() => _receiptPath = null),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // final provider = Provider.of<ExpenseProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<ExpenseProvider>(context, listen: false);
    final paymentMethods = provider.activeWallets; // NEW: Fetch live from DB!
    if (!paymentMethods.contains(_selectedPaymentMethod)) {
      _selectedPaymentMethod = paymentMethods.first;
    }
    final currentCategories = _isExpense
        ? provider.expenseCategories
        : provider.incomeCategories;
    if (currentCategories.isEmpty) {
      currentCategories.add('Default'); // Safety fallback
    }

    if (!currentCategories.contains(_selectedCategory)) {
      _selectedCategory = currentCategories.first;
    }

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
        backgroundColor: Colors.transparent, // iOS Background Color
        appBar: AppBar(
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
          title: Text(
            widget.existingTransaction != null
                ? provider.t('Edit Transaction')
                : provider.t('Add Transaction'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          leading: TextButton(
            // iOS "Cancel" button on the left
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          leadingWidth: 80,
          actions: [
            // iOS "Save" button on the right
            TextButton(
              onPressed: _saveTransaction,
              child: const Text(
                'Save',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          // padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top - 20,
            left: 16.0,
            right: 16.0,
            bottom: 0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // iOS Style Segmented Control
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? const Color(0xFF1C1C1E)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _isExpense,
                  children: {
                    true: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(provider.t('Expense')),
                    ),
                    false: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(provider.t('Income')),
                    ),
                  },
                  onValueChanged: (val) => setState(() {
                    _isExpense = val!;
                    _typeTouched = true;
                  }),
                ),
              ),
              const SizedBox(height: 24),

              // Quick-add chips from saved templates
              if (widget.existingTransaction == null &&
                  provider.templates.isNotEmpty)
                _buildTemplateChips(provider),

              // USING OUR NEW EXTRACTED WIDGETS!
              // NEW: SMART AUTO-COMPLETE TITLE FIELD
              Autocomplete<String>(
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text.isEmpty) {
                    return const Iterable<String>.empty();
                  }
                  // Filter past titles that match what we are typing
                  return provider.uniqueTitles.where((String option) {
                    return option.toLowerCase().contains(
                      textEditingValue.text.toLowerCase(),
                    );
                  });
                },
                onSelected: (String selection) {
                  _titleController.text = selection;
                  _autoFill(selection); // type, category, wallet, amount
                },
                fieldViewBuilder:
                    (context, controller, focusNode, onEditingComplete) {
                      // If the user isn't using auto-suggest, keep tracking what they type manually
                      // Listen once (this builder runs on every rebuild).
                      if (!identical(_titleField, controller)) {
                        _titleField?.removeListener(_onTitleChanged);
                        _titleField = controller;
                        controller.addListener(_onTitleChanged);
                      }
                      _titleController.text = controller.text;

                      // If it's an existing transaction, pre-fill the autocomplete box
                      if (widget.existingTransaction != null &&
                          controller.text.isEmpty) {
                        controller.text = widget.existingTransaction!.title;
                      }

                      return IOSTextField(
                        controller: controller,
                        focusNode: focusNode,
                        placeholder: 'Title (e.g. Netflix)',
                        icon: CupertinoIcons.doc_text,
                      );
                    },
                optionsViewBuilder: (context, onSelected, options) {
                  // Beautiful floating suggestions box
                  return Align(
                    alignment: Alignment.topLeft,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width:
                            MediaQuery.of(context).size.width -
                            32, // Match screen width padding
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? const Color(0xFF2C2C2E)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListView.builder(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          itemCount: options.length,
                          itemBuilder: (BuildContext context, int index) {
                            final String option = options.elementAt(index);
                            return Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                leading: const Icon(
                                  CupertinoIcons.clock,
                                  color: Colors.grey,
                                  size: 18,
                                ),
                                title: Text(option),
                                onTap: () => onSelected(option),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  );
                },
              ),
              IOSTextField(
                controller: _amountController,
                placeholder: 'Amount',
                icon: CupertinoIcons.money_dollar,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (val) {
                  setState(() {
                    _amountTouched = true;
                    _liveAmount = parseAmount(val) ?? 0.0;
                  });
                },
              ),
              // const SizedBox(height: 4),

              if (_autoFilled && widget.existingTransaction == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, left: 4),
                  child: Text(
                    provider.t('Filled from your history'),
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),

              // 2. SMART WARNING LOGIC!
              Builder(
                builder: (context) {
                  double currentTodayExpense = provider.todayExpense;

                  if (widget.existingTransaction != null &&
                      widget.existingTransaction!.isExpense &&
                      widget.existingTransaction!.date.day ==
                          DateTime.now().day) {
                    currentTodayExpense -= widget.existingTransaction!.amount;
                  }

                  bool isExceeding =
                      _isExpense &&
                      ((currentTodayExpense + _liveAmount) >
                          provider.safeDailyLimit) &&
                      provider.safeDailyLimit > 0;

                  if (isExceeding) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12.0, left: 4.0),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.exclamationmark_triangle_fill,
                            color: CupertinoColors.destructiveRed,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              provider.t('Warning: Exceeds safe daily limit!'),
                              style: const TextStyle(
                                color: CupertinoColors.destructiveRed,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ).animate().fade().slideX(begin: -0.1),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),

              IOSDropdown(
                value: _selectedCategory,
                items: currentCategories,
                icon: CupertinoIcons.folder,
                onChanged: (v) => setState(() {
                  _selectedCategory = v!;
                  _categoryTouched = true;
                }),
              ),
              IOSDropdown(
                value: _selectedPaymentMethod,
                items: paymentMethods,
                icon: CupertinoIcons.creditcard,
                onChanged: (v) => setState(() {
                  _selectedPaymentMethod = v!;
                  _walletTouched = true;
                }),
              ),

              // Note + receipt photo
              _buildNoteAndReceipt(provider),

              if (widget.existingTransaction == null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _saveAsTemplate(provider),
                    icon: const Icon(CupertinoIcons.star, size: 16),
                    label: Text(provider.t('Save as Template')),
                  ),
                ),

              // iOS Date Picker Button
              GestureDetector(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate,
                    // Imported or recurring entries can be older / newer than
                    // the default range; the picker asserts if the initial
                    // date is outside it.
                    firstDate: _selectedDate.isBefore(DateTime(2000))
                        ? _selectedDate
                        : DateTime(2000),
                    lastDate: _selectedDate.isAfter(DateTime.now())
                        ? _selectedDate
                        : DateTime.now(),
                  );
                  if (picked != null) setState(() => _selectedDate = picked);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF1C1C1E)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        CupertinoIcons.calendar,
                        color: Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Date: ${DateFormat('MMM dd, yyyy').format(_selectedDate)}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // Delete Button (Only shows when editing)
              if (widget.existingTransaction != null)
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF1C1C1E)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextButton(
                    // NEW: Double Confirmation logic
                    onPressed: () async {
                      final provider = Provider.of<ExpenseProvider>(
                        context,
                        listen: false,
                      );
                      final confirm = await showCupertinoDialog<bool>(
                        context: context,
                        builder: (ctx) => CupertinoAlertDialog(
                          title: Text(provider.t('Are you sure?')),
                          content: Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              provider.t('This action cannot be undone.'),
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

                      // If user clicked 'Delete', then we delete and close the screen
                      if (confirm == true) {
                        if (!context.mounted) return;
                        final messenger = ScaffoldMessenger.of(context);
                        final removed = await provider.deleteTransaction(
                          widget.existingTransaction!,
                        );
                        messenger
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(provider.t('Transaction deleted')),
                              action: SnackBarAction(
                                label: provider.t('Undo'),
                                onPressed: () =>
                                    provider.restoreTransactions(removed),
                              ),
                            ),
                          );
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        provider.t('Delete'),
                        style: const TextStyle(
                          color: CupertinoColors.destructiveRed,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
