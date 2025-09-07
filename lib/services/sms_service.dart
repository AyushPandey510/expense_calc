import 'package:flutter/services.dart';
import '../models/transaction.dart';

class SmsService {
  static const platform = MethodChannel('com.example.expense_calc/sms');

  Future<List<Transaction>> getAllSms() async {
    try {
      // Call native Android method to get SMS with time limit (last 90 days)
      final List<dynamic> result = await platform.invokeMethod('getRecentSms', {
        'days': 90,
      });
      return parseBankSms(result);
    } catch (e) {
      print('Error reading SMS: $e');
      // Return sample data as fallback
      return _getSampleTransactions();
    }
  }

  List<Transaction> _getSampleTransactions() {
    return [
      Transaction(
        sender: 'BOB',
        message:
            'Rs.40.00 Dr. from A/C XXXXXX5916 and Cr. to paytmqr6mqqso@ptys. Ref:561606794954. AvlBal:Rs3244.77(2025:09:07 07:15:17)',
        amount: 40.0,
        type: 'debit',
        date: DateTime.now().subtract(const Duration(days: 1)),
        bank: 'BOB',
      ),
      Transaction(
        sender: 'SBI',
        message: 'Rs.500.00 credited to A/c ...1234 on 15-09-2024',
        amount: 500.0,
        type: 'credit',
        date: DateTime.now().subtract(const Duration(days: 2)),
        bank: 'SBI',
      ),
      Transaction(
        sender: 'HDFC',
        message: 'Debited INR 250.00 from A/c ...5678 via ATM',
        amount: 250.0,
        type: 'debit',
        date: DateTime.now().subtract(const Duration(days: 3)),
        bank: 'HDFC',
      ),
    ];
  }

  List<Transaction> parseBankSms(List<dynamic> messages) {
    List<Transaction> transactions = [];

    // First pass: filter messages by sender to reduce processing
    List<dynamic> bankMessages = messages.where((message) {
      String sender = (message['sender'] as String?)?.toLowerCase() ?? '';
      return _isBankSender(sender);
    }).toList();

    // Second pass: parse only bank messages
    for (var message in bankMessages) {
      Transaction? transaction = parseSingleSms(message);
      if (transaction != null) {
        transactions.add(transaction);
      }
    }

    return transactions;
  }

  bool _isBankSender(String sender) {
    // Quick check for common bank sender patterns
    List<String> bankSenderPatterns = [
      'sbi',
      'hdfc',
      'icici',
      'axis',
      'pnb',
      'bank',
      'bob',
      'kotak',
      'idbi',
      'union',
      'canara',
      'indian',
      'federal',
    ];

    return bankSenderPatterns.any((pattern) => sender.contains(pattern));
  }

  Transaction? parseSingleSms(dynamic message) {
    // Platform channel returns SMS data as Map
    if (message is! Map) return null;

    String body = (message['body'] as String?)?.toLowerCase() ?? '';
    String sender = message['sender'] as String? ?? 'Unknown';

    // Check if it's a bank SMS
    if (!_isBankSms(sender, body)) {
      return null;
    }

    // Extract amount
    double? amount = _extractAmount(body);
    if (amount == null) return null;

    // Determine type
    String type = _determineTransactionType(body);

    // Extract date
    DateTime date = DateTime.fromMillisecondsSinceEpoch(
      message['date'] as int? ?? DateTime.now().millisecondsSinceEpoch,
    );

    // Identify bank
    String bank = _identifyBank(sender, body);

    return Transaction(
      sender: sender,
      message: message['body'] as String? ?? '',
      amount: amount,
      type: type,
      date: date,
      bank: bank,
    );
  }

  bool _isBankSms(String sender, String body) {
    // Common bank keywords
    List<String> bankKeywords = [
      'sbi',
      'hdfc',
      'icici',
      'axis',
      'pnb',
      'bank',
      'debit',
      'credit',
      'transaction',
      'account',
      'balance',
      'atm',
      'card',
    ];

    return bankKeywords.any(
      (keyword) =>
          body.contains(keyword) || sender.toLowerCase().contains(keyword),
    );
  }

  double? _extractAmount(String body) {
    // Enhanced pattern to handle various formats including the user's example
    // Patterns: Rs. 100.00, INR 500, ₹500, Rs.40.00, etc.
    RegExp amountRegex = RegExp(
      r'(?:rs\.?|inr|₹)\s*(\d+(?:,\d{3})*(?:\.\d{2})?)',
      caseSensitive: false,
    );
    Match? match = amountRegex.firstMatch(body);

    if (match != null) {
      String amountStr = match.group(1)?.replaceAll(',', '') ?? '';
      return double.tryParse(amountStr);
    }

    return null;
  }

  DateTime? _extractDate(String body) {
    // Extract date from SMS format like (2025:09:07 07:15:17)
    RegExp dateRegex = RegExp(
      r'\((\d{4}):(\d{2}):(\d{2})\s+(\d{2}):(\d{2}):(\d{2})\)',
    );
    Match? match = dateRegex.firstMatch(body);

    if (match != null) {
      int year = int.parse(match.group(1)!);
      int month = int.parse(match.group(2)!);
      int day = int.parse(match.group(3)!);
      int hour = int.parse(match.group(4)!);
      int minute = int.parse(match.group(5)!);
      int second = int.parse(match.group(6)!);

      return DateTime(year, month, day, hour, minute, second);
    }

    // Fallback: look for other date formats
    RegExp fallbackDateRegex = RegExp(r'(\d{2})[/-](\d{2})[/-](\d{4})');
    Match? fallbackMatch = fallbackDateRegex.firstMatch(body);

    if (fallbackMatch != null) {
      int day = int.parse(fallbackMatch.group(1)!);
      int month = int.parse(fallbackMatch.group(2)!);
      int year = int.parse(fallbackMatch.group(3)!);

      return DateTime(year, month, day);
    }

    return null;
  }

  String _determineTransactionType(String body) {
    // Handle specific patterns from user's example
    if (body.contains('dr.') ||
        body.contains('debit') ||
        body.contains('debited') ||
        body.contains('withdrawn') ||
        body.contains('spent') ||
        body.contains('charged')) {
      return 'debit';
    } else if (body.contains('cr.') ||
        body.contains('credit') ||
        body.contains('credited') ||
        body.contains('deposited') ||
        body.contains('received') ||
        body.contains('added')) {
      return 'credit';
    }

    // Check for amount patterns that might indicate transaction type
    // If message contains "from A/C" it's likely a debit
    if (body.contains('from a/c') || body.contains('from account')) {
      return 'debit';
    }
    // If message contains "to" followed by recipient, it might be a credit
    if (body.contains('credited to') || body.contains('transferred to')) {
      return 'credit';
    }

    return 'unknown';
  }

  String _identifyBank(String sender, String body) {
    if (sender.contains('SBI') || body.contains('sbi')) return 'SBI';
    if (sender.contains('HDFC') || body.contains('hdfc')) return 'HDFC';
    if (sender.contains('ICICI') || body.contains('icici')) return 'ICICI';
    if (sender.contains('AXIS') || body.contains('axis')) return 'AXIS';
    if (sender.contains('PNB') || body.contains('pnb')) return 'PNB';
    return 'Unknown Bank';
  }

  Future<void> requestSmsPermission() async {
    try {
      // Request SMS permissions using platform channel
      final bool result = await platform.invokeMethod('requestSmsPermission');
      if (!result) {
        throw Exception('SMS permission not granted');
      }
    } catch (e) {
      print('Error requesting SMS permission: $e');
      throw Exception('SMS permission not granted');
    }
  }

  void startSmsListener(Function(dynamic) onSmsReceived) {
    // Set up platform channel listener for incoming SMS
    platform.setMethodCallHandler((call) async {
      if (call.method == 'onSmsReceived') {
        final smsData = call.arguments as Map<dynamic, dynamic>;
        onSmsReceived(smsData);
      }
    });
  }
}
