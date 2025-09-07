class Transaction {
  final int? id;
  final String sender;
  final String message;
  final double amount;
  final String type; // 'credit' or 'debit'
  final DateTime date;
  final String bank;

  Transaction({
    this.id,
    required this.sender,
    required this.message,
    required this.amount,
    required this.type,
    required this.date,
    required this.bank,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sender': sender,
      'message': message,
      'amount': amount,
      'type': type,
      'date': date.toIso8601String(),
      'bank': bank,
    };
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['id'],
      sender: map['sender'],
      message: map['message'],
      amount: map['amount'],
      type: map['type'],
      date: DateTime.parse(map['date']),
      bank: map['bank'],
    );
  }

  @override
  String toString() {
    return 'Transaction(id: $id, sender: $sender, amount: $amount, type: $type, date: $date, bank: $bank)';
  }
}
