import 'package:flutter_test/flutter_test.dart';
import 'package:visitlog/visits/data/mappers/visit_mapper.dart';
import 'package:visitlog/visits/domain/visit.dart';

void main() {
  test('maps visit fields and sync status from a database row', () {
    final visit = Visit(
      id: '123',
      shop: 'Shop',
      outcome: 'Visited',
      note: 'Note',
      createdAt: DateTime.utc(2026, 1, 2, 3),
    );
    final row = visit.toRow()..['synced'] = 1;
    final restored = row.toVisit();
    expect(restored.id, visit.id);
    expect(restored.shop, visit.shop);
    expect(restored.outcome, visit.outcome);
    expect(restored.note, visit.note);
    expect(restored.createdAt, visit.createdAt);
    expect(restored.synced, isTrue);
  });
}
