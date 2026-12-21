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
  Future<void> update(Visit visit) async {
    final count = await client.database.update(
      'visits',
      {...visit.toRow(), 'synced': 0},
      where: 'id = ?',
      whereArgs: [visit.id],
    );
    if (count != 1) throw StateError('Visit no longer exists');
  }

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
  Future<List<String>> shopNames() async => (await client.database.rawQuery(
    'SELECT shop FROM visits GROUP BY shop ORDER BY MAX(created_at) DESC',
  )).map((row) => row['shop'] as String).toList();

  @override
  Future<void> markSynced(Visit visit) async {
    await client.database.update(
      'visits',
      {'synced': 1},
      where:
          'id = ? AND shop = ? AND outcome = ? AND note = ? AND created_at = ?',
      whereArgs: [
        visit.id,
        visit.shop,
        visit.outcome,
        visit.note,
        visit.createdAt.toUtc().millisecondsSinceEpoch,
      ],
    );
  }
}
