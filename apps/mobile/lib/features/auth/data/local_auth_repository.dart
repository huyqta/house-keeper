import 'package:drift/drift.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/utils/password_hasher.dart';
import 'package:housekeeper/core/utils/uuid_v7.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';

/// Accounts and the remembered session live in the on-device database.
class LocalAuthRepository implements AuthRepository {
  new(
    this._db, {
    PasswordHasher hasher = const PasswordHasher(),
    DateTime Function()? clock,
  })
    // Named parameters cannot be private, so no `this._hasher`.
    // ignore: prefer_initializing_formals
    : _hasher = hasher,
       _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final PasswordHasher _hasher;
  final DateTime Function() _clock;

  @override
  Stream<AuthState> watch() {
    final q = _db.customSelect(
      'SELECT (SELECT COUNT(*) FROM local_accounts) AS n, '
      'a.id, a.username, a.member_id, m.display_name '
      'FROM (SELECT 1) '
      'LEFT JOIN local_sessions s ON 1 '
      'LEFT JOIN local_accounts a ON a.id = s.account_id '
      'LEFT JOIN members m ON m.id = a.member_id '
      'LIMIT 1',
      readsFrom: {_db.localAccounts, _db.localSessions, _db.members},
    );
    return q.watchSingle().map((row) {
      final id = row.readNullable<String>('id');
      return AuthState(
        hasAccounts: row.read<int>('n') > 0,
        account: id == null
            ? null
            : LocalAccount(
                id: id,
                username: row.read<String>('username'),
                memberId: row.read<String>('member_id'),
                displayName: row.read<String>('display_name'),
              ),
      );
    }).distinct();
  }

  @override
  Future<LocalAccount> register({
    required String householdId,
    required String username,
    required String displayName,
    required String password,
  }) async {
    final name = Credentials.normalizeUsername(username);
    if (!Credentials.isValidUsername(name)) {
      throw const AuthException(AuthError.invalidUsername);
    }
    if (!Credentials.isValidPassword(password)) {
      throw const AuthException(AuthError.weakPassword);
    }
    if (await _find(name) != null) {
      throw const AuthException(AuthError.usernameTaken);
    }
    // Slow hashing happens outside the write transaction.
    final hash = await _hasher.hash(password);
    final shownName = displayName.trim().isEmpty ? name : displayName.trim();
    final now = _clock();

    return await _db.transaction(() async {
      if (await _find(name) != null) {
        throw const AuthException(AuthError.usernameTaken);
      }
      final memberId = await _claimOwner(householdId) ?? uuidV7();
      await _db
          .into(_db.members)
          .insertOnConflictUpdate(
            MembersCompanion.insert(
              id: memberId,
              householdId: householdId,
              displayName: shownName,
              updatedAt: Value(now),
            ),
          );
      final accountId = uuidV7();
      await _db
          .into(_db.localAccounts)
          .insert(
            LocalAccountsCompanion.insert(
              id: accountId,
              username: name,
              memberId: memberId,
              passwordHash: hash.hash,
              salt: hash.salt,
              iterations: hash.iterations,
              createdAt: now,
              lastLoginAt: Value(now),
            ),
          );
      await _startSession(accountId, now);
      return LocalAccount(
        id: accountId,
        username: name,
        memberId: memberId,
        displayName: shownName,
      );
    });
  }

  /// The owner member if no account uses it yet (first sign-up keeps the
  /// data recorded before accounts existed).
  Future<String?> _claimOwner(String householdId) async {
    final row = await _db
        .customSelect(
          'SELECT m.id FROM members m WHERE m.household_id = ? '
          "AND m.role = 'owner' AND m.deleted_at IS NULL "
          'AND NOT EXISTS (SELECT 1 FROM local_accounts a '
          'WHERE a.member_id = m.id) LIMIT 1',
          variables: [Variable(householdId)],
          readsFrom: {_db.members, _db.localAccounts},
        )
        .getSingleOrNull();
    return row?.read<String>('id');
  }

  @override
  Future<LocalAccount> login({
    required String username,
    required String password,
  }) async {
    final row = await _find(Credentials.normalizeUsername(username));
    final ok =
        row != null &&
        await _hasher.verify(
          password,
          PasswordHash(
            hash: row.passwordHash,
            salt: row.salt,
            iterations: row.iterations,
          ),
        );
    if (!ok) throw const AuthException(AuthError.invalidCredentials);

    final now = _clock();
    await _db.transaction(() async {
      await (_db.update(_db.localAccounts)..where((a) => a.id.equals(row.id)))
          .write(LocalAccountsCompanion(lastLoginAt: Value(now)));
      await _startSession(row.id, now);
    });
    final member = await (_db.select(
      _db.members,
    )..where((m) => m.id.equals(row.memberId))).getSingle();
    return LocalAccount(
      id: row.id,
      username: row.username,
      memberId: row.memberId,
      displayName: member.displayName,
    );
  }

  @override
  Future<void> logout() => _db.delete(_db.localSessions).go();

  Future<LocalAccountRow?> _find(String username) => (_db.select(
    _db.localAccounts,
  )..where((a) => a.username.equals(username))).getSingleOrNull();

  Future<void> _startSession(String accountId, DateTime now) async {
    await _db.delete(_db.localSessions).go();
    await _db
        .into(_db.localSessions)
        .insert(
          LocalSessionsCompanion.insert(accountId: accountId, createdAt: now),
        );
  }
}
