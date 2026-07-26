import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/transaction.dart' as transaction_model;

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;

  factory DatabaseService() => _instance;

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'transactions.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT NOT NULL,
        message TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        bank TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_transactions_date ON transactions(date DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_type ON transactions(type)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_bank ON transactions(bank)',
    );
    await db.execute(
      'CREATE UNIQUE INDEX idx_transactions_dedup ON transactions(sender, amount, date, type)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions(date DESC)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_bank ON transactions(bank)',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_dedup ON transactions(sender, amount, date, type)',
      );
    }
  }

  Future<int> insertTransaction(
    transaction_model.Transaction transaction,
  ) async {
    Database db = await database;
    return await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> insertTransactions(
    List<transaction_model.Transaction> transactions,
  ) async {
    Database db = await database;
    final batch = db.batch();
    for (var transaction in transactions) {
      batch.insert(
        'transactions',
        transaction.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<transaction_model.Transaction>> getAllTransactions() async {
    Database db = await database;
    List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      orderBy: 'date DESC',
    );
    return List.generate(maps.length, (i) {
      return transaction_model.Transaction.fromMap(maps[i]);
    });
  }

  Future<List<transaction_model.Transaction>> getTransactionsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    List<Map<String, dynamic>> maps = await db.query(
      'transactions',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'date DESC',
    );
    return List.generate(maps.length, (i) {
      return transaction_model.Transaction.fromMap(maps[i]);
    });
  }

  Future<double> getTotalSpending(DateTime start, DateTime end) async {
    Database db = await database;
    List<Map<String, dynamic>> result = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0.0) as total
      FROM transactions
      WHERE type = 'debit' AND date BETWEEN ? AND ?
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    return (result.first['total'] as num?)?.toDouble() ?? 0.0;
  }

  Future<Map<String, double>> getSpendingByBank(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    List<Map<String, dynamic>> result = await db.rawQuery(
      '''
      SELECT bank, SUM(amount) as total
      FROM transactions
      WHERE type = 'debit' AND date BETWEEN ? AND ?
      GROUP BY bank
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    Map<String, double> spendingByBank = {};
    for (var row in result) {
      final bank = row['bank'] as String? ?? 'Unknown';
      final total = (row['total'] as num?)?.toDouble() ?? 0.0;
      spendingByBank[bank] = total;
    }
    return spendingByBank;
  }

  Future<void> deleteAllTransactions() async {
    Database db = await database;
    await db.delete('transactions');
  }

  Future<int> deleteTransaction(int id) async {
    Database db = await database;
    return await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> deleteTransactionsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    return await db.delete(
      'transactions',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
    );
  }
}
