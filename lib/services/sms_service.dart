import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/transaction.dart';

/// Parses raw SMS into bank [Transaction]s.
///
/// Filtering pipeline (each stage must pass in order):
///   1. Sender/body looks like a bank                   -> _isBankSms
///   2. Reject promotional / marketing phrasing         -> _isPromotional
///   3. Reject telecom/OTP/registration payloads        -> _isNonBankingNotification
///   4. Reject failed or pending transactions           -> _isFailedOrPending
///   5. Require genuine transaction evidence            -> _hasTransactionEvidence
///   6. Extract amount (ignoring promos & balances)     -> _extractAmount
///   7. Determine debit/credit direction strictly       -> _determineTransactionType
///
/// A message only becomes a Transaction if it survives all stages.
class SmsService {
  static const platform = MethodChannel('com.example.expense_calc/sms');

  Future<List<Transaction>> getAllSms({int days = 90, int? limit}) async {
    try {
      final List<dynamic> result = await platform.invokeMethod('getRecentSms', {
        'days': days,
        'limit': limit,
      });
      debugPrint('SmsService: Received ${result.length} raw SMS from platform (last $days days)');
      return parseBankSms(result);
    } catch (e) {
      debugPrint('Error reading SMS: $e');
      return []; // Return empty list on failure — no dummy data
    }
  }

  List<Transaction> parseBankSms(List<dynamic> messages) {
    List<Transaction> transactions = [];
    int skippedPromo = 0;
    int skippedFailedTxn = 0;
    int skippedNoEvidence = 0;
    int skippedNoAmount = 0;
    int skippedUnknownType = 0;

    for (var message in messages) {
      final _ParseResult result = _parseSingleSmsVerbose(message);
      switch (result.reason) {
        case _SkipReason.none:
          if (result.transaction != null) transactions.add(result.transaction!);
          break;
        case _SkipReason.notBank:
          break; // Unrelated SMS volume
        case _SkipReason.promotional:
          skippedPromo++;
          break;
        case _SkipReason.failedTxn:
          skippedFailedTxn++;
          break;
        case _SkipReason.noEvidence:
          skippedNoEvidence++;
          break;
        case _SkipReason.noAmount:
          skippedNoAmount++;
          break;
        case _SkipReason.unknownType:
          skippedUnknownType++;
          break;
      }
    }

    debugPrint(
      'SmsService: Parsed ${transactions.length} transactions from ${messages.length} SMS '
      '(skipped: $skippedPromo promo, $skippedFailedTxn failed/pending, '
      '$skippedNoEvidence no-evidence, $skippedNoAmount no-amount, '
      '$skippedUnknownType unknown-type)',
    );
    return transactions;
  }

  /// Public single-message API — kept for backward compatibility.
  Transaction? parseSingleSms(dynamic message) {
    return _parseSingleSmsVerbose(message).transaction;
  }

  _ParseResult _parseSingleSmsVerbose(dynamic message) {
    if (message is! Map) return _ParseResult.skip(_SkipReason.notBank);

    String rawBody = message['body'] as String? ?? '';
    String body = rawBody.toLowerCase();
    String sender = message['sender'] as String? ?? 'Unknown';
    String senderLower = sender.toLowerCase();

    if (!_isBankSms(senderLower, body)) {
      return _ParseResult.skip(_SkipReason.notBank);
    }

    if (_isPromotional(body)) {
      debugPrint('SmsService: Skipped PROMO from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.promotional);
    }

    if (_isNonBankingNotification(body)) {
      debugPrint('SmsService: Skipped NON-BANK from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.notBank);
    }

    if (_isFailedOrPending(body)) {
      debugPrint('SmsService: Skipped FAILED/PENDING txn from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.failedTxn);
    }

    if (!_hasTransactionEvidence(body)) {
      debugPrint('SmsService: Skipped (no evidence) from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.noEvidence);
    }

    double? amount = _extractAmount(body);
    if (amount == null) {
      debugPrint('SmsService: Skipped (no amount) from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.noAmount);
    }

    String type = _determineTransactionType(body);
    if (type == 'unknown') {
      debugPrint('SmsService: Skipped (unknown debit/credit) from "$sender": ${_preview(rawBody)}');
      return _ParseResult.skip(_SkipReason.unknownType);
    }

    // Extract real date from body, falling back to message arrival timestamp
    int fallbackMillis = message['date'] as int? ?? DateTime.now().millisecondsSinceEpoch;
    DateTime date = _extractDate(body, fallbackMillis);
    
    String bank = _identifyBank(senderLower, body);

    debugPrint('SmsService: Parsed transaction - $bank $type ₹$amount from "$sender"');

    return _ParseResult.ok(
      Transaction(
        sender: sender,
        message: rawBody,
        amount: amount,
        type: type,
        date: date,
        bank: bank,
      ),
    );
  }

  String _preview(String body) =>
      body.substring(0, body.length > 80 ? 80 : body.length).replaceAll('\n', ' ');

  // ---------------------------------------------------------------------
  // Stage 1: Check if sender/body looks like a bank
  // ---------------------------------------------------------------------
  bool _isBankSms(String sender, String body) {
    const senderBankPatterns = [
      'sbi', 'hdfc', 'icici', 'axis', 'pnb', 'bank', 'bob', 'kotak',
      'idbi', 'union', 'canara', 'indian', 'federal', 'paytm', 'yono',
      'csp', 'imps', 'neft', 'upi', 'bhim',
    ];

    bool senderMatch = senderBankPatterns.any((pattern) => sender.contains(pattern));

    const bodyKeywords = [
      'debit', 'credit', 'credited', 'debited', 'transaction',
      'account', 'a/c', 'a/c.', 'avl bal', 'available balance',
      'atm', 'upi', 'neft', 'imps', 'rtgs',
    ];

    bool bodyMatch = bodyKeywords.any((keyword) => body.contains(keyword));

    return senderMatch || bodyMatch;
  }

  // ---------------------------------------------------------------------
  // Stage 2: Reject promotional / marketing SMS
  // ---------------------------------------------------------------------
  bool _isPromotional(String body) {
    const promoPhrases = [
      'cashback up to', 'up to rs', 'upto rs', 'get upto', 'get up to', 
      'reward point', 'lucky draw', 'gift card', 'bonus point',
      'apply now', 'click here', 'click on', 'click the link',
      'download the app', 'download now', 'install now', 'register now',
      'activate now', 'know more', 'visit nearest branch',
      'limited period', 'limited time', 'exclusive offer', 'flat off', 
      '% off', 'pre-approved', 'preapproved', 'pre approved',
      'do min', 'min. 3 transactions', 'minimum transactions',
      'earn upto', 'earn up to', 'congratulations',
      't&c', 't & c', 'terms and conditions', 'terms & conditions',
      'valid till', 'valid until', 'unsubscribe',
      'pre-qualified', 'instant loan', 'loan offer', 'credit limit increase',
      'insurance premium due', 'renew your policy',
    ];
    if (promoPhrases.any((k) => body.contains(k))) return true;

    // Word boundaries (\b) prevent false positives like "Wholesale"
    final promoRegex = RegExp(
      r'\b(sale|offer|discount|hurry|win|promo|voucher|coupon)\b',
      caseSensitive: false,
    );
    return promoRegex.hasMatch(body);
  }

  // ---------------------------------------------------------------------
  // Stage 3: Reject non-banking notifications
  // ---------------------------------------------------------------------
  bool _isNonBankingNotification(String body) {
    const nonTxnKeywords = [
      'recharge successful', 'recharge failed', 'plan name', 'jio number',
      'entitlement', 'रिचार्ज सफल', 'प्लान का नाम', 'validity extended',
      'data benefit', 'talktime balance', 'upi activated', 'upi registration', 
      'registration is initiated', 'registration initiated', 'you have linked', 
      "you've linked", 'linked your bank a/c to upi', 'mpin', 'set your upi pin',
      'never share otp', 'do not share otp', 'do not share your otp',
      'kyc', 'update your kyc', 'complete your kyc',
    ];
    if (nonTxnKeywords.any((k) => body.contains(k))) return true;

    // 'hdfcupi', 'sbiupi', 'okaxis', 'oksbi', 'okhdfcbank', 'okicici' are
    // UPI-handle suffixes (e.g. someone@oksbi). They only indicate a
    // non-transactional notification (activation/registration) when NOT
    // preceded by "@" — otherwise they're just part of a payer/payee's UPI
    // ID inside a genuine transaction message, and treating them as
    // non-banking was silently dropping real transactions.
    final okBankSuffix = RegExp(
      r'(?<!@)\b(hdfcupi|sbiupi|okaxis|oksbi|okhdfcbank|okicici)\b',
      caseSensitive: false,
    );
    return okBankSuffix.hasMatch(body);
  }

  // ---------------------------------------------------------------------
  // Stage 4: Reject failed or pending transactions
  // ---------------------------------------------------------------------
  bool _isFailedOrPending(String body) {
    const failureKeywords = [
      'failed', 'declined', 'unsuccessful', 'not processed',
      'transaction failed', 'payment failed', 'txn failed',
      'insufficient balance', 'insufficient funds', 'reversed',
      'refunded due to', 'is pending', 'txn pending', 'will be reversed',
    ];
    return failureKeywords.any((k) => body.contains(k));
  }

  // ---------------------------------------------------------------------
  // Stage 5: Require transaction evidence
  // ---------------------------------------------------------------------
  bool _hasTransactionEvidence(String body) {
    final accountPattern = RegExp(
      r'(a\/?c\.?|acct\.?|account)\s*(no\.?)?\s*[x\*]*\d{3,}',
      caseSensitive: false,
    );
    final balancePattern = RegExp(
      r'(avl\.?\s*bal|available\s*bal(ance)?|bal\s*:\s*rs)',
      caseSensitive: false,
    );
    final refPattern = RegExp(
      r'\b(ref|rrn|txn\s*id|txn\s*no|upi\s*ref|utr)[:\s#]*[a-z0-9]{4,}',
      caseSensitive: false,
    );

    return accountPattern.hasMatch(body) ||
        balancePattern.hasMatch(body) ||
        refPattern.hasMatch(body);
  }

  // ---------------------------------------------------------------------
  // Stage 6: Extract amount cleanly
  // ---------------------------------------------------------------------
  double? _extractAmount(String body) {
    // Strip promotional limits (e.g., "up to Rs 500")
    final badContext = RegExp(
      r'(up\s*to|upto|min\.?|minimum|flat)\s*(rs\.?|inr|₹)?\s*\d+(?:,\d{2,3})*(?:\.\d{1,2})?',
      caseSensitive: false,
    );
    
    // Strip available balances so they aren't parsed as transaction amounts
    final balanceContext = RegExp(
      r'(avl\.?\s*bal(ance)?|bal\s*:\s*(rs)?|available\s*balance)\s*(rs\.?|inr|₹|:)?\s*\d+(?:,\d{2,3})*(?:\.\d{1,2})?',
      caseSensitive: false,
    );
    
    String cleaned = body.replaceAll(badContext, ' ').replaceAll(balanceContext, ' ');

    // 1. General Amount pattern
    RegExp amountRegex = RegExp(
      r'(?:rs\.?|inr|₹|amt\.?|amount[:\s]*)\s*(\d+(?:,\d{2,3})*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    Match? match = amountRegex.firstMatch(cleaned);
    if (match != null) {
      String amountStr = match.group(1)?.replaceAll(',', '') ?? '';
      double? amount = double.tryParse(amountStr);
      if (amount != null && amount > 0) return amount;
    }

    // 2. Debit match fallback (e.g., "Debited 50.00")
    RegExp debitRegex = RegExp(
      r'(?:dr\.?|debited)\s*(?:of\s*)?(?:rs\.?|inr|₹)?\s*(\d+(?:,\d{2,3})*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    Match? debitMatch = debitRegex.firstMatch(cleaned);
    if (debitMatch != null) {
      String amountStr = debitMatch.group(1)?.replaceAll(',', '') ?? '';
      double? amount = double.tryParse(amountStr);
      if (amount != null && amount > 0) return amount;
    }

    // 3. Credit match fallback (e.g., "Credited 1000.00")
    RegExp creditRegex = RegExp(
      r'(?:cr\.?|credited|received)\s*(?:of\s*)?(?:rs\.?|inr|₹)?\s*(\d+(?:,\d{2,3})*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    Match? creditMatch = creditRegex.firstMatch(cleaned);
    if (creditMatch != null) {
      String amountStr = creditMatch.group(1)?.replaceAll(',', '') ?? '';
      double? amount = double.tryParse(amountStr);
      if (amount != null && amount > 0) return amount;
    }

    return null;
  }

  // ---------------------------------------------------------------------
  // Stage 7: Determine Debit vs Credit
  // ---------------------------------------------------------------------
  String _determineTransactionType(String body) {
    // Many real bank messages mention BOTH a debit-side and a credit-side
    // keyword in one message, e.g.:
    //   "Dr. from A/C X and Cr. to payee@upi"          (BOB transfer format)
    //   "A/c debited Rs.250 & credited to merchant"    (ICICI transfer format)
    // In both cases the "credited"/"cr." refers to the *recipient*, not the
    // account holder — but a simple "check credit keywords first" approach
    // would misclassify these as credits.
    //
    // Bank SMS conventionally state the account holder's own action first
    // and describe the counterparty/recipient second, so when both signals
    // are present we trust whichever one appears earliest in the message
    // rather than always favoring credit.
    final creditMatch =
        RegExp(r'\b(cr\.?|credited|deposited|received|refund)\b', caseSensitive: false)
            .firstMatch(body);
    final debitMatch =
        RegExp(r'\b(dr\.?|debited|withdrawn|charged)\b', caseSensitive: false)
            .firstMatch(body);

    if (creditMatch != null && debitMatch != null) {
      return creditMatch.start < debitMatch.start ? 'credit' : 'debit';
    }
    if (creditMatch != null) return 'credit';
    if (debitMatch != null) return 'debit';

    // Clear account directionality
    if (body.contains('from a/c') || body.contains('from account') || body.contains('from acct')) {
      return 'debit';
    }
    if (body.contains('to a/c') || body.contains('to account') || body.contains('to acct')) {
      return 'credit';
    }

    // Canara-style transfer format
    final upiTxnToPayee = RegExp(
      r'upi\s*txn.*thru\s*a\/?c.*\bto\b\s+[a-z]',
      caseSensitive: false,
      dotAll: true,
    );
    if (upiTxnToPayee.hasMatch(body)) {
      return 'debit';
    }

    // Contextual/weak fallback verbs
    if (RegExp(r'\b(spent|paid|sent|payment|purchase)\b').hasMatch(body)) {
      return 'debit';
    }
    if (RegExp(r'\b(added|cashback)\b').hasMatch(body)) {
      return 'credit';
    }

    return 'unknown';
  }

  // ---------------------------------------------------------------------
  // Stage 8: Extract Date from body
  // ---------------------------------------------------------------------
  DateTime _extractDate(String body, int fallbackMillis) {
    // Standard DD/MM/YYYY or DD-MM-YY formats
    final dateRegex = RegExp(r'\b(\d{2})[-/.](\d{2})[-/.](\d{2,4})\b');
    final match = dateRegex.firstMatch(body);
    
    if (match != null) {
      try {
        int day = int.parse(match.group(1)!);
        int month = int.parse(match.group(2)!);
        int year = int.parse(match.group(3)!);
        
        if (year < 100) year += 2000;
        if (month <= 12 && day <= 31) {
          return DateTime(year, month, day);
        }
      } catch (_) {}
    }
    
    // Reversed YYYY:MM:DD format (BOB style)
    final dateRegexRev = RegExp(r'\b(\d{4})[-:/](\d{2})[-:/](\d{2})\b');
    final matchRev = dateRegexRev.firstMatch(body);
    if (matchRev != null) {
       try {
          int year = int.parse(matchRev.group(1)!);
          int month = int.parse(matchRev.group(2)!);
          int day = int.parse(matchRev.group(3)!);
          if (month <= 12 && day <= 31) {
            return DateTime(year, month, day);
          }
       } catch (_) {}
    }
    
    return DateTime.fromMillisecondsSinceEpoch(fallbackMillis);
  }

  // ---------------------------------------------------------------------
  // Helper: Identify Bank
  // ---------------------------------------------------------------------
  String _identifyBank(String senderLower, String body) {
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

  /// Outcome of trying to obtain SMS read permission.
  Future<SmsPermissionStatus> ensureSmsPermission() async {
    if (await hasSmsPermission()) return SmsPermissionStatus.granted;
    final granted = await requestSmsPermission();
    if (granted) return SmsPermissionStatus.granted;
    if (await isSmsPermissionPermanentlyDenied()) {
      return SmsPermissionStatus.deniedPermanently;
    }
    return SmsPermissionStatus.denied;
  }

  /// Prompts the user for SMS read permission. Returns whether it was
  /// granted; never throws on a denial.
  Future<bool> requestSmsPermission() async {
    try {
      final bool result = await platform.invokeMethod('requestSmsPermission');
      return result;
    } catch (e) {
      debugPrint('Error requesting SMS permission: $e');
      return false;
    }
  }

  /// True when the user has denied SMS access and Android will no longer
  /// show the permission dialog (so the user must enable it in Settings).
  Future<bool> isSmsPermissionPermanentlyDenied() async {
    try {
      final bool result =
          await platform.invokeMethod('isSmsPermissionPermanentlyDenied');
      return result;
    } catch (e) {
      debugPrint('Error checking SMS permission state: $e');
      return false;
    }
  }

  /// Opens this app's page in the system Settings so the user can grant SMS
  /// access manually.
  Future<void> openAppSettings() async {
    try {
      await platform.invokeMethod('openAppSettings');
    } catch (e) {
      debugPrint('Error opening app settings: $e');
    }
  }

  /// Returns true when the app already holds SMS read permission.
  Future<bool> hasSmsPermission() async {
    try {
      return await platform.invokeMethod('hasSmsPermission') as bool? ?? false;
    } catch (e) {
      debugPrint('Error checking SMS permission: $e');
      return false;
    }
  }
}

/// Outcome of trying to obtain SMS read permission.
enum SmsPermissionStatus { granted, denied, deniedPermanently }

enum _SkipReason { none, notBank, promotional, failedTxn, noEvidence, noAmount, unknownType }

class _ParseResult {
  final Transaction? transaction;
  final _SkipReason reason;

  _ParseResult.ok(this.transaction) : reason = _SkipReason.none;
  _ParseResult.skip(this.reason) : transaction = null;
}