import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/router.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';

void main() {
  const account = LocalAccount(
    id: 'a',
    username: 'chuho',
    memberId: 'm',
    displayName: 'Huy',
  );
  const none = AuthState(hasAccounts: false);
  const out = AuthState(hasAccounts: true);
  const signedIn = AuthState(hasAccounts: true, account: account);

  test('waits while the state is loading', () {
    expect(authRedirect(null, Routes.home), isNull);
  });

  test('first launch: everything goes to /register', () {
    expect(authRedirect(none, Routes.home), Routes.register);
    expect(authRedirect(none, Routes.login), Routes.register);
    expect(authRedirect(none, Routes.register), isNull);
  });

  test('signed out: app pages go to /login, both auth pages stay', () {
    expect(authRedirect(out, Routes.home), Routes.login);
    expect(authRedirect(out, Routes.entry('x')), Routes.login);
    expect(authRedirect(out, Routes.login), isNull);
    expect(authRedirect(out, Routes.register), isNull);
  });

  test('signed in: auth pages go home, app pages stay', () {
    expect(authRedirect(signedIn, Routes.login), Routes.home);
    expect(authRedirect(signedIn, Routes.register), Routes.home);
    expect(authRedirect(signedIn, Routes.ledger), isNull);
  });
}
