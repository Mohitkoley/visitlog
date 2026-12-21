import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:visitlog/core/database/database_client.dart';
import 'package:visitlog/visits/data/repositories/sqlite_visit_repository.dart';
import 'package:visitlog/visits/domain/visit.dart';

void main() {
  test('markSynced ignores a visit that was edited after it was sent', () async {
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.deleteDatabase(
      path.join(await getDatabasesPath(), 'visitlog.db'),
    );
    final client = await DatabaseClient.open();
    addTearDown(client.database.close);
    final repository = SqliteVisitRepository(client);
    final sent = Visit(
      id: 'one',
      shop: 'Old shop',
      outcome: 'Visited',
      note: '',
      createdAt: DateTime.utc(2026, 12, 22, 9, 30),
    );
    final edited = Visit(
      id: sent.id,
      shop: 'New shop',
      outcome: sent.outcome,
      note: sent.note,
      createdAt: sent.createdAt,
    );
    await repository.save(sent);
    await repository.update(edited);

    await repository.markSynced(sent);
    expect((await repository.pending()).single.shop, 'New shop');

    await repository.markSynced(edited);
    expect(await repository.pending(), isEmpty);
  });
}
