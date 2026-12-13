import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/features/auth/presentation/login_screen.dart';
import 'package:housekeeper/features/auth/presentation/register_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

Future<void> _register(
  WidgetTester tester, {
  String username = 'chuho',
  String displayName = 'Chủ Hộ',
  String password = 'bimat-123',
  String? confirm,
}) async {
  await tester.enterText(find.byKey(const Key('register-username')), username);
  await tester.enterText(
    find.byKey(const Key('register-display-name')),
    displayName,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('register-password')),
      matching: find.byType(EditableText),
    ),
    password,
  );
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('register-confirm')),
      matching: find.byType(EditableText),
    ),
    confirm ?? password,
  );
  await tester.ensureVisible(
    find.widgetWithText(FilledButton, 'Tạo tài khoản'),
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
  await tester.settleDb();
}

Future<void> _login(WidgetTester tester, String username, String pw) async {
  await tester.enterText(find.byKey(const Key('login-username')), username);
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('login-password')),
      matching: find.byType(EditableText),
    ),
    pw,
  );
  await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
  await tester.settleDb();
}

Future<void> _logout(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: find.byType(HkBottomNav), matching: find.text('Thêm')),
  );
  await tester.settleDb();
  // Scroll the button clear of the bottom navigation bar.
  await tester.drag(find.byType(ListView).first, const Offset(0, -600));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('logout')));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(TextButton, 'Đăng xuất'));
  await tester.settleDb();
}

void main() {
  testWidgets('first launch asks to create an account, then opens /home', (
    tester,
  ) async {
    await tester.pumpHouseKeeper(auth: AuthSeed.none);
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.byType(HkBottomNav), findsNothing);
    expect(find.text('Đã có tài khoản? Đăng nhập'), findsNothing);

    await _register(tester);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Chào buổi tối, Chủ Hộ'), findsOneWidget);
  });

  testWidgets('register validates every field in Vietnamese', (tester) async {
    await tester.pumpHouseKeeper(auth: AuthSeed.none);
    await _register(
      tester,
      username: 'Có Dấu',
      displayName: '',
      password: '123',
      confirm: '1234',
    );
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Tên đăng nhập chưa hợp lệ'), findsOneWidget);
    expect(find.text('Không được để trống'), findsOneWidget);
    expect(find.text('Mật khẩu cần ít nhất 6 ký tự'), findsOneWidget);
    expect(find.text('Hai mật khẩu chưa khớp'), findsOneWidget);
  });

  testWidgets('logout → login page; wrong password shows an error', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    expect(find.text('Đang đăng nhập: $testUsername'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(HkBottomNav),
        matching: find.text('Thêm'),
      ),
    );
    await tester.settleDb();
    expect(find.text('Đang đăng nhập: $testUsername'), findsOneWidget);

    // Scroll the button clear of the bottom navigation bar.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Đăng xuất'));
    await tester.settleDb();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(HkBottomNav), findsNothing);

    await _login(tester, testUsername, 'sai-mat-khau');
    expect(find.text('Sai tên đăng nhập hoặc mật khẩu'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);

    await _login(tester, testUsername.toUpperCase(), testPassword);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('session is remembered across app restarts', (tester) async {
    // pumpHouseKeeper stores the session before the app starts, exactly as
    // a relaunch finds it on disk.
    await tester.pumpHouseKeeper();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('a second family member registers from the login page', (
    tester,
  ) async {
    await tester.pumpHouseKeeper(auth: AuthSeed.signedOut);
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.tap(find.text('Tạo tài khoản mới'));
    await tester.settleDb();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.text('Đã có tài khoản? Đăng nhập'), findsOneWidget);

    await _register(tester, username: testUsername, displayName: 'Trùng');
    expect(find.text('Tên đăng nhập này đã có trên máy'), findsOneWidget);

    await _register(tester, username: 'lan', displayName: 'Lan');
    expect(find.text('Chào buổi tối, Lan'), findsOneWidget);
    expect(find.text('Nhà của tôi'), findsOneWidget, reason: 'same household');

    await _logout(tester);
    await _login(tester, testUsername, testPassword);
    expect(find.text('Chào buổi tối, Tôi'), findsOneWidget);
  });

  testWidgets('golden: register page', (tester) async {
    await tester.pumpHouseKeeper(auth: AuthSeed.none);
    await expectLater(
      find.byType(RegisterScreen),
      matchesGoldenFile('goldens/register.png'),
    );
  });

  testWidgets('golden: login page with error', (tester) async {
    await tester.pumpHouseKeeper(auth: AuthSeed.signedOut);
    await _login(tester, testUsername, 'sai');
    await expectLater(
      find.byType(LoginScreen),
      matchesGoldenFile('goldens/login.png'),
    );
  });
}
