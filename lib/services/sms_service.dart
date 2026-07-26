import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/transaction.dart';

class SmsService {
  static const platform = MethodChannel('com.example.expense_calc/sms');

  Future<List<Transaction>> getAllSms({int days = 90}) async {
    try {
      final List<dynamic> result = await platform.invokeMethod('getRecentSms', {
        'days': days,
      });
      debugPrint('SmsService: Received ${result.length} raw SMS from platform (last $days days)');
      return parseBankSms(result);
    } catch (e) {
      debugPrint('Error reading SMS: $e');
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

    for (var message in messages) {
      Transaction? transaction = parseSingleSms(message);
      if (transaction != null) {
        transactions.add(transaction);
      }
    }

    debugPrint(
      'SmsService: Parsed ${transactions.length} transactions from ${messages.length} SMS',
    );
    return transactions;
  }

  Transaction? parseSingleSms(dynamic message) {
    if (message is! Map) return null;

    String body = (message['body'] as String?)?.toLowerCase() ?? '';
    String sender = message['sender'] as String? ?? 'Unknown';
    String senderLower = sender.toLowerCase();

    if (!_isBankSms(senderLower, body)) {
      return null;
    }

    double? amount = _extractAmount(body);
    if (amount == null) {
      debugPrint('SmsService: Skipped SMS (no amount) from "$sender": ${body.substring(0, body.length > 80 ? 80 : body.length)}');
      return null;
    }

    String type = _determineTransactionType(body);
    if (type == 'unknown') {
      debugPrint('SmsService: Skipped SMS (unknown type) from "$sender": ${body.substring(0, body.length > 80 ? 80 : body.length)}');
      return null;
    }

    DateTime date = DateTime.fromMillisecondsSinceEpoch(
      message['date'] as int? ?? DateTime.now().millisecondsSinceEpoch,
    );

    String bank = _identifyBank(senderLower, body);

    debugPrint('SmsService: Parsed transaction - $bank $type ₹$amount from "$sender"');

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
    List<String> senderBankPatterns = [
      'sbi', 'hdfc', 'icici', 'axis', 'pnb', 'bank', 'bob', 'kotak',
      'idbi', 'union', 'canara', 'indian', 'federal', 'paytm', 'yono',
      'csp', 'imps', 'neft', 'upi', 'bhim',
    ];

    bool senderMatch = senderBankPatterns.any(
      (pattern) => sender.contains(pattern),
    );

    List<String> bodyKeywords = [
      'debit', 'credit', 'credited', 'debited', 'transaction',
      'account', 'a/c', 'a/c.', 'avl bal', 'available balance',
      'atm', 'upi', 'neft', 'imps', 'rtgs',
    ];

    bool bodyMatch = bodyKeywords.any(
      (keyword) => body.contains(keyword),
    );

    return senderMatch || bodyMatch;
  }

  double? _extractAmount(String body) {
    RegExp amountRegex = RegExp(
      r'(?:rs\.?|inr|₹|amt\.?|amount[:\s]*)\s*(\d+(?:,\d{2,3})*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    Match? match = amountRegex.firstMatch(body);

    if (match != null) {
      String amountStr = match.group(1)?.replaceAll(',', '') ?? '';
      double? amount = double.tryParse(amountStr);
      if (amount != null && amount > 0) return amount;
    }

    RegExp debitRegex = RegExp(
      r'(?:dr\.?|debited)\s*(?:of\s*)?(?:rs\.?|inr|₹)?\s*(\d+(?:,\d{2,3})*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    Match? debitMatch = debitRegex.firstMatch(body);
    if (debitMatch != null) {
      String amountStr = debitMatch.group(1)?.replaceAll(',', '') ?? '';
      double? amount = double.tryParse(amountStr);
      if (amount != null && amount > 0) return amount;
    }

    return null;
  }

  String _determineTransactionType(String body) {
    List<String> debitPatterns = [
      'dr.', 'debit', 'debited', 'withdrawn', 'spent', 'charged',
      'sent', 'paid', 'transferred', 'payment', 'purchase',
    ];

    List<String> creditPatterns = [
      'cr.', 'credit', 'credited', 'deposited', 'received', 'added',
      'refund', 'cashback',
    ];

    for (var pattern in debitPatterns) {
      if (body.contains(pattern)) return 'debit';
    }
    for (var pattern in creditPatterns) {
      if (body.contains(pattern)) return 'credit';
    }

    if (body.contains('from a/c') || body.contains('from account') ||
        body.contains('from acct')) {
      return 'debit';
    }
    if (body.contains('to a/c') || body.contains('to account') ||
        body.contains('to acct')) {
      return 'credit';
    }

    return 'unknown';
  }

  String _identifyBank(String senderLower, String body) {
    // Prioritize sender address - it's the bank that sent the SMS (your bank)
    if (senderLower.contains('sbi')) return 'SBI';
    if (senderLower.contains('hdfc')) return 'HDFC';
    if (senderLower.contains('icici')) return 'ICICI';
    if (senderLower.contains('axis')) return 'AXIS';
    if (senderLower.contains('pnb')) return 'PNB';
    if (senderLower.contains('bob')) return 'BOB';
    if (senderLower.contains('kotak') || senderLower.contains('kmb')) return 'KOTAK';
    if (senderLower.contains('idbi')) return 'IDBI';
    if (senderLower.contains('union')) return 'UNION BANK';
    if (senderLower.contains('canara')) return 'CANARA';
    if (senderLower.contains('federal')) return 'FEDERAL';
    if (senderLower.contains('indian')) return 'INDIAN BANK';
    if (senderLower.contains('paytm')) return 'PAYTM';
    if (senderLower.contains('yono')) return 'SBI';

    // Fallback to message body only if sender doesn't match any known bank
    String bodyLower = body.toLowerCase();
    if (bodyLower.contains('sbi') || bodyLower.contains('yono')) return 'SBI';
    if (bodyLower.contains('hdfc')) return 'HDFC';
    if (bodyLower.contains('icici')) return 'ICICI';
    if (bodyLower.contains('axis')) return 'AXIS';
    if (bodyLower.contains('pnb')) return 'PNB';
    if (bodyLower.contains('bob')) return 'BOB';
    if (bodyLower.contains('kotak')) return 'KOTAK';
    if (bodyLower.contains('idbi')) return 'IDBI';
    if (bodyLower.contains('union')) return 'UNION BANK';
    if (bodyLower.contains('canara')) return 'CANARA';
    if (bodyLower.contains('federal')) return 'FEDERAL';
    if (bodyLower.contains('indian bank')) return 'INDIAN BANK';
    if (bodyLower.contains('paytm')) return 'PAYTM';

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
      debugPrint('Error requesting SMS permission: $e');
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
