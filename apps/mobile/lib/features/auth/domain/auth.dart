import 'package:meta/meta.dart';

/// A signed-in local account and the household member it acts as.
@immutable
class LocalAccount {
  const new({
    required this.id,
    required this.username,
    required this.memberId,
    required this.displayName,
  });

  final String id;
  final String username;
  final String memberId;
  final String displayName;

  @override
  bool operator ==(Object other) =>
      other is LocalAccount &&
      other.id == id &&
      other.username == username &&
      other.memberId == memberId &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(id, username, memberId, displayName);
}

/// What the router needs: is anyone signed in, and does any account exist.
@immutable
class AuthState {
  const new({required this.hasAccounts, this.account});

  final bool hasAccounts;
  final LocalAccount? account;

  bool get signedIn => account != null;

  @override
  bool operator ==(Object other) =>
      other is AuthState &&
      other.hasAccounts == hasAccounts &&
      other.account == account;

  @override
  int get hashCode => Object.hash(hasAccounts, account);
}

enum AuthError {
  invalidUsername,
  usernameTaken,
  weakPassword,
  invalidCredentials,
}

class AuthException implements Exception {
  const new(this.error);

  final AuthError error;

  @override
  String toString() => 'AuthException(${error.name})';
}

/// Username rules shared by the form and the repository.
abstract final class Credentials {
  static const minPasswordLength = 6;
  static final _username = RegExp(r'^[a-z0-9._-]{3,32}$');

  /// Usernames are case-insensitive: stored and compared in lower case.
  static String normalizeUsername(String raw) => raw.trim().toLowerCase();

  static bool isValidUsername(String raw) =>
      _username.hasMatch(normalizeUsername(raw));

  static bool isValidPassword(String raw) => raw.length >= minPasswordLength;
}

abstract interface class AuthRepository {
  Stream<AuthState> watch();

  /// Creates an account, signs it in and returns it. The first account on the
  /// device takes over the household owner (keeping existing data); later
  /// ones become new members of the same household.
  Future<LocalAccount> register({
    required String householdId,
    required String username,
    required String displayName,
    required String password,
  });

  /// Throws [AuthException] with [AuthError.invalidCredentials] on a wrong
  /// username or password (deliberately the same error for both).
  Future<LocalAccount> login({
    required String username,
    required String password,
  });

  Future<void> logout();
}
