class Transaction {
  final int? id;
  final String sender;
  final String message;
  final double amount;
  final String type;
  final DateTime date;
  final String bank;
  final String? label;

  Transaction({
    this.id,
    required this.sender,
    required this.message,
    required this.amount,
    required this.type,
    required this.date,
    required this.bank,
    this.label,
  });

  Transaction copyWith({
    int? id,
    String? sender,
    String? message,
    double? amount,
    String? type,
    DateTime? date,
    String? bank,
    String? label,
  }) {
    return Transaction(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      message: message ?? this.message,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      date: date ?? this.date,
      bank: bank ?? this.bank,
      label: label ?? this.label,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sender': sender,
      'message': message,
      'amount': amount,
      'type': type,
      'date': date.toIso8601String(),
      'bank': bank,
      'label': label,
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
      label: map['label'],
    );
  }

  @override
  String toString() {
    return 'Transaction(id: $id, sender: $sender, amount: $amount, type: $type, date: $date, bank: $bank, label: $label)';
  }
}
