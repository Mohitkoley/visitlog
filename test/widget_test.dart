import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:visitlog/visits/application/visits_controller.dart';
import 'package:visitlog/visits/presentation/visit_form_page.dart';
import 'package:visitlog/visits/application/sync_service.dart';
import 'package:visitlog/visits/domain/visit.dart';

class MemoryRepository implements VisitRepository {
  final List<Visit> visits = [];
  @override
  Future<void> save(Visit visit) async => visits.add(visit);
  @override
  Future<List<Visit>> between(DateTime start, DateTime end) async => visits
      .where((v) => !v.createdAt.isBefore(start) && v.createdAt.isBefore(end))
      .toList();
  @override
  Future<List<Visit>> pending() async =>
      visits.where((v) => !v.synced).toList();
  @override
  Future<void> markSynced(String id) async {
    final i = visits.indexWhere((v) => v.id == id);
    final v = visits[i];
    visits[i] = Visit(
      id: v.id,
      shop: v.shop,
      outcome: v.outcome,
      note: v.note,
      createdAt: v.createdAt,
      synced: true,
    );
  }
}

class FakeGateway implements SyncGateway {
  bool fail = true;
  @override
  Future<void> send(Visit visit) async {
    if (fail) throw Exception('offline');
  }
}

class DelayedGateway implements SyncGateway {
  final started = Completer<void>();
  final finish = Completer<void>();
  int calls = 0;
  @override
  Future<void> send(Visit visit) async {
    calls++;
    if (!started.isCompleted) started.complete();
    await finish.future;
  }
}

class DelayedRepository extends MemoryRepository {
  final result = Completer<List<Visit>>();
  @override
  Future<List<Visit>> between(DateTime start, DateTime end) => result.future;
}

class SavingRepository extends MemoryRepository {
  final finishSave = Completer<void>();
  @override
  Future<void> save(Visit visit) async {
    await finishSave.future;
    await super.save(visit);
  }
}

void main() {
  testWidgets('disposing during refresh prevents notifications and sync', (
    tester,
  ) async {
    final repository = DelayedRepository();
    final container = ProviderContainer(
      overrides: [
        visitRepositoryProvider.overrideWithValue(repository),
        syncGatewayProvider.overrideWithValue(FakeGateway()),
      ],
    );
    var notifications = 0;
    container.listen(visitsProvider, (_, _) => notifications++);
    final work = container.read(visitsProvider.notifier).refreshAndSync();
    container.dispose();
    repository.result.complete([]);
    await work;
    expect(notifications, 0);
  });

  test(
    'disposing during sync finishes the current acknowledgement only',
    () async {
      final repository = MemoryRepository();
      for (final id in ['one', 'two']) {
        await repository.save(
          Visit(
            id: id,
            shop: id,
            outcome: 'Visited',
            note: '',
            createdAt: DateTime.now(),
          ),
        );
      }
      final gateway = DelayedGateway();
      var changes = 0;
      final service = SyncService(repository, gateway, () async {
        changes++;
      });
      final work = service.sync();
      await gateway.started.future;
      service.dispose();
      gateway.finish.complete();
      await work;
      expect(gateway.calls, 1);
      expect(changes, 0);
      expect(repository.visits.first.synced, isTrue);
      expect(repository.visits.last.synced, isFalse);
    },
  );

  testWidgets('form validates and saves a visit', (tester) async {
    final repository = MemoryRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitFormPage()),
      ),
    );
    await tester.tap(find.text('Save visit'));
    await tester.pump();
    expect(find.text('Enter the shop name'), findsOneWidget);
    expect(find.text('Select a visit outcome'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Gupta Store');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visited').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save visit'));
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(repository.visits.single.shop, 'Gupta Store');
    expect(repository.visits.single.synced, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('back protects unfinished visit and allows discarding', (
    tester,
  ) async {
    final repository = MemoryRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const VisitFormPage(),
                  ),
                ),
                child: const Text('Open form'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open form'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Gupta Store');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Discard this visit?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Gupta Store'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Open form'), findsOneWidget);
    expect(repository.visits, isEmpty);
  });

  testWidgets('save blocks back and editing until local write finishes', (
    tester,
  ) async {
    final repository = SavingRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitFormPage()),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, 'Shop');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visited').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save visit'));
    await tester.tap(find.text('Save visit'));
    await tester.pump();
    expect(find.text('Saving…'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == 'Back',
            ),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField).first).enabled,
      isFalse,
    );
    repository.finishSave.complete();
    await tester.pumpAndSettle();
    expect(repository.visits, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('failed sync remains pending and a later retry succeeds, including older visits', () async {
    final repository = MemoryRepository();
    final gateway = FakeGateway();
    await repository.save(
      Visit(
        id: 'one',
        shop: 'Shop',
        outcome: 'Visited',
        note: '',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    );
    final service = SyncService(repository, gateway, () async {});
    await service.sync();
    expect(await repository.pending(), hasLength(1));
    gateway.fail = false;
    await service.sync();
    expect(await repository.pending(), isEmpty);
    expect(repository.visits.single.synced, isTrue);
  });
}
