import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:visitlog/core/database/database_client.dart';
import 'package:visitlog/visits/data/repositories/sqlite_visit_repository.dart';
import 'package:visitlog/visits/data/services/local_api_client.dart';
import 'package:visitlog/visits/domain/visit.dart';

void main() {
  setUp(() async {
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.deleteDatabase(
      path.join(await getDatabasesPath(), 'visitlog.db'),
    );
  });

  test('a day runs from midnight to midnight and survives reopening', () async {
    Visit at(String id, DateTime time) =>
        Visit(id: id, shop: id, outcome: 'Visited', note: '', createdAt: time);
    final start = DateTime(2026, 12, 22);
    final end = DateTime(2026, 12, 23);
    const tick = Duration(milliseconds: 1);
    var client = await DatabaseClient.open();
    addTearDown(() => client.database.close());
    var repository = SqliteVisitRepository(client);
    await repository.save(at('before', start.subtract(tick)));
    await repository.save(at('first', start));
    await repository.save(at('last', end.subtract(tick)));
    await repository.save(at('next day', end));

    await client.database.close();
    client = await DatabaseClient.open();
    repository = SqliteVisitRepository(client);

    final day = await repository.between(start, end);
    expect(day.map((visit) => visit.id), ['last', 'first']);
    expect(await repository.pending(), hasLength(4));
  });

  test('sending an edited visit again replaces the demo copy', () async {
    final client = await DatabaseClient.open();
    addTearDown(client.database.close);
    final gateway = LocalApiClient(client);
    for (final shop in ['Old shop', 'New shop']) {
      await gateway.send(
        Visit(
          id: 'one',
          shop: shop,
          outcome: 'Visited',
          note: '',
          createdAt: DateTime.utc(2026),
        ),
      );
    }
    final rows = await client.database.query('simulated_remote_visits');
    expect(rows.single['shop'], 'New shop');
    gateway.fail = true;
    await expectLater(
      gateway.send(
        Visit(
          id: 'two',
          shop: 'Shop',
          outcome: 'Visited',
          note: '',
          createdAt: DateTime.utc(2026),
        ),
      ),
      throwsException,
    );
  });

  test(
    'markSynced ignores a visit that was edited after it was sent',
    () async {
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
    },
  );
}
