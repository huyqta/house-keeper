import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/features/household/data/local_household_repository.dart';
import 'package:housekeeper/features/household/domain/household.dart';
import 'package:housekeeper/features/ledger/data/drift_ledger_repository.dart';
import 'package:housekeeper/features/ledger/domain/ledger_repository.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// "Now", overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// On-device SQLite database. Overridden with an in-memory DB in tests.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.device();
  ref.onDispose(db.close);
  return db;
});

final householdRepositoryProvider = Provider<HouseholdRepository>(
  (ref) => LocalHouseholdRepository(ref.watch(databaseProvider)),
);

/// The device's household, created with Vietnamese defaults on first launch.
final currentHouseholdProvider = FutureProvider<LocalHousehold>((ref) {
  final l10n = lookupAppLocalizations(const Locale('vi'));
  return ref
      .watch(householdRepositoryProvider)
      .ensureLocalHousehold(
        defaultHouseholdName: l10n.defaultHouseholdName,
        defaultMemberName: l10n.defaultMemberName,
      );
});

/// Live household (name changes show up immediately).
final householdProvider = StreamProvider<LocalHousehold>((ref) {
  final id = ref.watch(currentHouseholdProvider).requireValue.id;
  return ref.watch(householdRepositoryProvider).watch(id);
});

/// Requires [currentHouseholdProvider] to have loaded (the app gates on it).
final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final h = ref.watch(currentHouseholdProvider).requireValue;
  return DriftLedgerRepository(
    ref.watch(databaseProvider),
    householdId: h.id,
    memberId: h.memberId,
    clock: ref.watch(clockProvider),
  );
});
