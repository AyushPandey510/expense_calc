import 'package:flutter/material.dart';
import '../services/database_service.dart';
import '../models/transaction.dart';
import '../theme/app_colors.dart';

const double _radius = 18;

enum _ViewMode { list, grid }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final DatabaseService _dbService = DatabaseService();
  List<Transaction> _transactions = [];
  bool _isLoading = false;
  _ViewMode _viewMode = _ViewMode.list;
  OverlayEntry? _detailPopup;

  @override
  void dispose() {
    _closeDetailPopup();
    super.dispose();
  }

  // ---------------------------------------------------------------------
  // Design tokens — kept identical to HomeScreen / AnalysisScreen so
  // every screen feels like one product.
  // ---------------------------------------------------------------------
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      _transactions = await _dbService.getAllTransactions();
    } catch (e) {
      if (mounted) _showSnack('Error loading transactions: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTransaction(int id) async {
    try {
      await _dbService.deleteTransaction(id);
      await _loadTransactions();
      if (mounted) _showSnack('Transaction deleted');
    } catch (e) {
      if (mounted) _showSnack('Error deleting transaction: $e', isError: true);
    }
  }

  Future<void> _deleteAllTransactions() async {
    try {
      await _dbService.deleteAllTransactions();
      await _loadTransactions();
      if (mounted) _showSnack('All transactions deleted');
    } catch (e) {
      if (mounted) _showSnack('Error deleting transactions: $e', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? context.colors.debit : context.colors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
        content: Text(message),
      ),
    );
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.colors.debitSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: context.colors.debit,
                  size: 22,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: TextStyle(
                  fontSize: 14,
                  color: context.colors.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.colors.ink,
                        side: BorderSide(color: context.colors.line),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.colors.debit,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        confirmLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _closeDetailPopup() {
    _detailPopup?.remove();
    _detailPopup = null;
  }

  void _showDetailPopup(BuildContext cardContext, Transaction transaction) {
    _closeDetailPopup();

    final renderBox = cardContext.findRenderObject() as RenderBox;
    final anchorTopLeft = renderBox.localToGlobal(Offset.zero);
    final anchorSize = renderBox.size;
    final screenSize = MediaQuery.of(context).size;
    final overlay = Overlay.of(context);

    const popupWidth = 300.0;
    const estimatedHeight = 300.0;
    final spaceBelow =
        screenSize.height - (anchorTopLeft.dy + anchorSize.height);
    final showAbove =
        spaceBelow < estimatedHeight && anchorTopLeft.dy > estimatedHeight;

    double left = anchorTopLeft.dx + (anchorSize.width / 2) - (popupWidth / 2);
    left = left.clamp(12.0, screenSize.width - popupWidth - 12.0);

    _detailPopup = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _closeDetailPopup,
                child: Container(color: const Color(0x1F0F172A)),
              ),
            ),
            Positioned(
              left: left,
              top: showAbove ? null : anchorTopLeft.dy + anchorSize.height + 8,
              bottom: showAbove
                  ? screenSize.height - anchorTopLeft.dy + 8
                  : null,
              width: popupWidth,
              child: _TransactionDetailPopup(
                transaction: transaction,
                onClose: _closeDetailPopup,
                onDelete: () {
                  _closeDetailPopup();
                  _confirmAndDelete(transaction);
                },
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_detailPopup!);
  }

  void _showMessageSheet(Transaction transaction) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: context.colors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Text(
              'SMS Message',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: context.colors.ink,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.colors.bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                transaction.message,
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.colors.inkMuted,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.colors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Close',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // "Today" / "Yesterday" / "Mon d, yyyy" section header for a date.
  // ---------------------------------------------------------------------
  String _dateGroupLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(date.year, date.month, date.day);
    final diff = today.difference(that).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return '${_months[date.month - 1]} ${date.day}, ${date.year}';
  }

  // ---------------------------------------------------------------------
  // Lightweight keyword heuristics so cards can show a merchant-style
  // subtitle even though the Transaction model only carries bank /
  // sender / message / type.
  // ---------------------------------------------------------------------
  String _kindLabel(Transaction t) {
    final text = '${t.sender} ${t.message}'.toLowerCase();
    if (t.type == 'credit') {
      if (text.contains('salary')) return 'Salary Credit';
      if (text.contains('refund')) return 'Refund Credit';
      if (text.contains('interest')) return 'Interest Credit';
      return 'Incoming Credit';
    }
    if (text.contains('upi') || text.contains('transfer'))
      return 'Direct Debit';
    if (text.contains('atm')) return 'ATM Withdrawal';
    return 'Merchant Payment';
  }

  String _categoryLabel(Transaction t) {
    final text = '${t.sender} ${t.message}'.toLowerCase();
    if (t.type == 'credit') return 'Income';
    if (text.contains('coffee') ||
        text.contains('starbucks') ||
        text.contains('food') ||
        text.contains('restaurant')) {
      return 'Coffee & Dining';
    }
    if (text.contains('amazon') ||
        text.contains('shop') ||
        text.contains('store'))
      return 'Business';
    if (text.contains('fuel') ||
        text.contains('petrol') ||
        text.contains('uber') ||
        text.contains('ola'))
      return 'Transport';
    if (text.contains('bill') ||
        text.contains('electricity') ||
        text.contains('recharge'))
      return 'Bills';
    return 'General';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.bg,
      appBar: _buildAppBar(),
      floatingActionButton: _transactions.isNotEmpty
          ? FloatingActionButton(
              onPressed: () => _showSnack('Manual entry coming soon'),
              backgroundColor: context.colors.primary,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.add_rounded, color: Colors.white),
            )
          : null,
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: context.colors.primary,
                strokeWidth: 3,
              ),
            )
          : _transactions.isEmpty
          ? _buildEmptyState()
          : _buildBody(),
    );
  }

  // ---------------------------------------------------------------------
  // App bar — brand avatar + "XpenseCalc" wordmark + live total count,
  // matching HomeScreen. Sync + delete-all live as pastel action chips.
  // ---------------------------------------------------------------------
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: context.colors.bg,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      titleSpacing: 20,
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [context.colors.primary, context.colors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.account_balance_wallet_rounded,
              color: Colors.white,
              size: 17,
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'XpenseCalc',
                style: TextStyle(
                  color: context.colors.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              if (_transactions.isNotEmpty)
                Text(
                  '${_transactions.length} total',
                  style: TextStyle(
                    color: context.colors.inkMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.line),
            ),
            child: _isLoading
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.colors.primary,
                    ),
                  )
                : Icon(
                    Icons.sync_rounded,
                    color: context.colors.primary,
                    size: 16,
                  ),
          ),
          tooltip: 'Refresh',
          onPressed: _isLoading ? null : _loadTransactions,
        ),
        if (_transactions.isNotEmpty) ...[
          const SizedBox(width: 4),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: context.colors.debitSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.delete_sweep_rounded,
                color: context.colors.debit,
                size: 16,
              ),
            ),
            tooltip: 'Delete All Transactions',
            onPressed: () async {
              final confirmed = await _confirm(
                title: 'Delete all transactions?',
                message:
                    'This will permanently remove all ${_transactions.length} transactions. This action cannot be undone.',
                confirmLabel: 'Delete All',
              );
              if (confirmed == true) await _deleteAllTransactions();
            },
          ),
        ],
        const SizedBox(width: 16),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: context.colors.primarySoft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.receipt_long_rounded,
                color: context.colors.primary,
                size: 32,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No transactions yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: context.colors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Start by syncing your SMS data on the Home screen to see your transactions here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: context.colors.inkMuted,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Page header: big "Transactions" title + List/Grid pill switch.
  // ---------------------------------------------------------------------
  Widget _buildPageHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Transactions',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: context.colors.ink,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          _ViewToggle(
            mode: _viewMode,
            onChanged: (mode) => setState(() => _viewMode = mode),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontalPadding = width >= 1000
            ? (width - 1000) / 2 + 20
            : (width >= 480 ? 20.0 : 16.0);

        return RefreshIndicator(
          color: context.colors.primary,
          onRefresh: _loadTransactions,
          child: _viewMode == _ViewMode.list
              ? _buildGroupedList(horizontalPadding)
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollStartNotification)
                      _closeDetailPopup();
                    return false;
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          12,
                          horizontalPadding,
                          0,
                        ),
                        sliver: SliverToBoxAdapter(child: _buildPageHeader()),
                      ),
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          0,
                          horizontalPadding,
                          90,
                        ),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: width >= 1000
                                    ? 4
                                    : width >= 720
                                    ? 3
                                    : 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.88,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _GridTransactionCard(
                              transaction: _transactions[index],
                              onTap: (cardContext) => _showDetailPopup(
                                cardContext,
                                _transactions[index],
                              ),
                              onDelete: () =>
                                  _confirmAndDelete(_transactions[index]),
                            ),
                            childCount: _transactions.length,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _buildGroupedList(double horizontalPadding) {
    // Preserve the DB's existing order, just bucket consecutive items
    // under a shared date-group header.
    final groups = <String, List<Transaction>>{};
    for (final t in _transactions) {
      final key = _dateGroupLabel(t.date);
      groups.putIfAbsent(key, () => []).add(t);
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        12,
        horizontalPadding,
        90,
      ),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _buildPageHeader(),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
            child: Text(
              entry.key,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: context.colors.inkFaint,
                letterSpacing: 0.2,
              ),
            ),
          ),
          ...List.generate(entry.value.length, (i) {
            final t = entry.value[i];
            return Padding(
              padding: EdgeInsets.only(
                bottom: i == entry.value.length - 1 ? 0 : 10,
              ),
              child: _ListTransactionCard(
                transaction: t,
                kindLabel: _kindLabel(t),
                categoryLabel: _categoryLabel(t),
                onTap: () => _showMessageSheet(t),
                onDelete: () => _confirmAndDelete(t),
              ),
            );
          }),
        ],
      ],
    );
  }

  Future<void> _confirmAndDelete(Transaction transaction) async {
    final confirmed = await _confirm(
      title: 'Delete this transaction?',
      message: 'This action cannot be undone.',
      confirmLabel: 'Delete',
    );
    if (confirmed == true && transaction.id != null) {
      await _deleteTransaction(transaction.id!);
    }
  }
}

// ---------------------------------------------------------------------
// View toggle — pill switch with text labels, e.g. [ List ] [ Grid ]
// ---------------------------------------------------------------------
class _ViewToggle extends StatelessWidget {
  final _ViewMode mode;
  final ValueChanged<_ViewMode> onChanged;

  const _ViewToggle({required this.mode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _pill(context, Icons.view_list_rounded, 'List', _ViewMode.list),
        const SizedBox(width: 10),
        _pill(context, Icons.grid_view_rounded, 'Grid', _ViewMode.grid),
      ],
    );
  }

  Widget _pill(
    BuildContext context,
    IconData icon,
    String label,
    _ViewMode value,
  ) {
    final isActive = mode == value;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: isActive ? context.colors.primarySoft : context.colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive
                ? context.colors.primary.withValues(alpha: 0.35)
                : context.colors.line,
            width: isActive ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isActive
                  ? context.colors.primary
                  : context.colors.inkMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: isActive
                    ? context.colors.primary
                    : context.colors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// List row card — bank tag + kind label up top, merchant/sender name,
// date, amount and a small category label underneath the amount.
// ---------------------------------------------------------------------
class _ListTransactionCard extends StatelessWidget {
  final Transaction transaction;
  final String kindLabel;
  final String categoryLabel;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ListTransactionCard({
    required this.transaction,
    required this.kindLabel,
    required this.categoryLabel,
    required this.onTap,
    required this.onDelete,
  });

  bool get _isCredit => transaction.type == 'credit';

  String get _time {
    final parts = transaction.date.toString().split(' ');
    if (parts.length < 2) return '';
    final hm = parts[1].substring(0, 5).split(':');
    var hour = int.tryParse(hm[0]) ?? 0;
    final minute = hm[1];
    final period = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    // Icon direction matches the reference design: debit shows a
    // downward arrow, credit shows an upward arrow.
    final color = _isCredit ? context.colors.credit : context.colors.debit;
    final bg = _isCredit ? context.colors.creditSoft : context.colors.debitSoft;
    final dateStr = transaction.date.toString().split(' ')[0];

    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(_radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(_radius),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: context.colors.line),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.primarySoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      transaction.bank.toUpperCase(),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: context.colors.primary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      kindLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.colors.inkFaint,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      _isCredit
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      color: color,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          transaction.sender,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: context.colors.ink,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _time.isNotEmpty ? '$dateStr • $_time' : dateStr,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.colors.inkFaint,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${_isCredit ? '+' : '-'}₹${transaction.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        categoryLabel,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: color.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: onDelete,
                    child: Padding(
                      padding: EdgeInsets.only(left: 6, top: 2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: context.colors.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Grid tile card
// ---------------------------------------------------------------------
class _GridTransactionCard extends StatelessWidget {
  final Transaction transaction;
  final void Function(BuildContext cardContext) onTap;
  final VoidCallback onDelete;

  const _GridTransactionCard({
    required this.transaction,
    required this.onTap,
    required this.onDelete,
  });

  bool get _isCredit => transaction.type == 'credit';

  @override
  Widget build(BuildContext context) {
    final color = _isCredit ? context.colors.credit : context.colors.debit;
    final bg = _isCredit ? context.colors.creditSoft : context.colors.debitSoft;
    final dateStr = transaction.date.toString().split(' ')[0];

    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(_radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(_radius),
        onTap: () => onTap(context),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: context.colors.line),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isCredit
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      color: color,
                      size: 15,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: onDelete,
                    child: Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: context.colors.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _isCredit ? 'CREDIT' : 'DEBIT',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_isCredit ? '+' : '-'}₹${transaction.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Text(
                transaction.bank,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.colors.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Text(
                dateStr,
                style: TextStyle(
                  fontSize: 11,
                  color: context.colors.inkFaint,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Full-detail popup shown near the tapped grid tile.
// ---------------------------------------------------------------------
class _TransactionDetailPopup extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback onClose;
  final VoidCallback onDelete;

  const _TransactionDetailPopup({
    required this.transaction,
    required this.onClose,
    required this.onDelete,
  });

  bool get _isCredit => transaction.type == 'credit';

  @override
  Widget build(BuildContext context) {
    final color = _isCredit ? context.colors.credit : context.colors.debit;
    final bg = _isCredit ? context.colors.creditSoft : context.colors.debitSoft;
    final dateStr = transaction.date.toString().split(' ')[0];
    final timeStr = transaction.date.toString().split(' ').length > 1
        ? transaction.date.toString().split(' ')[1].substring(0, 5)
        : '';

    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 420),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.16),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _isCredit
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      color: color,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      _isCredit ? 'CREDIT' : 'DEBIT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: color,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: onClose,
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: context.colors.inkFaint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${_isCredit ? '+' : '-'}₹${transaction.amount.toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 16),
              _detailRow(
                context,
                Icons.account_balance_rounded,
                'Bank',
                transaction.bank,
              ),
              const SizedBox(height: 10),
              _detailRow(
                context,
                Icons.person_outline_rounded,
                'From',
                transaction.sender,
              ),
              const SizedBox(height: 10),
              _detailRow(
                context,
                Icons.schedule_rounded,
                'Date',
                timeStr.isNotEmpty ? '$dateStr · $timeStr' : dateStr,
              ),
              const SizedBox(height: 16),
              Text(
                'MESSAGE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: context.colors.inkFaint,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.colors.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  transaction.message,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.colors.inkMuted,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 16,
                    color: context.colors.debit,
                  ),
                  label: const Text('Delete Transaction'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.debit,
                    side: BorderSide(color: context.colors.debitSoft),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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

  Widget _detailRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: context.colors.inkFaint),
        const SizedBox(width: 8),
        SizedBox(
          width: 44,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: context.colors.inkFaint,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: context.colors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
