import '../../../core/database/database_client.dart';
import '../../domain/visit.dart';
import '../mappers/visit_mapper.dart';

class SqliteVisitRepository implements VisitRepository {
  SqliteVisitRepository(this.client);
  final DatabaseClient client;

  @override
  Future<void> save(Visit visit) async =>
      client.database.insert('visits', visit.toRow());

  @override
  Future<List<Visit>> between(DateTime start, DateTime end) async =>
      (await client.database.query(
        'visits',
        where: 'created_at >= ? AND created_at < ?',
        whereArgs: [
          start.toUtc().millisecondsSinceEpoch,
          end.toUtc().millisecondsSinceEpoch,
        ],
        orderBy: 'created_at DESC',
      )).map((row) => row.toVisit()).toList();

  @override
  Future<List<Visit>> pending() async => (await client.database.query(
    'visits',
    where: 'synced = 0',
    orderBy: 'created_at ASC',
  )).map((row) => row.toVisit()).toList();

  @override
  Future<void> markSynced(String id) async {
    await client.database.update(
      'visits',
      {'synced': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
