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
    return await openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transactions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sender TEXT,
        message TEXT,
        amount REAL,
        type TEXT,
        date TEXT,
        bank TEXT
      )
    ''');
  }

  Future<int> insertTransaction(
    transaction_model.Transaction transaction,
  ) async {
    Database db = await database;
    return await db.insert('transactions', transaction.toMap());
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
      SELECT SUM(amount) as total
      FROM transactions
      WHERE type = 'debit' AND date BETWEEN ? AND ?
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    return result.first['total'] ?? 0.0;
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
      spendingByBank[row['bank']] = row['total'];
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
