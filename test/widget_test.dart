import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visitlog/visits/application/visits_controller.dart';
import 'package:visitlog/visits/presentation/visit_form_page.dart';
import 'package:visitlog/visits/presentation/visits_page.dart';
import 'package:visitlog/visits/application/sync_service.dart';
import 'package:visitlog/visits/domain/visit.dart';

class MemoryRepository implements VisitRepository {
  final List<Visit> visits = [];
  @override
  Future<List<String>> shopNames() async =>
      visits.map((visit) => visit.shop).toList();
  @override
  Future<void> save(Visit visit) async => visits.add(visit);
  @override
  Future<void> update(Visit visit) async {
    final index = visits.indexWhere((v) => v.id == visit.id);
    if (index < 0) throw StateError('Visit no longer exists');
    visits[index] = visit;
  }

  @override
  Future<List<Visit>> between(DateTime start, DateTime end) async => visits
      .where((v) => !v.createdAt.isBefore(start) && v.createdAt.isBefore(end))
      .toList();
  @override
  Future<List<Visit>> pending() async =>
      visits.where((v) => !v.synced).toList();
  @override
  Future<void> markSynced(Visit sent) async {
    final i = visits.indexWhere((v) => v.id == sent.id);
    if (i < 0) return;
    final v = visits[i];
    if (v.shop != sent.shop ||
        v.outcome != sent.outcome ||
        v.note != sent.note ||
        v.createdAt != sent.createdAt) {
      return;
    }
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
    expect(
      tester.getTopLeft(find.text('Add shop details')).dy,
      closeTo(tester.getBottomLeft(find.byType(AppBar)).dy + 12, 1),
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

  testWidgets('search and filters combine on today’s visits', (tester) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = MemoryRepository();
    await repository.save(
      Visit(
        id: '1',
        shop: 'Gupta General Store',
        outcome: 'Follow-up needed',
        note: '',
        createdAt: DateTime.now(),
        synced: true,
      ),
    );
    await repository.save(
      Visit(
        id: '2',
        shop: 'Gupta Mart',
        outcome: 'Shop closed',
        note: '',
        createdAt: DateTime.now(),
      ),
    );
    await repository.save(
      Visit(
        id: '3',
        shop: 'Ravi Store',
        outcome: 'Visited',
        note: '',
        createdAt: DateTime.now(),
      ),
    );
    await repository.save(
      Visit(
        id: '4',
        shop: 'Gupta Yesterday',
        outcome: 'Shop closed',
        note: '',
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitsPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'gUpTa');
    await tester.pumpAndSettle();
    expect(find.text('Gupta General Store'), findsOneWidget);
    expect(find.text('Gupta Mart'), findsOneWidget);
    expect(find.text('Gupta Yesterday'), findsNothing);
    expect(find.text('Ravi Store'), findsNothing);
    await tester.tap(find.widgetWithText(Tab, 'Closed'));
    await tester.pumpAndSettle();
    expect(find.text('Gupta General Store'), findsNothing);
    expect(find.text('Gupta Mart'), findsOneWidget);
    await tester.tap(find.widgetWithText(Tab, 'Waiting for sync'));
    await tester.pumpAndSettle();
    expect(find.text('Gupta Mart'), findsOneWidget);
    expect(find.text('Gupta General Store'), findsNothing);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('No matching visits'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('suggests previous shops and only fills one when selected', (
    tester,
  ) async {
    final repository = MemoryRepository();
    await repository.save(
      Visit(
        id: 'old',
        shop: 'Gupta General Store',
        outcome: 'Visited',
        note: '',
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitFormPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'gUP');
    await tester.pumpAndSettle();
    expect(find.text('Previously visited shops'), findsOneWidget);
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'gUP',
    );
    await tester.tap(find.widgetWithText(ListTile, 'Gupta General Store'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'Gupta General Store',
    );
    expect(find.text('Previously visited shops'), findsNothing);
    await tester.enterText(find.byType(TextFormField).first, 'New Shop');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextFormField>(find.byType(TextFormField).first)
          .controller!
          .text,
      'New Shop',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final size in [const Size(320, 640), const Size(640, 320)]) {
    testWidgets('both screens scroll at $size with large text', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = MemoryRepository();
      await repository.save(
        Visit(
          id: '1',
          shop: 'A very long shop name that should wrap on a small screen',
          outcome: 'Follow-up needed',
          note: 'A long note for the next visit',
          createdAt: DateTime.now(),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            visitRepositoryProvider.overrideWithValue(repository),
            syncGatewayProvider.overrideWithValue(FakeGateway()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const VisitsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('A very long shop name that should wrap on a small screen'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('A very long shop name that should wrap on a small screen'),
        findsOneWidget,
      );
      await tester.tap(find.text('Log a visit'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Save visit'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('Save visit'), findsOneWidget);
      await tester.tap(find.text('Save visit'));
      await tester.pumpAndSettle();
      expect(find.text('Enter the shop name'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextFormField).first);
      await tester.enterText(find.byType(TextFormField).first, 'New shop');
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow-up needed').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save visit'));
      await tester.tap(find.text('Save visit'));
      await tester.pumpAndSettle();
      expect(repository.visits.last.shop, 'New shop');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('guide covers both screens, completes once and can be replayed', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final repository = MemoryRepository();
    Widget app() => ProviderScope(
      overrides: [
        visitRepositoryProvider.overrideWithValue(repository),
        syncGatewayProvider.overrideWithValue(FakeGateway()),
      ],
      child: const MaterialApp(home: VisitsPage()),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (final description in [
      'Find a shop by name.',
      'Filter today’s visits.',
      'Retry demo sync.',
      'Next: learn to log a visit.',
      'Enter the shop name.',
      'Choose the visit outcome.',
      'Add an optional note.',
      'Save on this phone, even offline.',
    ]) {
      expect(find.text(description), findsOneWidget);
      await tester.tap(
        find.text(
          description == 'Save on this phone, even offline.' ? 'Done' : 'Next',
        ),
      );
      await tester.pumpAndSettle();
    }
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'visit_onboarding_complete',
      ),
      isTrue,
    );
    expect(find.text('Log a visit'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Find a shop by name.'), findsNothing);
    await tester.tap(find.byTooltip('Show app guide'));
    await tester.pumpAndSettle();
    expect(find.text('Find a shop by name.'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Find a shop by name.'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('skipping the form guide leaves the visit form usable', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(MemoryRepository()),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitsPage()),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Enter the shop name.'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Enter the shop name.'), findsNothing);
    expect(find.byType(VisitFormPage), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'A shop');
    expect(
      (await SharedPreferences.getInstance()).getBool(
        'visit_onboarding_complete',
      ),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('guide can be replayed after scrolling a long list', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'visit_onboarding_complete': true});
    final repository = MemoryRepository();
    for (var i = 0; i < 30; i++) {
      await repository.save(
        Visit(
          id: '$i',
          shop: 'Shop $i',
          outcome: 'Visited',
          note: '',
          createdAt: DateTime.now(),
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          visitRepositoryProvider.overrideWithValue(repository),
          syncGatewayProvider.overrideWithValue(FakeGateway()),
        ],
        child: const MaterialApp(home: VisitsPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Shop 29'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Show app guide'));
    await tester.pumpAndSettle();
    expect(find.text('Find a shop by name.'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final size in [const Size(320, 640), const Size(640, 320)]) {
    testWidgets('first-run guide fits $size and can be dismissed', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            visitRepositoryProvider.overrideWithValue(MemoryRepository()),
            syncGatewayProvider.overrideWithValue(FakeGateway()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const VisitsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final description in [
        'Find a shop by name.',
        'Filter today’s visits.',
        'Retry demo sync.',
        'Next: learn to log a visit.',
        'Enter the shop name.',
        'Choose the visit outcome.',
        'Add an optional note.',
        'Save on this phone, even offline.',
      ]) {
        expect(find.text(description), findsOneWidget);
        if (description != 'Save on this phone, even offline.') {
          expect(find.text('Skip'), findsOneWidget);
        }
        await tester.tap(
          find.text(
            description == 'Save on this phone, even offline.'
                ? 'Done'
                : 'Next',
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(
        (await SharedPreferences.getInstance()).getBool(
          'visit_onboarding_complete',
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'edit changes an existing visit and keeps it pending on sync failure',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'visit_onboarding_complete': true,
      });
      tester.view.physicalSize = const Size(1000, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = MemoryRepository();
      final date = DateTime.now();
      await repository.save(
        Visit(
          id: 'one',
          shop: 'Old shop',
          outcome: 'Visited',
          note: 'Original',
          createdAt: date,
          synced: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            visitRepositoryProvider.overrideWithValue(repository),
            syncGatewayProvider.overrideWithValue(FakeGateway()),
          ],
          child: const MaterialApp(home: VisitsPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit visit'));
      await tester.pumpAndSettle();
      expect(find.text('Edit visit'), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(find.byType(TextFormField).first)
            .controller!
            .text,
        'Old shop',
      );
      await tester.enterText(find.byType(TextFormField).first, 'New shop');
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(repository.visits, hasLength(1));
      expect(repository.visits.single.id, 'one');
      expect(repository.visits.single.createdAt, date);
      expect(repository.visits.single.shop, 'New shop');
      expect(repository.visits.single.synced, isFalse);
      expect(find.text('Changes saved on this phone.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'editing during sync keeps the new version pending until it is sent',
    () async {
      final repository = MemoryRepository();
      final original = Visit(
        id: 'one',
        shop: 'Old shop',
        outcome: 'Visited',
        note: '',
        createdAt: DateTime.utc(2026),
      );
      await repository.save(original);
      final gateway = DelayedGateway();
      final service = SyncService(repository, gateway, () async {});
      final firstPass = service.sync();
      await gateway.started.future;
      await repository.update(
        Visit(
          id: original.id,
          shop: 'New shop',
          outcome: original.outcome,
          note: original.note,
          createdAt: original.createdAt,
        ),
      );
      gateway.finish.complete();
      await firstPass;
      expect(repository.visits.single.synced, isFalse);
      await service.sync();
      expect(gateway.calls, 2);
      expect(repository.visits.single.synced, isTrue);
    },
  );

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
