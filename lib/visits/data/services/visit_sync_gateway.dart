import '../../../core/network/api_client.dart';
import '../../../core/network/api_routes.dart';
import '../../domain/visit.dart';
import '../mappers/visit_mapper.dart';

class VisitSyncGateway implements SyncGateway {
  VisitSyncGateway(this.client);
  final ApiClient client;

  @override
  Future<void> send(Visit visit) =>
      client.post(ApiRoutes.visits, visit.toRow());
}
