import 'package:sqflite/sqflite.dart';

import '../../../core/database/database_client.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_routes.dart';

class LocalApiClient implements ApiClient {
  LocalApiClient(this.client);
  final DatabaseClient client;
  bool fail = false;

  @override
  Future<void> post(String route, Map<String, Object> body) async {
    if (route != ApiRoutes.visits) {
      throw ArgumentError.value(route, 'route', 'Unknown demo route');
    }
    if (fail) throw Exception('Simulated sync failure');
    await client.database.insert(
      'simulated_remote_visits',
      body,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
