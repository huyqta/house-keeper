import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/utils/password_hasher.dart';
import 'package:housekeeper/features/auth/data/local_auth_repository.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';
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

/// Overridden in tests with few iterations and no isolate.
final passwordHasherProvider = Provider<PasswordHasher>(
  (ref) => const PasswordHasher(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => LocalAuthRepository(
    ref.watch(databaseProvider),
    hasher: ref.watch(passwordHasherProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// Who is signed in on this device (drives the router's redirects).
final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authRepositoryProvider).watch(),
);

/// The member new records are attributed to: the signed-in account's,
/// falling back to the owner while signed out (screens are not shown then).
final currentMemberIdProvider = Provider<String>(
  (ref) =>
      ref.watch(authStateProvider).value?.account?.memberId ??
      ref.watch(currentHouseholdProvider).requireValue.memberId,
);

/// Live household and current member (name changes show up immediately).
final householdProvider = StreamProvider<LocalHousehold>((ref) {
  final id = ref.watch(currentHouseholdProvider).requireValue.id;
  return ref
      .watch(householdRepositoryProvider)
      .watch(id, memberId: ref.watch(currentMemberIdProvider));
});

/// Requires [currentHouseholdProvider] to have loaded (the app gates on it).
final ledgerRepositoryProvider = Provider<LedgerRepository>((ref) {
  final h = ref.watch(currentHouseholdProvider).requireValue;
  return DriftLedgerRepository(
    ref.watch(databaseProvider),
    householdId: h.id,
    memberId: ref.watch(currentMemberIdProvider),
    clock: ref.watch(clockProvider),
  );
});
