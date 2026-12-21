import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class DatabaseClient {
  DatabaseClient(this.database);
  final Database database;

  static Future<DatabaseClient> open() async {
    final database = await openDatabase(
      path.join(await getDatabasesPath(), 'visitlog.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE visits (id TEXT PRIMARY KEY, shop TEXT NOT NULL, outcome TEXT NOT NULL, note TEXT NOT NULL, created_at INTEGER NOT NULL, synced INTEGER NOT NULL DEFAULT 0)',
        );
        await db.execute(
          'CREATE TABLE simulated_remote_visits (id TEXT PRIMARY KEY, shop TEXT NOT NULL, outcome TEXT NOT NULL, note TEXT NOT NULL, created_at INTEGER NOT NULL)',
        );
      },
    );
    return DatabaseClient(database);
  }
}
