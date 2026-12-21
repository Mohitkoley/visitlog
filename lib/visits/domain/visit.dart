const visitOutcomes = ['Visited', 'Follow-up needed', 'Shop closed'];

class Visit {
  const Visit({
    required this.id,
    required this.shop,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.synced = false,
  });

  final String id;
  final String shop;
  final String outcome;
  final String note;
  final DateTime createdAt;
  final bool synced;
}

abstract class VisitRepository {
  Future<void> save(Visit visit);
  Future<void> update(Visit visit);
  Future<List<Visit>> between(DateTime start, DateTime end);
  Future<List<Visit>> pending();
  Future<List<String>> shopNames();
  Future<void> markSynced(Visit visit);
}

abstract class SyncGateway {
  Future<void> send(Visit visit);
}
