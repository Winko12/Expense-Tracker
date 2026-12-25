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
import '../widgets/common/app_toast.dart';
import '../theme/app_colors.dart';
import '../services/app_log.dart';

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
      AppToast.show(
        ScaffoldMessenger.of(context),
        provider.t(problem ?? 'Please enter a valid amount'),
        isError: true,
        bottomOffset: _saveBarHeight,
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
    AppToast.show(
      ScaffoldMessenger.of(context),
      provider.t('Transaction saved!'),
    );
    Navigator.pop(context);
  }

  void _onTitleChanged() {
    final field = _titleField;
    if (field == null) return;
    _titleController.text = field.text;
    _autoFill(field.text);
    // Refresh the template star. Done after the frame because this listener
    // can also fire while the form is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// The entry as it is typed right now, used to ask "is this a template?".
  Transaction _draft() => Transaction(
    id: 'draft',
    title: _titleController.text.trim(),
    amount: parseAmount(_amountController.text) ?? 0,
    date: DateTime.now(),
    isExpense: _isExpense,
    category: _selectedCategory,
    paymentMethod: _selectedPaymentMethod,
  );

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
      AppToast.show(
        ScaffoldMessenger.of(context),
        provider.t('Please enter a title'),
        isError: true,
        bottomOffset: _saveBarHeight,
      );
      return;
    }
    final saved = await provider.saveAsTemplate(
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
    setState(() {}); // fills the star
    AppToast.show(
      ScaffoldMessenger.of(context),
      provider.t(saved ? 'Template saved' : 'Already in templates'),
      icon: Icons.star_rounded,
      bottomOffset: _saveBarHeight,
    );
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
                color: t.isExpense ? AppColors.negative : AppColors.positive,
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
    } catch (e, s) {
      // Permission refused or the camera / gallery is not available.
      AppLog.error('receipt pick', e, s);
      if (mounted) {
        AppToast.show(
          ScaffoldMessenger.of(context),
          Provider.of<ExpenseProvider>(
            context,
            listen: false,
          ).t('Could not add the photo'),
          isError: true,
          bottomOffset: _saveBarHeight,
        );
      }
    }
  }

  Widget _buildNoteAndReceipt(ExpenseProvider provider) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = AppColors.cardOf(isDark);
    final path = _receiptPath;
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(10),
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
            borderRadius: BorderRadius.circular(10),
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
                        color: AppColors.accent,
                      ),
                      onPressed: () => _pickReceipt(ImageSource.camera),
                    ),
                    IconButton(
                      tooltip: provider.t('Choose from gallery'),
                      icon: const Icon(
                        CupertinoIcons.photo,
                        color: AppColors.accent,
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

  /// Height of the Save button area, so toasts are shown above it.
  static const double _saveBarHeight = 78;

  // ---------------------------------------------------------------
  // Small building blocks of the form
  // ---------------------------------------------------------------
  Color _cardColor(BuildContext context) => AppColors.of(context).card;

  Widget _section(String label, Widget child) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      width: double.infinity,
      decoration: BoxDecoration(
        color: _cardColor(context),
        border: Border.all(color: AppColors.of(context).line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  /// One tappable choice. The selected one uses the theme's main colour, so
  /// changing the app colour later changes these too.
  Widget _choice({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = AppColors.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: p.text,
      side: BorderSide(color: selected ? p.text : p.line),
      labelStyle: TextStyle(
        color: selected ? p.page : null,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildAmountField(ExpenseProvider provider) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: TextField(
        controller: _amountController,
        autofocus: widget.existingTransaction == null,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w600),
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: '0',
          suffixText: provider.currencySymbol,
          suffixStyle: const TextStyle(fontSize: 18, color: Colors.grey),
        ),
        onChanged: (val) {
          setState(() {
            _amountTouched = true;
            _liveAmount = parseAmount(val) ?? 0.0;
          });
        },
      ),
    );
  }

  /// Under the amount: a warning when this would pass the safe daily limit,
  /// otherwise how much is left for today after it.
  Widget _buildLimitLine(ExpenseProvider provider) {
    if (!_isExpense) return const SizedBox.shrink();
    final limit = provider.safeDailyLimit;
    if (limit <= 0) return const SizedBox.shrink();
    var spentToday = provider.todayExpense;
    final old = widget.existingTransaction;
    if (old != null && old.isExpense && old.date.day == DateTime.now().day) {
      spentToday -= old.amount;
    }
    final left = roundMoney(limit - spentToday - _liveAmount);
    final over = left < 0 && _liveAmount > 0;
    if (!over && _liveAmount <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (over) ...[
            const Icon(
              CupertinoIcons.exclamationmark_triangle_fill,
              color: AppColors.negative,
              size: 16,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              over
                  ? provider.t('Warning: Exceeds safe daily limit!')
                  : '${provider.t('Left for today')}: '
                        '${provider.moneyFormat.format(left)}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: over ? FontWeight.w600 : FontWeight.normal,
                color: over ? AppColors.negative : Colors.grey,
              ),
            ),
          ),
        ],
      ).animate().fade(),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      // Imported or recurring entries can be older / newer than the default
      // range; the picker asserts if the initial date is outside it.
      firstDate: _selectedDate.isBefore(DateTime(2000))
          ? _selectedDate
          : DateTime(2000),
      lastDate: _selectedDate.isAfter(DateTime.now())
          ? _selectedDate
          : DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Widget _buildDateRow(ExpenseProvider provider) {
    final now = DateTime.now();
    final isToday =
        _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
    return GestureDetector(
      onTap: _pickDate,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: _cardColor(context),
          border: Border.all(color: AppColors.of(context).line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(CupertinoIcons.calendar, color: Colors.grey, size: 20),
            const SizedBox(width: 12),
            Text(
              '${provider.t('Date')}: '
              '${isToday ? provider.t('Today') : DateFormat('MMM dd, yyyy').format(_selectedDate)}',
              style: const TextStyle(fontSize: 16),
            ),
            const Spacer(),
            const Icon(
              CupertinoIcons.chevron_right,
              color: Colors.grey,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleField(ExpenseProvider provider) {
    return Autocomplete<String>(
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
      fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
        // Listen once (this builder runs on every rebuild).
        if (!identical(_titleField, controller)) {
          _titleField?.removeListener(_onTitleChanged);
          _titleField = controller;
          controller.addListener(_onTitleChanged);
        }
        _titleController.text = controller.text;

        // If it's an existing transaction, pre-fill the autocomplete box
        if (widget.existingTransaction != null && controller.text.isEmpty) {
          controller.text = widget.existingTransaction!.title;
        }

        return IOSTextField(
          controller: controller,
          focusNode: focusNode,
          placeholder: provider.t('Title'),
          icon: CupertinoIcons.doc_text,
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: MediaQuery.of(context).size.width - 32,
              decoration: BoxDecoration(
                color: AppColors.of(context).card,
                border: Border.all(color: AppColors.of(context).line),
                borderRadius: BorderRadius.circular(10),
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
    );
  }

  Future<void> _confirmDelete(ExpenseProvider provider) async {
    final confirm = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(provider.t('Are you sure?')),
        content: Padding(
          padding: const EdgeInsets.only(top: 8.0),
          child: Text(provider.t('This action cannot be undone.')),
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
    if (confirm != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final removed = await provider.deleteTransaction(
      widget.existingTransaction!,
    );
    AppToast.show(
      messenger,
      provider.t('Transaction deleted'),
      icon: Icons.delete_rounded,
      actionLabel: provider.t('Undo'),
      onAction: () => provider.restoreTransactions(removed),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<ExpenseProvider>(context, listen: false);
    final paymentMethods = provider.activeWallets;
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
    final format = provider.moneyFormat;
    final editing = widget.existingTransaction != null;

    return Container(
      decoration: BoxDecoration(color: AppColors.pageOf(isDark)),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          flexibleSpace: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25.0, sigmaY: 25.0),
              child: Container(
                color: AppColors.pageOf(isDark).withValues(alpha: 0.85),
              ),
            ),
          ),
          title: Text(
            editing
                ? provider.t('Edit Transaction')
                : provider.t('Add Transaction'),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          leading: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              provider.t('Cancel'),
              style: const TextStyle(fontSize: 16),
            ),
          ),
          leadingWidth: 90,
          actions: [
            // Saving a template lives here, so the form itself stays clean.
            if (!editing)
              IconButton(
                tooltip: provider.t('Save as Template'),
                // Filled gold star = this entry is already a template.
                icon: provider.hasTemplateLike(_draft())
                    ? const Icon(
                        CupertinoIcons.star_fill,
                        color: AppColors.accent,
                      )
                    : const Icon(CupertinoIcons.star),
                onPressed: () => _saveAsTemplate(provider),
              ),
          ],
        ),
        // The Save button sits under the form, so it stays above the keyboard.
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Expense / Income
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: _cardColor(context),
                        border: Border.all(color: AppColors.of(context).line),
                        borderRadius: BorderRadius.circular(10),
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

                    // The amount comes first and is the biggest thing here.
                    _buildAmountField(provider),
                    _buildLimitLine(provider),

                    _buildTitleField(provider),
                    if (_autoFilled && !editing)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, left: 4),
                        child: Text(
                          provider.t('Filled from your history'),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ),

                    // Quick-add chips from saved templates
                    if (!editing && provider.templates.isNotEmpty)
                      _buildTemplateChips(provider),

                    _section(
                      provider.t('Category'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final c in currentCategories)
                            _choice(
                              label: provider.t(c),
                              selected: c == _selectedCategory,
                              onTap: () => setState(() {
                                _selectedCategory = c;
                                _categoryTouched = true;
                              }),
                            ),
                        ],
                      ),
                    ),
                    _section(
                      provider.t('Wallet'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final w in paymentMethods)
                            _choice(
                              label:
                                  '$w · ${format.format(provider.walletBalanceNow(w))}',
                              selected: w == _selectedPaymentMethod,
                              onTap: () => setState(() {
                                _selectedPaymentMethod = w;
                                _walletTouched = true;
                              }),
                            ),
                        ],
                      ),
                    ),

                    _buildDateRow(provider),
                    _buildNoteAndReceipt(provider),

                    if (editing)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: _cardColor(context),
                          border: Border.all(color: AppColors.of(context).line),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: TextButton(
                          onPressed: () => _confirmDelete(provider),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Text(
                              provider.t('Delete'),
                              style: const TextStyle(
                                color: AppColors.negative,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: _saveTransaction,
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      provider.t('Save'),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
