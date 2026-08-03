import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, XFile, ShareParams;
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
  Map<String, double> _spendingByLabel = {};
  Map<String, Map<String, dynamic>> _labelStats = {};
  bool _showAllLabels = false;
  bool _isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  void Function()? _dbListener;

  static DateTime _endOfDay(DateTime date) {
    return DateTime(date.year, date.month, date.day, 23, 59, 59);
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _loadAnalysisData();
    _dbListener = () {
      if (mounted) _loadAnalysisData();
    };
    DatabaseService.changeNotifier.addListener(_dbListener!);
  }

  @override
  void dispose() {
    if (_dbListener != null) {
      DatabaseService.changeNotifier.removeListener(_dbListener!);
    }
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
      _spendingByLabel = await _dbService.getSpendingByLabel(_startDate, _endDate);
      _labelStats = await _dbService.getLabelStats(_startDate, _endDate);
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
        _animController.reset();
        setState(() => _isLoading = false);
        _animController.forward();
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

  Future<void> _shareReport() async {
    final sorted = _spendingByBank.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context ctx) => [
          pw.Header(
            level: 0,
            child: pw.Text('Spending Analysis Report', style: pw.TextStyle(fontSize: 22)),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${_formatDate(_startDate)} - ${_formatDate(_endDate)}',
            style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 24),
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: PdfColors.indigo,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('TOTAL SPENDING',
                    style: pw.TextStyle(fontSize: 10, color: PdfColors.white)),
                pw.SizedBox(height: 6),
                pw.Text('Rs. ${_formatAmount(_totalSpending)}',
                    style: pw.TextStyle(fontSize: 28, color: PdfColors.white)),
              ],
            ),
          ),
          pw.SizedBox(height: 24),
          if (sorted.isNotEmpty) ...[
            pw.Header(level: 1, child: pw.Text('Breakdown by Bank', style: pw.TextStyle(fontSize: 16))),
            pw.SizedBox(height: 8),
            ...sorted.map((entry) {
              final pct = _totalSpending > 0 ? (entry.value / _totalSpending) * 100 : 0.0;
              return pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                margin: const pw.EdgeInsets.only(bottom: 4),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(entry.key, style: pw.TextStyle(fontSize: 12)),
                    pw.Text(
                      'Rs. ${_formatAmount(entry.value)}  (${pct.toStringAsFixed(0)}%)',
                      style: pw.TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              );
            }),
          ],
          pw.SizedBox(height: 32),
          pw.Divider(),
          pw.SizedBox(height: 8),
          pw.Text(
            'Generated by XpenseCalc',
            style: pw.TextStyle(fontSize: 10, color: PdfColors.grey500),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/spending_report.pdf');
    await file.writeAsBytes(await pdf.save());

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'Spending Analysis Report',
      ),
    );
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
        if (_spendingByLabel.isNotEmpty) ...[
          const SizedBox(height: _gap),
          _buildLabelDistributionCard(),
          const SizedBox(height: _gap),
          _buildSpendingByLabelCard(),
          const SizedBox(height: _gap),
          _buildLabelStatsCard(),
        ],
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
        if (_spendingByLabel.isNotEmpty) ...[
          const SizedBox(height: _gap),
          _buildLabelDistributionCard(),
          const SizedBox(height: _gap),
          _buildSpendingByLabelCard(),
          const SizedBox(height: _gap),
          _buildLabelStatsCard(),
        ],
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
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      titleSpacing: 20,
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Image.asset(
              'assets/XpenseCalc_logo.png',
              width: 34,
              height: 34,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'XpenseCalc',
            style: TextStyle(
              color: c.primary,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: Icon(
              Icons.ios_share_rounded,
              color: c.primary,
              size: 16,
            ),
          ),
          tooltip: 'Share Report',
          onPressed: _shareReport,
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: _isLoading
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  )
                : Icon(
                    Icons.sync_rounded,
                    color: c.primary,
                    size: 16,
                  ),
          ),
          tooltip: 'Refresh',
          onPressed: _isLoading ? null : _loadAnalysisData,
        ),
        const SizedBox(width: 16),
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
                  onPressed: _openSpendingByBankView,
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

  Widget _buildSpendingByLabelCard() {
    final c = context.colors;
    final entries = _spendingByLabel.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const int initialCount = 6;
    final showAll = _showAllLabels || entries.length <= initialCount;
    final displayed = showAll ? entries : entries.take(initialCount).toList();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bookmark_rounded, size: 16, color: c.primary),
              const SizedBox(width: 8),
              Text(
                'Spending by Label',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: c.ink, letterSpacing: -0.2),
              ),
              const Spacer(),
              if (entries.length > initialCount)
                GestureDetector(
                  onTap: () => setState(() => _showAllLabels = !_showAllLabels),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      showAll ? 'Show Less' : 'Show All (${entries.length})',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.primary),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          ...List.generate(displayed.length, (index) {
            final entry = displayed[index];
            final pct = _totalSpending > 0 ? (entry.value / _totalSpending) * 100 : 0.0;
            final color = c.chartSeries[index % c.chartSeries.length];
            return Padding(
              padding: EdgeInsets.only(bottom: index == displayed.length - 1 ? 0 : 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      entry.key,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '₹${_formatAmount(entry.value)}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${pct.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildLabelDistributionCard() {
    final c = context.colors;
    final entries = _spendingByLabel.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    const int initialCount = 6;
    final showAll = _showAllLabels || entries.length <= initialCount;
    final legendEntries = showAll ? entries : entries.take(initialCount).toList();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _SectionTitle('Label Distribution'),
              const Spacer(),
              if (entries.length > initialCount)
                GestureDetector(
                  onTap: () => setState(() => _showAllLabels = !_showAllLabels),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      showAll ? 'Show Less' : 'Show All (${entries.length})',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.primary),
                    ),
                  ),
                ),
            ],
          ),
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
                      sections: _buildPieChartSections(showAll ? entries : entries.take(initialCount).toList()),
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
                        entries.length == 1 ? 'Label' : 'Labels',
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
            children: List.generate(legendEntries.length, (index) {
              final entry = legendEntries[index];
              final pct = _totalSpending > 0 ? (entry.value / _totalSpending) * 100 : 0.0;
              final color = c.chartSeries[index % c.chartSeries.length];
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${entry.key}  ${pct.toStringAsFixed(0)}%',
                    style: TextStyle(fontSize: 11.5, color: c.inkMuted, fontWeight: FontWeight.w600),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildLabelStatsCard() {
    final c = context.colors;
    final entries = _spendingByLabel.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final totalLabels = entries.length;
    final mostSpent = entries.isNotEmpty ? entries.first.key : '';
    final mostSpentAmount = entries.isNotEmpty ? entries.first.value : 0.0;
    final avgPerLabel = totalLabels > 0 ? _totalSpending / totalLabels : 0.0;
    final totalLabeledTxns = _labelStats.values.fold<int>(0, (sum, s) => sum + (s['count'] as int));

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, size: 16, color: c.primary),
              const SizedBox(width: 8),
              Text(
                'Label Insights',
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: c.ink, letterSpacing: -0.2),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statBox(c, 'Labels Used', '$totalLabels', Icons.bookmark_rounded),
              const SizedBox(width: 10),
              _statBox(c, 'Labeled Txns', '$totalLabeledTxns', Icons.receipt_rounded),
              const SizedBox(width: 10),
              _statBox(c, 'Avg / Label', '₹${_formatAmount(avgPerLabel)}', Icons.bar_chart_rounded),
            ],
          ),
          if (mostSpent.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.emoji_events_rounded, size: 16, color: c.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Most spent on "$mostSpent" — ₹${_formatAmount(mostSpentAmount)}',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.primary),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (entries.length >= 3) ...[
            const SizedBox(height: 14),
            Text(
              'TOP LABELS',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: c.inkFaint, letterSpacing: 0.4),
            ),
            const SizedBox(height: 8),
            ...List.generate(entries.length > 3 ? 3 : entries.length, (index) {
              final entry = entries[index];
              final pct = _totalSpending > 0 ? (entry.value / _totalSpending) * 100 : 0.0;
              final color = c.chartSeries[index % c.chartSeries.length];
              return Padding(
                padding: EdgeInsets.only(bottom: index == 2 ? 0 : 8),
                child: Row(
                  children: [
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        entry.key,
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.ink),
                      ),
                    ),
                    Text(
                      '₹${_formatAmount(entry.value)}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.ink),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${pct.toStringAsFixed(0)}%',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.inkMuted),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _statBox(AppColors c, String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 14, color: c.inkFaint),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: c.ink),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(fontSize: 9.5, color: c.inkFaint, fontWeight: FontWeight.w600),
            ),
          ],
        ),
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

  void _openSpendingByBankView() {
    final entries = _spendingByBank.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SpendingByBankView(
          entries: entries,
          total: _totalSpending,
          startDate: _startDate,
          endDate: _endDate,
        ),
      ),
    );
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

// ---------------------------------------------------------------------
// Full-screen "Spending by Bank" breakdown opened from the card's
// "View All" action — a clean, readable list of every bank.
// ---------------------------------------------------------------------
class _SpendingByBankView extends StatelessWidget {
  final List<MapEntry<String, double>> entries;
  final double total;
  final DateTime startDate;
  final DateTime endDate;

  const _SpendingByBankView({
    required this.entries,
    required this.total,
    required this.startDate,
    required this.endDate,
  });

  String _formatAmount(double amount) {
    if (amount == amount.roundToDouble() && amount < 100000) {
      return NumberFormat('#,##0', 'en_IN').format(amount);
    }
    return NumberFormat('#,##0.00', 'en_IN').format(amount);
  }

  String _formatDate(DateTime date) => DateFormat('d MMM yyyy').format(date);

  String _tag(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.split(RegExp(r'\s+')).first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: const Text('Spending by Bank'),
      ),
      body: entries.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_rounded, color: c.inkFaint, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    'No spending data for this range',
                    style: TextStyle(
                      color: c.inkMuted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Container(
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
                      Text(
                        '₹${_formatAmount(total)}',
                        style: const TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${_formatDate(startDate)} – ${_formatDate(endDate)} · ${entries.length} bank${entries.length == 1 ? '' : 's'}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                ...List.generate(entries.length, (index) {
                  final entry = entries[index];
                  final pct = total > 0 ? (entry.value / total) * 100 : 0.0;
                  final color = c.chartSeries[index % c.chartSeries.length];
                  return _buildBankRow(context, entry.key, entry.value, pct, color);
                }),
              ],
            ),
    );
  }

  Widget _buildBankRow(
    BuildContext context,
    String name,
    double amount,
    double pct,
    Color color,
  ) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  _tag(name),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pct.toStringAsFixed(1)}% of spending',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '₹${_formatAmount(amount)}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: c.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total > 0 ? amount / total : 0,
              backgroundColor: c.line,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 6,
            ),
          ),
        ],
      ),
    );
  }
}
