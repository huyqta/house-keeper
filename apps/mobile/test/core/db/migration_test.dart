import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/db/app_database.dart';

import '../../generated_migrations/schema.dart';
import '../../generated_migrations/schema_v1.dart' as v1;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  for (final from in [1, 2]) {
    test('upgrading v$from → v3 yields the current schema', () async {
      final connection = await verifier.startAt(from);
      final db = AppDatabase(connection);
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 3);
    });
  }

  test('v1 data survives the upgrade', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.customStatement(
      "INSERT INTO households (id, name) VALUES ('h1', 'Nhà của tôi')",
    );
    await old.customStatement(
      'INSERT INTO members (id, household_id, display_name, role) '
      "VALUES ('m1', 'h1', 'Tôi', 'owner')",
    );
    await old.close();

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);
    final members = await db.select(db.members).get();
    expect(members.single.displayName, 'Tôi');
    expect(await db.select(db.localAccounts).get(), isEmpty);
    expect(await db.select(db.assets).get(), isEmpty);
    expect(await db.select(db.entries).get(), isEmpty);
  });
}
