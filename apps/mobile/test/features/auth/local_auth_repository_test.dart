import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/utils/password_hasher.dart';
import 'package:housekeeper/features/auth/data/local_auth_repository.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';
import 'package:housekeeper/features/household/data/local_household_repository.dart';
import 'package:housekeeper/features/household/domain/household.dart';
import 'package:housekeeper/features/ledger/data/drift_ledger_repository.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

Matcher throwsAuth(AuthError e) =>
    throwsA(isA<AuthException>().having((x) => x.error, 'error', e));

void main() {
  late AppDatabase db;
  late LocalAuthRepository auth;
  late LocalHousehold household;
  final now = DateTime(2026, 12, 13, 8);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    household = await LocalHouseholdRepository(db).ensureLocalHousehold(
      defaultHouseholdName: 'Nhà của tôi',
      defaultMemberName: 'Tôi',
    );
    auth = LocalAuthRepository(
      db,
      hasher: const PasswordHasher(iterations: 2, useIsolate: false),
      clock: () => now,
    );
  });
  tearDown(() => db.close());

  Future<LocalAccount> register(
    String username, {
    String displayName = 'Huy',
    String password = 'bimat-123',
  }) => auth.register(
    householdId: household.id,
    username: username,
    displayName: displayName,
    password: password,
  );

  test('starts with no accounts and nobody signed in', () async {
    expect(await auth.watch().first, const AuthState(hasAccounts: false));
  });

  group('register', () {
    test('first account takes over the owner member and signs in', () async {
      final a = await register('ChuHo ', displayName: ' Chủ Hộ ');
      expect(a.username, 'chuho', reason: 'trimmed, lower case');
      expect(a.memberId, household.memberId);
      expect(a.displayName, 'Chủ Hộ');
      expect(
        await auth.watch().first,
        AuthState(hasAccounts: true, account: a),
      );

      final owner = await (db.select(
        db.members,
      )..where((m) => m.id.equals(household.memberId))).getSingle();
      expect(owner.displayName, 'Chủ Hộ');
      expect(owner.role, 'owner', reason: 'role is kept');
    });

    test('keeps records made before accounts existed', () async {
      final before = DriftLedgerRepository(
        db,
        householdId: household.id,
        memberId: household.memberId,
      );
      await before.addEntry(
        EntryDraft(
          type: TxType.expense,
          amount: const Money(50000),
          title: 'Phở',
          date: DateTime(2026, 12, 12),
        ),
      );
      final a = await register('chuho');
      final tx = await db.select(db.transactions).getSingle();
      expect(tx.memberId, a.memberId);
    });

    test('later accounts become new members of the same household', () async {
      final first = await register('chuho');
      final second = await register('lan', displayName: 'Lan');
      expect(second.memberId, isNot(first.memberId));
      final member = await (db.select(
        db.members,
      )..where((m) => m.id.equals(second.memberId))).getSingle();
      expect(member.householdId, household.id);
      expect(member.role, 'member');
      expect(member.displayName, 'Lan');
      expect(
        (await auth.watch().first).account,
        second,
        reason: 'the new account is signed in',
      );
    });

    test('blank display name falls back to the username', () async {
      expect((await register('lan', displayName: '  ')).displayName, 'lan');
    });

    test('stores only a salted hash, never the password', () async {
      await register('chuho');
      final row = await db.select(db.localAccounts).getSingle();
      expect(row.passwordHash, hasLength(64));
      expect(row.passwordHash, isNot(contains('bimat-123')));
      expect(row.salt, hasLength(32));
      expect(row.iterations, 2);
      expect(row.createdAt, now);
      final dump = (await db.customSelect('SELECT * FROM local_accounts').get())
          .map((r) => r.data.values.join('|'))
          .join();
      expect(dump, isNot(contains('bimat-123')));
    });

    test('rejects a taken username, case-insensitively', () async {
      await register('chuho');
      expect(() => register('CHUHO'), throwsAuth(AuthError.usernameTaken));
    });

    test('rejects invalid usernames', () async {
      for (final bad in ['ab', 'có dấu', 'a b c', 'x' * 33, 'tên@nhà']) {
        expect(() => register(bad), throwsAuth(AuthError.invalidUsername));
      }
    });

    test('rejects passwords shorter than 6 characters', () async {
      expect(
        () => register('chuho', password: '12345'),
        throwsAuth(AuthError.weakPassword),
      );
      expect(await db.select(db.localAccounts).get(), isEmpty);
    });
  });

  group('login / logout', () {
    late LocalAccount account;
    setUp(() async {
      account = await register('chuho');
      await auth.logout();
    });

    test('logout forgets the session but keeps the account', () async {
      expect(await auth.watch().first, const AuthState(hasAccounts: true));
      expect(await db.select(db.localAccounts).get(), hasLength(1));
    });

    test('correct password signs in (username is case-insensitive)', () async {
      final a = await auth.login(username: ' ChuHo', password: 'bimat-123');
      expect(a, account);
      expect((await auth.watch().first).account, account);
      final row = await db.select(db.localAccounts).getSingle();
      expect(row.lastLoginAt, now);
    });

    test('wrong password and unknown user fail the same way', () async {
      expect(
        () => auth.login(username: 'chuho', password: 'bimat-12E'),
        throwsAuth(AuthError.invalidCredentials),
      );
      expect(
        () => auth.login(username: 'nobody', password: 'bimat-123'),
        throwsAuth(AuthError.invalidCredentials),
      );
      expect((await auth.watch().first).account, isNull);
    });

    test('signing in replaces the previous session', () async {
      final lan = await register('lan', displayName: 'Lan');
      await auth.login(username: 'chuho', password: 'bimat-123');
      expect(await db.select(db.localSessions).get(), hasLength(1));
      expect((await auth.watch().first).account, isNot(lan));
    });
  });

  test('household shows and renames the signed-in member', () async {
    await register('chuho');
    final lan = await register('lan', displayName: 'Lan');
    final households = LocalHouseholdRepository(db);
    expect(
      (await households.watch(household.id, memberId: lan.memberId).first)
          .memberName,
      'Lan',
    );
    await households.rename(
      householdId: household.id,
      householdName: 'Nhà Huy',
      memberName: 'Mẹ Lan',
      memberId: lan.memberId,
    );
    expect(
      (await households.watch(household.id, memberId: lan.memberId).first)
          .memberName,
      'Mẹ Lan',
    );
    expect(
      (await households.watch(household.id).first).memberName,
      'Huy',
      reason: 'owner untouched',
    );
  });
}
