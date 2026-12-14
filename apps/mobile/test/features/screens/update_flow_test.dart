import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/features/auth/presentation/login_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/update/data/update_repository.dart';
import 'package:housekeeper/features/update/domain/release.dart';
import 'package:housekeeper/features/update/presentation/update_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_update.dart';
import '../../helpers/pump_app.dart';

extension on WidgetTester {
  /// Downloads write real files: give them real time.
  Future<void> settleIo() async {
    for (var i = 0; i < 20; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await pump(const Duration(milliseconds: 50));
    }
    await settleDb();
  }

  Future<void> lifecycle(List<AppLifecycleState> states) async {
    states.forEach(binding.handleAppLifecycleStateChanged);
    await settleIo();
  }
}

void main() {
  testWidgets('a newer build is shown first, with notes and both buttons', (
    tester,
  ) async {
    final update = FakeUpdate();
    await tester.pumpHouseKeeper(update: update);

    expect(find.byType(UpdatePanel), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
    expect(find.text('Có bản cập nhật mới'), findsOneWidget);
    expect(find.text('Phiên bản 0.1.9'), findsOneWidget);
    expect(find.text('Bạn đang dùng 0.1.8'), findsOneWidget);
    expect(find.textContaining('Phát hành 14/12/2026'), findsOneWidget);
    expect(find.text('Kiểm tra bản mới khi mở app'), findsOneWidget);
    expect(find.text('Bỏ lintVital cho module plugin'), findsOneWidget);
    expect(find.byKey(const Key('update-install')), findsOneWidget);
    expect(update.apiCalls, 1);
  });

  testWidgets('"Để sau" opens the app (signed in → home)', (tester) async {
    await tester.pumpHouseKeeper(update: FakeUpdate());
    await tester.tap(find.byKey(const Key('update-later')));
    await tester.settleDb();
    expect(find.byType(UpdatePanel), findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('"Để sau" opens the app (signed out → login)', (tester) async {
    await tester.pumpHouseKeeper(
      update: FakeUpdate(),
      auth: AuthSeed.signedOut,
    );
    await tester.tap(find.byKey(const Key('update-later')));
    await tester.settleDb();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('up to date → straight to the app', (tester) async {
    await tester.pumpHouseKeeper(
      update: FakeUpdate(installed: const AppVersion(name: '0.1.9', build: 9)),
      auth: AuthSeed.signedOut,
    );
    expect(find.byType(UpdatePanel), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('offline → straight to the app', (tester) async {
    await tester.pumpHouseKeeper(update: FakeUpdate(offline: true));
    expect(find.byType(UpdatePanel), findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('"Cập nhật" downloads, checks and opens the installer', (
    tester,
  ) async {
    final update = FakeUpdate();
    await tester.pumpHouseKeeper(update: update);
    await tester.tap(find.byKey(const Key('update-install')));
    await tester.settleIo();

    expect(update.downloads, 1);
    expect(update.installs, hasLength(1));
    expect(update.installs.single, endsWith('/updates/HouseKeeper-v0.1.9.apk'));
    expect(find.textContaining('Đã mở trình cài đặt'), findsOneWidget);
  });

  testWidgets('needs "install unknown apps": continues after returning', (
    tester,
  ) async {
    final update = FakeUpdate(
      outcomes: [InstallOutcome.needsPermission, InstallOutcome.started],
    );
    await tester.pumpHouseKeeper(update: update);
    await tester.tap(find.byKey(const Key('update-install')));
    await tester.settleIo();
    expect(find.textContaining('Cho phép từ nguồn này'), findsOneWidget);
    expect(update.installs, hasLength(1));

    // The user leaves for Settings and comes back.
    await tester.lifecycle([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(update.installs, hasLength(2));
    expect(update.downloads, 1, reason: 'the same file is installed');
    expect(find.textContaining('Đã mở trình cài đặt'), findsOneWidget);
  });

  testWidgets('a corrupted download is reported, not installed', (
    tester,
  ) async {
    final update = FakeUpdate(download: fakeApk.sublist(3));
    await tester.pumpHouseKeeper(update: update);
    await tester.tap(find.byKey(const Key('update-install')));
    await tester.settleIo();
    expect(update.installs, isEmpty);
    expect(find.text('Tệp tải về bị lỗi. Hãy thử lại.'), findsOneWidget);
  });

  testWidgets('Thêm → Cập nhật ứng dụng shows the version and checks', (
    tester,
  ) async {
    await tester.pumpHouseKeeper(
      update: FakeUpdate(installed: const AppVersion(name: '0.1.9', build: 9)),
    );
    await tester.tap(find.text('Thêm').last);
    await tester.settleDb();
    expect(find.text('Phiên bản 0.1.9'), findsOneWidget);
    await tester.tap(find.text('Cập nhật ứng dụng'));
    await tester.settleDb();
    expect(find.text('Bạn đang dùng bản mới nhất (0.1.9).'), findsOneWidget);
  });

  testWidgets('no update item where the app cannot update itself', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.text('Thêm').last);
    await tester.settleDb();
    expect(find.text('Cập nhật ứng dụng'), findsNothing);
  });

  testWidgets('golden: update screen at launch', (tester) async {
    await tester.pumpHouseKeeper(update: FakeUpdate());
    await expectLater(
      find.byType(UpdatePanel),
      matchesGoldenFile('goldens/update.png'),
    );
  });
}
