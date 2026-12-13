import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:housekeeper/core/db/app_database.dart';

/// Queues a change for the sync engine (AI_GUIDE "Ngoại tuyến và đồng bộ").
/// Only literal values of [columns] go into the payload.
Future<void> enqueueOutbox(
  AppDatabase db,
  String entity,
  String entityId,
  Map<String, Expression<Object>> columns, {
  String op = 'upsert',
  String keyColumn = 'id',
}) {
  final payload = <String, Object?>{keyColumn: entityId};
  for (final MapEntry(:key, :value) in columns.entries) {
    if (value is Variable) {
      final v = value.value;
      payload[key] = v is DateTime ? v.toUtc().toIso8601String() : v;
    }
  }
  return db
      .into(db.outbox)
      .insert(
        OutboxCompanion.insert(
          op: op,
          entity: entity,
          entityId: entityId,
          payload: jsonEncode(payload),
        ),
      );
}
