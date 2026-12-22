import '../domain/visit.dart';

class SyncService {
  SyncService(this.repository, this.gateway, this.onChange);
  final VisitRepository repository;
  final SyncGateway gateway;
  final Future<void> Function() onChange;
  bool _running = false;
  Future<void> _current = Future.value();
  bool _again = false;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _again = false;
  }

  /// Completes when all requested passes finish, including one already running.
  Future<void> sync() {
    if (_disposed) return Future.value();
    if (_running) {
      _again = true;
      return _current;
    }
    _running = true;
    return _current = _drain();
  }

  Future<void> _drain() async {
    try {
      do {
        _again = false;
        var changed = false;
        final visits = await repository.pending();
        for (final visit in visits) {
          if (_disposed) break;
          try {
            await gateway.send(visit);
            await repository.markSynced(visit);
            changed = true;
          } catch (_) {
            // Keep the visit pending for the next retry.
          }
        }
        if (changed && !_disposed) await onChange();
      } while (_again && !_disposed);
    } finally {
      _running = false;
    }
  }
}
