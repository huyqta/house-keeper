import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/features/household/data/local_household_repository.dart';
import 'package:housekeeper/features/household/domain/household.dart';
import 'package:housekeeper/features/ledger/data/drift_ledger_repository.dart';

/// Fresh in-memory database with a seeded local household.
Future<
  ({AppDatabase db, LocalHousehold household, DriftLedgerRepository ledger})
>
openTestLedger({DateTime Function()? clock}) async {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(NativeDatabase.memory());
  final household = await LocalHouseholdRepository(db).ensureLocalHousehold(
    defaultHouseholdName: 'Nhà của tôi',
    defaultMemberName: 'Tôi',
  );
  final ledger = DriftLedgerRepository(
    db,
    householdId: household.id,
    memberId: household.memberId,
    clock: clock,
  );
  return (db: db, household: household, ledger: ledger);
}
