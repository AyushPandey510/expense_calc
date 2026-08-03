import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/transaction.dart' as transaction_model;

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);
  static Database? _database;
  static Future<void>? _dbInitFuture;

  factory DatabaseService() => _instance;

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _dbInitFuture ??= _initDatabase().then((db) => _database = db);
    await _dbInitFuture;
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'transactions.db');
    return await openDatabase(
      path,
      version: 6,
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
        bank TEXT NOT NULL,
        label TEXT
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
    // Dedup by SMS identity (sender + full message text) rather than by
    // amount/date, so two genuine transactions that happen to share the same
    // amount, sender, type and day are not wrongly dropped.
    await db.execute(
      'CREATE UNIQUE INDEX idx_transactions_dedup ON transactions(sender, message)',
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
    if (oldVersion < 3) {
      try {
        await db.execute('ALTER TABLE transactions ADD COLUMN label TEXT');
      } catch (_) {
        // column may already exist if onCreate created it at v3
      }
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_transactions_label ON transactions(label)',
      );
    }
    if (oldVersion < 4) {
      // Switch dedup from (sender, amount, date, type) to (sender, message)
      // so messages that only differ in amount/date are still unique.
      // Existing rows may already violate the new key (duplicate SMS), so
      // drop all but the most recently inserted row per (sender, message)
      // before building the index.
      await db.execute('DROP INDEX IF EXISTS idx_transactions_dedup');
      await db.execute('''
        DELETE FROM transactions
        WHERE id NOT IN (
          SELECT MAX(id) FROM transactions GROUP BY sender, message
        )
      ''');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_dedup ON transactions(sender, message)',
      );
    }
    if (oldVersion < 5) {
      // v5 temporarily added a deleted_sms tombstone table; v6 removes it
      // since deletes are meant to be reversible by re-syncing.
      await db.execute('CREATE TABLE IF NOT EXISTS deleted_sms('
          'sender TEXT NOT NULL, message TEXT NOT NULL, '
          'PRIMARY KEY (sender, message))');
    }
    if (oldVersion < 6) {
      await db.execute('DROP TABLE IF EXISTS deleted_sms');
    }
  }

  Future<int> insertTransaction(
    transaction_model.Transaction transaction,
  ) async {
    Database db = await database;
    final id = await db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    changeNotifier.value++;
    return id;
  }

  Future<void> insertTransactions(
    List<transaction_model.Transaction> transactions,
  ) async {
    if (transactions.isEmpty) return;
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
    changeNotifier.value++;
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

  Future<Map<String, double>> getSpendingByLabel(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    List<Map<String, dynamic>> result = await db.rawQuery(
      '''
      SELECT label, SUM(ABS(amount)) as total
      FROM transactions
      WHERE label IS NOT NULL AND label != '' AND date BETWEEN ? AND ?
      GROUP BY label
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    Map<String, double> spendingByLabel = {};
    for (var row in result) {
      final label = row['label'] as String? ?? 'Unknown';
      final total = (row['total'] as num?)?.toDouble() ?? 0.0;
      spendingByLabel[label] = total;
    }
    return spendingByLabel;
  }

  Future<Map<String, Map<String, dynamic>>> getLabelStats(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    List<Map<String, dynamic>> result = await db.rawQuery(
      '''
      SELECT label, COUNT(*) as count, SUM(ABS(amount)) as total, AVG(ABS(amount)) as average
      FROM transactions
      WHERE label IS NOT NULL AND label != '' AND date BETWEEN ? AND ?
      GROUP BY label
      ORDER BY total DESC
    ''',
      [start.toIso8601String(), end.toIso8601String()],
    );

    Map<String, Map<String, dynamic>> stats = {};
    for (var row in result) {
      final label = row['label'] as String;
      stats[label] = {
        'count': row['count'] as int,
        'total': (row['total'] as num).toDouble(),
        'average': (row['average'] as num).toDouble(),
      };
    }
    return stats;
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

  Future<void> updateTransactionLabel(int id, String? label) async {
    Database db = await database;
    await db.update(
      'transactions',
      {'label': label},
      where: 'id = ?',
      whereArgs: [id],
    );
    changeNotifier.value++;
  }

  Future<List<String>> getDistinctLabels() async {
    Database db = await database;
    final result = await db.rawQuery(
      'SELECT DISTINCT label FROM transactions WHERE label IS NOT NULL AND label != "" AND label != "null" ORDER BY label',
    );
    return result.map((r) => r['label'] as String).toList();
  }

  Future<void> deleteAllTransactions() async {
    Database db = await database;
    await db.delete('transactions');
    changeNotifier.value++;
  }

  Future<int> deleteTransaction(int id) async {
    Database db = await database;
    final rowsDeleted =
        await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
    changeNotifier.value++;
    return rowsDeleted;
  }

  Future<int> deleteTransactionsByDateRange(
    DateTime start,
    DateTime end,
  ) async {
    Database db = await database;
    final rowsDeleted = await db.delete(
      'transactions',
      where: 'date BETWEEN ? AND ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
    );
    changeNotifier.value++;
    return rowsDeleted;
  }
}
