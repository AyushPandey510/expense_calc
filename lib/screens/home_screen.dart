import 'package:flutter/material.dart';
import '../services/sms_service.dart';
import '../services/database_service.dart';
import '../models/transaction.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SmsService _smsService = SmsService();
  final DatabaseService _dbService = DatabaseService();
  List<Transaction> _transactions = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
    _startSmsListener();
  }

  void _startSmsListener() {
    _smsService.startSmsListener((message) async {
      // Parse and save new transaction
      Transaction? transaction = _smsService.parseSingleSms(message);
      if (transaction != null) {
        await _dbService.insertTransaction(transaction);
        _loadTransactions(); // Refresh the list

        // Show notification for new transaction
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'New transaction: ₹${transaction.amount} (${transaction.type})',
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    });
  }

  Future<void> _loadTransactions() async {
    setState(() => _isLoading = true);
    try {
      _transactions = await _dbService.getAllTransactions();
    } catch (e) {
      // Handle error
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _syncSms() async {
    setState(() => _isLoading = true);

    try {
      // Show initial progress
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Requesting SMS permission...')),
      );

      // Request permission
      await _smsService.requestSmsPermission();

      // Show reading progress
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Reading SMS messages...')));

      // Get transactions (now optimized to read only recent SMS)
      var newTransactions = await _smsService.getAllSms();

      if (newTransactions.isNotEmpty) {
        // Show processing progress
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Processing ${newTransactions.length} transactions...',
            ),
          ),
        );

        // Save transactions to database
        for (var transaction in newTransactions) {
          await _dbService.insertTransaction(transaction);
        }

        // Reload transactions
        await _loadTransactions();

        // Show success
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Successfully synced ${newTransactions.length} transactions!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No bank SMS found in recent messages')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Overview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: _syncSms,
            tooltip: 'Sync SMS Data',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Transactions',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_transactions.length}',
                                style: Theme.of(context).textTheme.displaySmall
                                    ?.copyWith(
                                      color: Theme.of(context).primaryColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ],
                          ),
                          const Icon(
                            Icons.account_balance_wallet,
                            size: 50,
                            color: Colors.deepPurple,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Recent Transactions',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _transactions.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20.0),
                            child: Text(
                              'No transactions found yet. Sync your SMS data to get started!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                              ),
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _transactions.length,
                          itemBuilder: (context, index) {
                            final transaction = _transactions[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(vertical: 8),
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: transaction.type == 'credit'
                                      ? Colors.green.shade100
                                      : Colors.red.shade100,
                                  child: Icon(
                                    transaction.type == 'credit'
                                        ? Icons.arrow_upward
                                        : Icons.arrow_downward,
                                    color: transaction.type == 'credit'
                                        ? Colors.green
                                        : Colors.red,
                                  ),
                                ),
                                title: Text(
                                  '${transaction.type.toUpperCase()}: ₹${transaction.amount}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text(
                                  '${transaction.bank} - ${transaction.date.toString().split(' ')[0]}',
                                ),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16,
                                  color: Colors.grey,
                                ),
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
    );
  }
}
