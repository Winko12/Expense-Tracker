import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/expense_provider.dart';
import '../widgets/common/transaction_tile.dart';
import '../widgets/home/home_balance_header.dart';
import '../widgets/home/home_sliver_app_bar.dart';

/// The full transaction history: month picker, search, filters, paging.
/// (It used to be the Home tab; Home is now the dashboard and opens this
/// page from "See All".)
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _isSearching = false;
  final FocusNode _searchFocusNode = FocusNode();

  // Saved here because a widget must not look up its ancestors in dispose().
  late final ExpenseProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = Provider.of<ExpenseProvider>(context, listen: false);
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 50) {
        if (_provider.hasMore) _provider.loadMore();
      }
    });
  }

  @override
  void dispose() {
    // Leave no search / day filter behind for the next visit.
    final provider = _provider;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      provider.search('');
      provider.pickDay(null);
    });
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _toggleSearch(ExpenseProvider provider) {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        provider.search('');
      } else {
        Future.delayed(
          const Duration(milliseconds: 100),
          () => _searchFocusNode.requestFocus(),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    return Consumer<ExpenseProvider>(
      builder: (context, provider, child) {
        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            // 1. EXTRACTED APP BAR
            HomeSliverAppBar(
              provider: provider,
              isSearching: _isSearching,
              searchFocusNode: _searchFocusNode,
              onToggleSearch: () => _toggleSearch(provider),
            ),

            // 2. EXTRACTED DYNAMIC HEADER
            HomeBalanceHeader(),

            // 3. TRANSACTION LIST
            if (provider.paginatedTransactions.isEmpty)
              SliverFillRemaining(
                child: Center(
                  child: Text(
                    provider.t('No transactions found.'),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      if (index == provider.paginatedTransactions.length) {
                        return const Padding(
                          padding: EdgeInsets.all(20.0),
                          child: Center(child: CupertinoActivityIndicator()),
                        );
                      }
                      return TransactionTile(
                        tx: provider.paginatedTransactions[index],
                        provider: provider,
                      );
                    },
                    childCount:
                        provider.paginatedTransactions.length +
                        (provider.hasMore ? 1 : 0),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
