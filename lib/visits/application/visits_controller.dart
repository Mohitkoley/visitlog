import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_client.dart';
import '../data/repositories/sqlite_visit_repository.dart';
import '../data/services/local_api_client.dart';
import '../domain/visit.dart';
import 'sync_service.dart';

final databaseProvider = Provider<DatabaseClient>(
  (ref) => throw UnimplementedError('Database must be provided at startup'),
);
final visitRepositoryProvider = Provider<VisitRepository>(
  (ref) => SqliteVisitRepository(ref.watch(databaseProvider)),
);
final syncGatewayProvider = Provider<SyncGateway>(
  (ref) => LocalApiClient(ref.watch(databaseProvider)),
);
final visitsProvider =
    NotifierProvider.autoDispose<VisitsController, VisitsState>(
      VisitsController.new,
    );

class VisitsState {
  const VisitsState({
    this.visits = const [],
    this.error,
    this.loading = true,
    this.demoFailure = false,
    this.olderPending = 0,
  });
  final List<Visit> visits;
  final String? error;
  final bool loading;
  final bool demoFailure;

  /// Unsynced visits from before today, which the list does not show.
  final int olderPending;

  /// Clears [error] unless one is passed; other omitted fields are kept.
  VisitsState copyWith({
    List<Visit>? visits,
    String? error,
    bool? loading,
    bool? demoFailure,
    int? olderPending,
  }) => VisitsState(
    visits: visits ?? this.visits,
    error: error,
    loading: loading ?? this.loading,
    demoFailure: demoFailure ?? this.demoFailure,
    olderPending: olderPending ?? this.olderPending,
  );

  int get waiting => olderPending + visits.where((v) => !v.synced).length;
}

class VisitsController extends Notifier<VisitsState>
    with WidgetsBindingObserver {
  late VisitRepository _repository;
  LocalApiClient? _demoClient;
  late SyncService _syncService;
  bool _active = true;
  int _refreshVersion = 0;

  @override
  VisitsState build() {
    _repository = ref.watch(visitRepositoryProvider);
    final gateway = ref.watch(syncGatewayProvider);
    _demoClient = gateway is LocalApiClient ? gateway : null;
    _syncService = SyncService(_repository, gateway, refresh);
    WidgetsBinding.instance.addObserver(this);
    final timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_active) unawaited(refreshAndSync());
    });
    ref.onDispose(() {
      timer.cancel();
      WidgetsBinding.instance.removeObserver(this);
      _syncService.dispose();
    });
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(refreshAndSync());
    });
    return VisitsState(demoFailure: _demoClient?.fail ?? false);
  }

  Future<void> refresh() async {
    if (!ref.mounted) return;
    final version = ++_refreshVersion;
    try {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      final result = await _repository.between(
        start,
        DateTime(now.year, now.month, now.day + 1),
      );
      final pending = await _repository.pending();
      if (!ref.mounted || version != _refreshVersion) return;
      state = state.copyWith(
        visits: List.unmodifiable(result),
        olderPending: pending.where((v) => v.createdAt.isBefore(start)).length,
        loading: false,
      );
    } catch (_) {
      if (!ref.mounted || version != _refreshVersion) return;
      state = state.copyWith(
        loading: false,
        error: 'Could not load visits. Please try again.',
      );
    }
  }

  Future<void> refreshAndSync() async {
    await refresh();
    if (!ref.mounted) return;
    try {
      await _syncService.sync();
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        loading: false,
        error: 'Could not check pending visits. Please try again.',
      );
    }
  }

  void setDemoFailure(bool fail) {
    _demoClient?.fail = fail;
    state = state.copyWith(demoFailure: fail, error: state.error);
    if (!fail) unawaited(refreshAndSync());
  }

  Future<void> save(
    String shop,
    String outcome,
    String note, {
    Visit? existing,
  }) async {
    var id = existing?.id;
    if (id == null) {
      final random = Random.secure();
      id = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
    }
    final visit = Visit(
      id: id,
      shop: shop.trim(),
      outcome: outcome,
      note: note.trim(),
      createdAt: existing?.createdAt ?? DateTime.now().toUtc(),
    );
    if (existing == null) {
      await _repository.save(visit);
    } else {
      await _repository.update(visit);
    }
    if (!ref.mounted) return;
    await refresh();
    if (ref.mounted) unawaited(refreshAndSync());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active && ref.mounted) unawaited(refreshAndSync());
  }
}
