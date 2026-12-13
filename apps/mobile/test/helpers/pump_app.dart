import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/app.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Fixed "now" for screen tests: 12/12/2026 19:00 (matches the mockups).
final testNow = DateTime(2026, 12, 12, 19);

/// Wraps [child] with the app theme and Vietnamese localisation.
Widget themed(Widget child, {double width = 390}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light(),
  locale: appLocale,
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: const [appLocale],
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: width, child: child),
    ),
  ),
);

extension PumpApp on WidgetTester {
  Future<void> pumpThemed(Widget child, {Size surface = const Size(390, 200)}) {
    view
      ..physicalSize = surface * 2
      ..devicePixelRatio = 2;
    addTearDown(view.reset);
    return pumpWidget(themed(child, width: surface.width));
  }

  /// Boots the whole app on a 390×844 phone with an in-memory database.
  /// [seed] runs against the database before the first frame.
  Future<AppDatabase> pumpHouseKeeper({
    Future<void> Function(ProviderContainer c)? seed,
    double dpr = 2,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    view
      ..physicalSize = const Size(390, 844) * dpr
      ..devicePixelRatio = dpr;
    addTearDown(view.reset);

    // Synchronous stream teardown avoids pending timers in widget tests.
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        clockProvider.overrideWithValue(() => testNow),
      ],
    );
    // The in-memory database is not closed: closing it from a widget test
    // deadlocks between the fake-async and real zones. Unmounting cancels
    // all stream subscriptions; the database is garbage-collected.
    addTearDown(() async {
      await pumpWidget(const SizedBox());
      container.dispose();
    });
    await runAsync(() async {
      await container.read(currentHouseholdProvider.future);
      await seed?.call(container);
    });
    await pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HouseKeeperApp(),
      ),
    );
    await settleDb();
    return db;
  }

  /// Lets Drift streams deliver (real async), then settles the UI.
  Future<void> settleDb() async {
    for (var i = 0; i < 3; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await pump();
    }
    // Fail fast instead of hanging if something animates forever.
    await pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 10),
    );
  }
}
