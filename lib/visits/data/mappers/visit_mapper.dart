import '../../domain/visit.dart';

extension VisitRowMapper on Visit {
  Map<String, Object> toRow() => {
    'id': id,
    'shop': shop,
    'outcome': outcome,
    'note': note,
    'created_at': createdAt.toUtc().millisecondsSinceEpoch,
  };
}

extension VisitRowReader on Map<String, Object?> {
  Visit toVisit() => Visit(
    id: this['id'] as String,
    shop: this['shop'] as String,
    outcome: this['outcome'] as String,
    note: this['note'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      this['created_at'] as int,
      isUtc: true,
    ),
    synced: this['synced'] == 1,
  );
}
