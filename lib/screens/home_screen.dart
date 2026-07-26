import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../services/sms_service.dart';
import '../services/database_service.dart';
import '../models/transaction.dart';
import 'transactions_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final SmsService _smsService = SmsService();
  final DatabaseService _dbService = DatabaseService();
  List<Transaction> _transactions = [];
  bool _isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  static const double _radius = 20;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _loadTransactions();
    _startSmsListener();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _startSmsListener() {
    _smsService.startSmsListener((message) async {
      Transaction? transaction = _smsService.parseSingleSms(message);
      if (transaction != null && mounted) {
        await _dbService.insertTransaction(transaction);
        _loadTransactions();

        if (mounted) {
          _showSnack(
            'New transaction: ₹${transaction.amount.toStringAsFixed(2)} (${transaction.type})',
          );
        }
      }
    });
  }

  Future<void> _loadTransactions() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      _transactions = await _dbService.getAllTransactions();
    } catch (e) {
      if (mounted) _showSnack('Error loading transactions: $e', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _animController.forward(from: 0);
      }
    }
  }

  Future<void> _syncSms(int days) async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      if (mounted) _showSnack('Requesting SMS permission…');

      await _smsService.requestSmsPermission();

      if (mounted) {
        final String rangeText = days == 0 ? 'all SMS' : 'last $days days SMS';
        _showSnack('Reading $rangeText…');
      }

      var newTransactions = await _smsService.getAllSms(days: days);

      if (newTransactions.isNotEmpty) {
        await _dbService.insertTransactions(newTransactions);
        await _loadTransactions();
        if (mounted) {
          _showSnack(
            'Successfully synced ${newTransactions.length} transactions!',
          );
        }
      } else {
        if (mounted) _showSnack('No bank SMS found in selected range');
      }
    } catch (e) {
      if (mounted) _showSnack('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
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

  double get _totalIncome => _transactions
      .where((t) => t.type == 'credit')
      .fold(0.0, (sum, t) => sum + t.amount);

  double get _totalExpense => _transactions
      .where((t) => t.type == 'debit')
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Naive month-over-month change in total transaction volume
  /// (current calendar month vs previous calendar month), used to
  /// power the small trend badge on the hero card.
  double? get _monthOverMonthChangePercent {
    if (_transactions.isEmpty) return null;
    final now = DateTime.now();
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);

    double thisMonthTotal = 0;
    double lastMonthTotal = 0;
    for (final t in _transactions) {
      if (!t.date.isBefore(thisMonthStart)) {
        thisMonthTotal += t.amount;
      } else if (!t.date.isBefore(lastMonthStart) &&
          t.date.isBefore(thisMonthStart)) {
        lastMonthTotal += t.amount;
      }
    }
    if (lastMonthTotal == 0) return null;
    return ((thisMonthTotal - lastMonthTotal) / lastMonthTotal) * 100;
  }

  String _formatAmount(double amount) {
    final rounded = amount.toStringAsFixed(0);
    final buffer = StringBuffer();
    final chars = rounded.split('').reversed.toList();
    for (int i = 0; i < chars.length; i++) {
      buffer.write(chars[i]);
      final pos = i + 1;
      if (pos == 3 || (pos > 3 && (pos - 3) % 2 == 0)) {
        if (i != chars.length - 1) buffer.write(',');
      }
    }
    return buffer.toString().split('').reversed.join();
  }

  // ---------------------------------------------------------------------
  // Bank → icon / accent mapping for the recent-transactions list, so
  // each bank reads as visually distinct at a glance.
  // ---------------------------------------------------------------------
  IconData _bankIcon(String bank) {
    final b = bank.toUpperCase();
    if (b.contains('ICICI')) return Icons.credit_card_rounded;
    if (b.contains('SBI')) return Icons.storefront_rounded;
    return Icons.account_balance_rounded;
  }

  Color _bankColor(String bank) {
    final b = bank.toUpperCase();
    if (b.contains('ICICI')) return context.colors.credit;
    if (b.contains('SBI')) return context.colors.debit;
    return context.colors.primary;
  }

  Color _bankSoftColor(String bank) {
    final b = bank.toUpperCase();
    if (b.contains('ICICI')) return context.colors.creditSoft;
    if (b.contains('SBI')) return context.colors.debitSoft;
    return context.colors.primarySoft;
  }

  void _showSyncSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(24),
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
              'Sync SMS Data',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: context.colors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose how far back to scan your messages',
              style: TextStyle(fontSize: 13, color: context.colors.inkMuted),
            ),
            const SizedBox(height: 18),
            _syncOption(
              icon: Icons.today_rounded,
              label: 'Last 90 Days',
              subtitle: 'Quick sync',
              onTap: () => _syncSms(90),
            ),
            const SizedBox(height: 10),
            _syncOption(
              icon: Icons.calendar_month_rounded,
              label: 'Last 180 Days',
              subtitle: 'Recommended',
              onTap: () => _syncSms(180),
              highlighted: true,
            ),
            const SizedBox(height: 10),
            _syncOption(
              icon: Icons.all_inclusive_rounded,
              label: 'All SMS',
              subtitle: 'Full history scan',
              onTap: () => _syncSms(0),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: context.colors.inkMuted,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _syncOption({
    required IconData icon,
    required String label,
    required String subtitle,
    required VoidCallback onTap,
    bool highlighted = false,
  }) {
    return Material(
      color: highlighted ? context.colors.primarySoft : context.colors.bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.of(context).pop();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: highlighted
                      ? context.colors.primary
                      : context.colors.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: highlighted
                      ? null
                      : Border.all(color: context.colors.line),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: highlighted ? Colors.white : context.colors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.colors.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.colors.inkFaint.withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showTransactionDialog(Transaction transaction) {
    final isCredit = transaction.type == 'credit';
    final color = isCredit ? context.colors.credit : context.colors.debit;
    final bg = isCredit ? context.colors.creditSoft : context.colors.debitSoft;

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
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    isCredit
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    color: color,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${isCredit ? '+' : '-'}₹${transaction.amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _dialogRow('Bank', transaction.bank),
            const SizedBox(height: 10),
            _dialogRow('Sender', transaction.sender),
            const SizedBox(height: 10),
            _dialogRow('Date', transaction.date.toString().split(' ')[0]),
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
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.colors.bg,
                borderRadius: BorderRadius.circular(14),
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

  Widget _dialogRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: context.colors.inkFaint,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              color: context.colors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.bg,
      appBar: _buildAppBar(),
      body: _isLoading && _transactions.isEmpty
          ? Center(
              child: CircularProgressIndicator(
                color: context.colors.primary,
                strokeWidth: 3,
              ),
            )
          : _buildBody(),
    );
  }

  // ---------------------------------------------------------------------
  // App bar — brand avatar + "XpenseCalc" wordmark, refresh action.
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
          Text(
            'XpenseCalc',
            style: TextStyle(
              color: context.colors.primary,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 20),
          child: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: context.colors.line),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colors.primary,
                      ),
                    )
                  : Icon(
                      Icons.sync_rounded,
                      color: context.colors.primary,
                      size: 18,
                    ),
            ),
            tooltip: 'Sync SMS Data',
            onPressed: _isLoading ? null : _showSyncSheet,
          ),
        ),
      ],
    );
  }

  Widget _buildBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final horizontalPadding = width >= 1000
            ? (width - 1000) / 2 + 20
            : (width >= 480 ? 20.0 : 16.0);
        final isWide = width >= 720;

        return RefreshIndicator(
          color: context.colors.primary,
          onRefresh: _loadTransactions,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              20,
            ),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeroCard(isWide),
                  const SizedBox(height: 16),
                  _buildStatsRow(),
                  const SizedBox(height: 28),
                  _buildRecentHeader(),
                  const SizedBox(height: 12),
                  _transactions.isEmpty
                      ? _buildEmptyState()
                      : _buildRecentList(),
                  const SizedBox(height: 22),
                  _buildQuickActions(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------
  // Hero card — total transactions + a month-over-month trend badge.
  // ---------------------------------------------------------------------
  Widget _buildHeroCard(bool isWide) {
    final change = _monthOverMonthChangePercent;
    final isPositive = (change ?? 0) >= 0;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.colors.primary, context.colors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: context.colors.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL TRANSACTIONS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.75),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_transactions.length}',
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (change != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPositive
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${isPositive ? '+' : ''}${change.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'vs last month',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              _transactions.isEmpty
                  ? 'Sync your SMS to get started'
                  : 'Tracked automatically from bank SMS',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: _StatChip(
            icon: Icons.north_east_rounded,
            label: 'Income',
            value: '₹${_formatAmount(_totalIncome)}',
            color: context.colors.credit,
            bg: context.colors.creditSoft,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatChip(
            icon: Icons.south_west_rounded,
            label: 'Expense',
            value: '₹${_formatAmount(_totalExpense)}',
            color: context.colors.debit,
            bg: context.colors.debitSoft,
          ),
        ),
      ],
    );
  }

  Widget _buildRecentHeader() {
    return Row(
      children: [
        Text(
          'Recent Transactions',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: context.colors.ink,
            letterSpacing: -0.2,
          ),
        ),
        const Spacer(),
        if (_transactions.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const TransactionsScreen(),
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'View All',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 2),
                Icon(Icons.arrow_forward_rounded, size: 15),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: context.colors.line),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: context.colors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              Icons.sms_rounded,
              color: context.colors.primary,
              size: 28,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'No transactions yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.colors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sync your bank SMS to automatically\ntrack your spending here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: context.colors.inkMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _showSyncSheet,
            icon: const Icon(Icons.sync_rounded, size: 17),
            label: const Text('Sync SMS Now'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentList() {
    final recent = _transactions.take(10).toList();
    return Column(
      children: List.generate(recent.length, (index) {
        final t = recent[index];
        return Padding(
          padding: EdgeInsets.only(bottom: index == recent.length - 1 ? 0 : 10),
          child: _RecentTransactionRow(
            transaction: t,
            icon: _bankIcon(t.bank),
            iconColor: _bankColor(t.bank),
            iconBg: _bankSoftColor(t.bank),
            onTap: () => _showTransactionDialog(t),
          ),
        );
      }),
    );
  }

  // ---------------------------------------------------------------------
  // Quick actions — sync, add manually, scan QR, view reports.
  // ---------------------------------------------------------------------
  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          flex: 1,
          child: _QuickActionButton(
            icon: Icons.send_rounded,
            filled: true,
            onTap: _isLoading ? null : _showSyncSheet,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.add_rounded,
            onTap: () => _showSnack('Manual entry coming soon'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.qr_code_scanner_rounded,
            onTap: () => _showSnack('QR scan coming soon'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionButton(
            icon: Icons.description_rounded,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => const TransactionsScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Income / expense stat chip
// ---------------------------------------------------------------------
class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color bg;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: context.colors.ink,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Recent transaction row — icon/color now driven by the bank.
// ---------------------------------------------------------------------
class _RecentTransactionRow extends StatelessWidget {
  final Transaction transaction;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback onTap;

  const _RecentTransactionRow({
    required this.transaction,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.onTap,
  });

  bool get _isCredit => transaction.type == 'credit';

  @override
  Widget build(BuildContext context) {
    final amountColor = _isCredit
        ? context.colors.credit
        : context.colors.debit;

    return Material(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.colors.line),
          ),
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transaction.bank,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.colors.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      transaction.date.toString().split(' ')[0],
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.colors.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${_isCredit ? '+' : '-'}₹${transaction.amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: amountColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isCredit ? 'Credit' : 'Debit',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: context.colors.inkFaint,
                      fontWeight: FontWeight.w600,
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
// Quick action circular button (used in the row above the nav bar).
// ---------------------------------------------------------------------
class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool filled;

  const _QuickActionButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? context.colors.primary : context.colors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: filled ? null : Border.all(color: context.colors.line),
            boxShadow: filled
                ? [
                    BoxShadow(
                      color: context.colors.primary.withValues(alpha: 0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 20,
            color: filled ? Colors.white : context.colors.primary,
          ),
        ),
      ),
    );
  }
}
