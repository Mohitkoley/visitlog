import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_client.dart';
import '../../domain/visit.dart';
import '../mappers/visit_mapper.dart';

class LocalApiClient implements SyncGateway {
  LocalApiClient(this.client);
  final DatabaseClient client;
  bool fail = false;

  @override
  Future<void> send(Visit visit) async {
    if (fail) throw Exception('Simulated sync failure');
    await client.database.insert(
      'simulated_remote_visits',
      visit.toRow(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
