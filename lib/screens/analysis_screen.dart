import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';
import '../theme/app_colors.dart';

const double _radius = 20;
const double _gap = 16;

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen>
    with SingleTickerProviderStateMixin {
  final DatabaseService _dbService = DatabaseService();
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = _endOfDay(DateTime.now());
  double _totalSpending = 0.0;
  Map<String, double> _spendingByBank = {};
  bool _isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  static DateTime _endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59);
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.02),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _loadAnalysisData();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _loadAnalysisData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      _totalSpending = await _dbService.getTotalSpending(_startDate, _endDate);
      _spendingByBank = await _dbService.getSpendingByBank(
        _startDate,
        _endDate,
      );
    } catch (e) {
      if (mounted) {
        final c = context.colors;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: c.ink,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Text('Error loading analysis: $e'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _animController.forward(from: 0);
      }
    }
  }

  Future<void> _selectDateRange() async {
    final c = context.colors;
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: c.primary,
              onPrimary: Colors.white,
              surface: c.surface,
              onSurface: c.ink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = _endOfDay(picked.end);
      });
      _loadAnalysisData();
    }
  }

  void _applyFilter(int days) {
    setState(() {
      _startDate = DateTime.now().subtract(Duration(days: days));
      _endDate = _endOfDay(DateTime.now());
    });
    _loadAnalysisData();
  }

  String _formatDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

  int _getSelectedFilterIndex() {
    final now = DateTime.now();
    final diff = _endOfDay(now).difference(_startDate).inDays;
    if (diff == 7) return 0;
    if (diff == 30) return 1;
    if (diff >= 89 && diff <= 91) return 2;
    if (now.year == _startDate.year && _startDate.month == 1) return 3;
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: _buildAppBar(context),
      body: _isLoading ? _buildLoadingState() : _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWide = width >= 720;
        final horizontalPadding = width >= 1000
            ? (width - 1000) / 2 + 24
            : (width >= 480 ? 20.0 : 16.0);

        return RefreshIndicator(
          color: context.colors.primary,
          onRefresh: _loadAnalysisData,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              _gap,
              horizontalPadding,
              32,
            ),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: isWide
                    ? _buildWideLayout(context)
                    : _buildNarrowLayout(context),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNarrowLayout(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDateRangeCard(),
        const SizedBox(height: _gap),
        _buildTotalSpendingCard(),
        const SizedBox(height: _gap),
        _buildQuickFilters(),
        const SizedBox(height: _gap),
        if (_spendingByBank.isNotEmpty) ...[
          _buildDistributionCard(),
          const SizedBox(height: _gap),
        ],
        _buildSpendingByBankCard(),
      ],
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildDateRangeCard()),
            const SizedBox(width: _gap),
            Expanded(child: _buildTotalSpendingCard()),
          ],
        ),
        const SizedBox(height: _gap),
        _buildQuickFilters(),
        const SizedBox(height: _gap),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_spendingByBank.isNotEmpty) ...[
                Expanded(flex: 5, child: _buildDistributionCard()),
                const SizedBox(width: _gap),
              ],
              Expanded(
                flex: 6,
                child: _buildSpendingByBankCard(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              color: context.colors.primary,
              strokeWidth: 3,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Loading your spending…',
            style: TextStyle(color: context.colors.inkMuted, fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final c = context.colors;
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Icon(Icons.arrow_back_ios_new_rounded, color: c.primary, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        'Spending Analysis',
        style: TextStyle(
          color: c.primary,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.ios_share_rounded, color: c.primary, size: 19),
          onPressed: () {},
        ),
        IconButton(
          icon: _isLoading
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                )
              : Icon(Icons.sync_rounded, color: c.primary, size: 19),
          onPressed: _isLoading ? null : _loadAnalysisData,
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildDateRangeCard() {
    final c = context.colors;
    return _Card(
      onTap: _selectDateRange,
      child: Row(
        children: [
          _IconBadge(
            icon: Icons.calendar_today_rounded,
            color: c.primary,
            bg: c.primarySoft,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DATE RANGE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.inkFaint,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_formatDate(_startDate)} – ${_formatDate(_endDate)}',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.ink,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.inkFaint.withValues(alpha: 0.8)),
        ],
      ),
    );
  }

  Widget _buildTotalSpendingCard() {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [c.primary, c.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(
            color: c.primary.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Primary Wallet',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'TOTAL SPENDING',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.75),
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '₹${_formatAmount(_totalSpending)}',
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                letterSpacing: -0.8,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Across ${_spendingByBank.length} ${_spendingByBank.length == 1 ? 'different source' : 'different sources'}',
            style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.85)),
          ),
        ],
      ),
    );
  }

  Widget _buildDistributionCard() {
    final c = context.colors;
    final entries = _spendingByBank.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle('Distribution'),
          const SizedBox(height: 20),
          Center(
            child: SizedBox(
              height: 180,
              width: 180,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  PieChart(
                    PieChartData(
                      sections: _buildPieChartSections(entries),
                      centerSpaceRadius: 56,
                      sectionsSpace: 3,
                      startDegreeOffset: -90,
                    ),
                    swapAnimationDuration: const Duration(milliseconds: 400),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entries.length.toString().padLeft(2, '0'),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: c.primary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        entries.length == 1 ? 'Source' : 'Sources',
                        style: TextStyle(fontSize: 11, color: c.inkMuted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            children: List.generate(entries.length, (index) {
              final entry = entries[index];
              final pct = _totalSpending > 0
                  ? (entry.value / _totalSpending) * 100
                  : 0.0;
              final color = c.chartSeries[index % c.chartSeries.length];
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${entry.key} (${pct.toStringAsFixed(0)}%)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.inkMuted,
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSpendingByBankCard() {
    final c = context.colors;
    final entries = _spendingByBank.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return _Card(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _SectionTitle('Spending by Bank'),
              const Spacer(),
              if (entries.isNotEmpty)
                TextButton(
                  onPressed: () {},
                  style: TextButton.styleFrom(
                    foregroundColor: c.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'View All',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.inbox_rounded, color: c.inkFaint, size: 32),
                    const SizedBox(height: 10),
                    Text(
                      'No spending data for this range',
                      style: TextStyle(color: c.inkMuted, fontSize: 13.5, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            )
          else
            ...List.generate(entries.length, (index) {
              final entry = entries[index];
              final pct = _totalSpending > 0
                  ? (entry.value / _totalSpending) * 100
                  : 0.0;
              final color = c.chartSeries[index % c.chartSeries.length];
              return _buildBankRow(entry.key, entry.value, pct, color);
            }),
          if (entries.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: c.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Text(
                    'Total',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '₹${_formatAmount(_totalSpending)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBankRow(String name, double amount, double pct, Color color) {
    final c = context.colors;
    final tag = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).first.toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  tag,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: c.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '₹${_formatAmount(amount)}',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  Text(
                    '${pct.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _totalSpending > 0 ? amount / _totalSpending : 0,
              backgroundColor: c.line,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilters() {
    final c = context.colors;
    final filters = [
      ('7D', 'Last 7 Days', 7),
      ('30D', 'Last 30 Days', 30),
      ('3M', 'Last 3 Months', 90),
      ('1Y', 'This Year', 365),
    ];
    final selected = _getSelectedFilterIndex();

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.primarySoft,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: List.generate(filters.length, (index) {
              final isActive = selected == index;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _applyFilter(filters[index].$3),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    alignment: Alignment.center,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: isActive ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      constraints.maxWidth < 380 ? filters[index].$1 : filters[index].$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: isActive ? c.primary : c.inkMuted,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  List<PieChartSectionData> _buildPieChartSections(
    List<MapEntry<String, double>> entries,
  ) {
    final c = context.colors;
    return entries.asMap().entries.map((indexedEntry) {
      final index = indexedEntry.key;
      final entry = indexedEntry.value;
      final percentage = _totalSpending > 0
          ? (entry.value / _totalSpending) * 100
          : 0.0;
      final color = c.chartSeries[index % c.chartSeries.length];
      return PieChartSectionData(
        color: color,
        value: entry.value,
        title: percentage >= 8 ? '${percentage.toStringAsFixed(0)}%' : '',
        radius: 30,
        titleStyle: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      );
    }).toList();
  }

  String _formatAmount(double amount) {
    if (amount == amount.roundToDouble() && amount < 100000) {
      return NumberFormat('#,##0', 'en_IN').format(amount);
    }
    return NumberFormat('#,##0.00', 'en_IN').format(amount);
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const _Card({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final content = Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: c.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) return content;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(_radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(_radius),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;

  const _IconBadge({
    required this.icon,
    required this.color,
    required this.bg,
  });

  @override
  Widget build(BuildContext context) {
    const size = 48.0;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.42),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: context.colors.ink,
        letterSpacing: -0.2,
      ),
    );
  }
}
