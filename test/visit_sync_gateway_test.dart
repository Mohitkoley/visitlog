import 'package:flutter_test/flutter_test.dart';
import 'package:visitlog/core/network/api_client.dart';
import 'package:visitlog/core/network/api_routes.dart';
import 'package:visitlog/visits/data/services/visit_sync_gateway.dart';
import 'package:visitlog/visits/domain/visit.dart';

class RecordingApiClient implements ApiClient {
  String? route;
  Map<String, Object>? body;
  @override
  Future<void> post(String route, Map<String, Object> body) async {
    this.route = route;
    this.body = body;
  }
}

void main() {
  test('sends the visit to the configured route with its stable ID', () async {
    final client = RecordingApiClient();
    final visit = Visit(
      id: 'visit-1',
      shop: 'Shop',
      outcome: 'Visited',
      note: '',
      createdAt: DateTime.utc(2026),
    );
    await VisitSyncGateway(client).send(visit);
    expect(client.route, ApiRoutes.visits);
    expect(client.body?['id'], 'visit-1');
    expect(client.body?['shop'], 'Shop');
  });
}
