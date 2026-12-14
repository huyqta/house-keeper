import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/app.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/theme/app_theme.dart';
import 'package:housekeeper/core/utils/password_hasher.dart';
import 'package:housekeeper/features/ai_settings/data/ai_settings.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/data/photo_files.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:housekeeper/features/update/presentation/update_providers.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'fake_update.dart';

/// Sign-in state the app starts in.
enum AuthSeed {
  /// First launch: no account yet (register page).
  none,

  /// An account exists but nobody is signed in (login page).
  signedOut,

  /// [testUsername] is signed in (the default).
  signedIn,
}

const testUsername = 'tester';
const testPassword = 'matkhau123';

/// Few iterations and no isolate: isolates need real async.
const fastHasher = PasswordHasher(iterations: 2, useIsolate: false);

/// A saved Gemini key + model, for `secrets:`.
const geminiReady = {
  'gemini_api_key': 'test-key-1234',
  'gemini_model': 'gemini-test-flash',
};

/// Default Gemini transport in screen tests: no network.
Future<HttpResult> offlineGemini(
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
) async => throw const SocketException('offline in tests');

/// Small distinct JPEGs, like photos from the camera.
Uint8List testPhoto([int shade = 200]) => img.encodeJpg(
  img.Image(width: 60, height: 80)..clear(img.ColorRgb8(shade, shade, 180)),
);

/// Returns queued photos instead of opening the camera or gallery.
class FakePhotoPicker implements PhotoPicker {
  new({List<Uint8List>? camera, List<Uint8List>? gallery})
    : cameraPhotos = camera ?? [testPhoto()],
      galleryPhotos = gallery ?? [testPhoto(120), testPhoto(60)];

  final List<Uint8List> cameraPhotos;
  final List<Uint8List> galleryPhotos;
  int cameraCalls = 0;

  @override
  Future<List<Uint8List>> camera() async {
    cameraCalls++;
    return cameraPhotos;
  }

  @override
  Future<List<Uint8List>> gallery() async => galleryPhotos;
}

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
    AuthSeed auth = AuthSeed.signedIn,
    double dpr = 2,
    Map<String, String>? secrets,
    PhotoPicker? picker,
    HttpTransport? gemini,
    FakeUpdate? update,
  }) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    view
      ..physicalSize = const Size(390, 844) * dpr
      ..devicePixelRatio = dpr;
    addTearDown(view.reset);

    final photoDir = Directory.systemTemp.createTempSync('hk_photos');
    addTearDown(() => photoDir.deleteSync(recursive: true));
    // Default: a platform without in-app updates (no GitHub call).
    final updates = update ?? FakeUpdate(installed: null);
    final cacheDir = Directory.systemTemp.createTempSync('hk_cache');
    addTearDown(() => cacheDir.deleteSync(recursive: true));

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
        passwordHasherProvider.overrideWithValue(fastHasher),
        secretStoreProvider.overrideWithValue(MemorySecretStore(secrets)),
        photoFilesProvider.overrideWithValue(PhotoFiles(() async => photoDir)),
        imagePrepProvider.overrideWithValue((b) async => prepareImage(b)),
        photoPickerProvider.overrideWithValue(picker ?? FakePhotoPicker()),
        geminiClientProvider.overrideWithValue(
          GeminiClient(transport: gemini ?? offlineGemini),
        ),
        appUpdatePlatformProvider.overrideWithValue(updates),
        updateRepositoryProvider.overrideWithValue(
          updates.repository(cacheDir),
        ),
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
      final household = await container.read(currentHouseholdProvider.future);
      if (auth != AuthSeed.none) {
        final repo = container.read(authRepositoryProvider);
        await repo.register(
          householdId: household.id,
          username: testUsername,
          displayName: household.memberName,
          password: testPassword,
        );
        if (auth == AuthSeed.signedOut) await repo.logout();
      }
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
