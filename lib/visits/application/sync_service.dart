import '../domain/visit.dart';

class SyncService {
  SyncService(this.repository, this.gateway, this.onChange);
  final VisitRepository repository;
  final SyncGateway gateway;
  final Future<void> Function() onChange;
  bool _running = false;
  bool _again = false;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _again = false;
  }

  Future<void> sync() async {
    if (_disposed) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        final visits = await repository.pending();
        for (final visit in visits) {
          if (_disposed) break;
          try {
            await gateway.send(visit);
            await repository.markSynced(visit.id);
            if (!_disposed) await onChange();
          } catch (_) {
            // Keep the visit pending for the next retry.
          }
        }
      } while (_again && !_disposed);
    } finally {
      _running = false;
    }
  }
}
