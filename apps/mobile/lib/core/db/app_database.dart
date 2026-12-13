import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:housekeeper/core/db/tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [Households, Members, Categories, Entries, Transactions, Outbox],
)
class AppDatabase extends _$AppDatabase {
  new(super.e);

  /// On-device database file `housekeeper.sqlite` in the app documents dir.
  factory device() => AppDatabase(driftDatabase(name: 'housekeeper'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement(
        'CREATE INDEX transactions_paid_on_idx '
        'ON transactions (household_id, paid_on)',
      );
      await customStatement(
        'CREATE INDEX entries_status_idx ON entries (household_id, status)',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
