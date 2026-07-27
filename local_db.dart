import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/order.dart';

class LocalDb {
  static Database? _db;

  static Future<Database> get instance async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    _db = await openDatabase(
      join(dbPath, 'orders.db'),
      version: 1,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE orders(
          id TEXT PRIMARY KEY,
          customerName TEXT,
          amount REAL,
          status TEXT,
          createdAt TEXT,
          updatedAt TEXT,
          localVersion INTEGER,
          serverVersion INTEGER,
          syncStatus TEXT
        )
      '''),
    );
    return _db!;
  }

  static Future<void> upsert(Order order) async {
    final db = await instance;
    await db.insert('orders', order.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<List<Order>> all() async {
    final db = await instance;
    final rows = await db.query('orders', orderBy: 'updatedAt DESC');
    return rows.map(Order.fromMap).toList();
  }

  static Future<List<Order>> pending() async {
    final db = await instance;
    final rows = await db.query(
      'orders',
      where: 'syncStatus != ?',
      whereArgs: [SyncStatus.synced.name],
    );
    return rows.map(Order.fromMap).toList();
  }
}
