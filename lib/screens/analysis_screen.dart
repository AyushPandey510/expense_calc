import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/database_service.dart';
import '../models/transaction.dart';

class AnalysisScreen extends StatefulWidget {
  const AnalysisScreen({super.key});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  final DatabaseService _dbService = DatabaseService();
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();
  double _totalSpending = 0.0;
  Map<String, double> _spendingByBank = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadAnalysisData();
  }

  Future<void> _loadAnalysisData() async {
    setState(() => _isLoading = true);
    try {
      _totalSpending = await _dbService.getTotalSpending(_startDate, _endDate);
      _spendingByBank = await _dbService.getSpendingByBank(
        _startDate,
        _endDate,
      );
    } catch (e) {
      // Handle error
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _selectDateRange() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );

    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
      _loadAnalysisData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Spending Analysis')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date Range Selector
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          const Text(
                            'Select Date Range',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${DateFormat('dd/MM/yyyy').format(_startDate)} - ${DateFormat('dd/MM/yyyy').format(_endDate)}',
                            style: const TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton(
                            onPressed: _selectDateRange,
                            child: const Text('Change Date Range'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Total Spending
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          const Text(
                            'Total Spending',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '₹${_totalSpending.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 24,
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Spending by Bank
                  const Text(
                    'Spending by Bank',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),

                  _spendingByBank.isEmpty
                      ? const Text('No spending data available')
                      : Column(
                          children: _spendingByBank.entries.map((entry) {
                            double percentage = (_totalSpending > 0)
                                ? (entry.value / _totalSpending) * 100
                                : 0;
                            return Card(
                              child: ListTile(
                                title: Text(entry.key),
                                subtitle: Text(
                                  '₹${entry.value.toStringAsFixed(2)}',
                                ),
                                trailing: Text(
                                  '${percentage.toStringAsFixed(1)}%',
                                ),
                                leading: Container(
                                  width: 20,
                                  height: 20,
                                  color: Colors.blue,
                                ),
                              ),
                            );
                          }).toList(),
                        ),

                  const SizedBox(height: 20),

                  // Quick Date Ranges
                  const Text(
                    'Quick Select',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _startDate = DateTime.now().subtract(
                              const Duration(days: 7),
                            );
                            _endDate = DateTime.now();
                          });
                          _loadAnalysisData();
                        },
                        child: const Text('Last 7 Days'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _startDate = DateTime.now().subtract(
                              const Duration(days: 30),
                            );
                            _endDate = DateTime.now();
                          });
                          _loadAnalysisData();
                        },
                        child: const Text('Last 30 Days'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _startDate = DateTime.now().subtract(
                              const Duration(days: 90),
                            );
                            _endDate = DateTime.now();
                          });
                          _loadAnalysisData();
                        },
                        child: const Text('Last 3 Months'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
