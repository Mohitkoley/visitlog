import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_client.dart';
import '../../core/network/api_client.dart';
import '../data/repositories/sqlite_visit_repository.dart';
import '../data/services/local_api_client.dart';
import '../data/services/visit_sync_gateway.dart';
import '../domain/visit.dart';
import 'sync_service.dart';

final databaseProvider = Provider<DatabaseClient>(
  (ref) => throw UnimplementedError('Database must be provided at startup'),
);
final visitRepositoryProvider = Provider<VisitRepository>(
  (ref) => SqliteVisitRepository(ref.watch(databaseProvider)),
);
final localApiClientProvider = Provider<LocalApiClient>(
  (ref) => LocalApiClient(ref.watch(databaseProvider)),
);
final apiClientProvider = Provider<ApiClient>(
  (ref) => ref.watch(localApiClientProvider),
);
final syncGatewayProvider = Provider<SyncGateway>(
  (ref) => VisitSyncGateway(ref.watch(apiClientProvider)),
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
  });
  final List<Visit> visits;
  final String? error;
  final bool loading;
  final bool demoFailure;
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
    _demoClient =
        gateway is VisitSyncGateway && gateway.client is LocalApiClient
        ? gateway.client as LocalApiClient
        : null;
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
      if (!ref.mounted || version != _refreshVersion) return;
      state = VisitsState(
        visits: List.unmodifiable(result),
        demoFailure: state.demoFailure,
        loading: false,
      );
    } catch (_) {
      if (!ref.mounted || version != _refreshVersion) return;
      state = VisitsState(
        visits: state.visits,
        demoFailure: state.demoFailure,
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
      state = VisitsState(
        visits: state.visits,
        demoFailure: state.demoFailure,
        loading: false,
        error: 'Could not check pending visits. Please try again.',
      );
    }
  }

  void setDemoFailure(bool fail) {
    _demoClient?.fail = fail;
    state = VisitsState(
      visits: state.visits,
      error: state.error,
      loading: state.loading,
      demoFailure: fail,
    );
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
