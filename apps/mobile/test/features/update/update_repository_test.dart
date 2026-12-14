import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/features/update/data/update_repository.dart';
import 'package:housekeeper/features/update/domain/release.dart';

import '../../helpers/fake_update.dart';

void main() {
  group('ReleaseInfo.fromGitHub', () {
    test('reads tag, APK, digest, date and notes', () {
      final r = ReleaseInfo.fromGitHub(releaseJson())!;
      expect(r.tag, 'v0.1.9');
      expect(r.version, '0.1.9');
      expect(r.build, 9);
      expect(r.apkSize, fakeApk.length);
      expect(r.apkSha256, sha256.convert(fakeApk).toString());
      expect(r.apkUrl.path, endsWith('/v0.1.9/HouseKeeper.apk'));
      expect(r.publishedAt, DateTime.utc(2026, 12, 14, 3).toLocal());
      expect(r.notes, [
        'Kiểm tra bản mới khi mở app',
        'Bỏ lintVital cho module plugin',
      ]);
    });

    test('rejects releases that cannot be installed', () {
      expect(ReleaseInfo.fromGitHub('nope'), isNull);
      expect(ReleaseInfo.fromGitHub(releaseJson(tag: 'dev-latest')), isNull);
      expect(ReleaseInfo.fromGitHub({...releaseJson(), 'draft': true}), isNull);
      expect(
        ReleaseInfo.fromGitHub({...releaseJson(), 'prerelease': true}),
        isNull,
      );
      expect(
        ReleaseInfo.fromGitHub({...releaseJson(), 'assets': <Object>[]}),
        isNull,
      );
    });

    test('no digest is allowed (older GitHub answers)', () {
      expect(
        ReleaseInfo.fromGitHub(releaseJson(digest: false))!.apkSha256,
        isNull,
      );
    });

    test('newer means a higher build number', () {
      final r = ReleaseInfo.fromGitHub(releaseJson(tag: 'v0.1.10'))!;
      expect(r.isNewerThan(const AppVersion(name: '0.1.9', build: 9)), isTrue);
      expect(
        r.isNewerThan(const AppVersion(name: '0.1.10', build: 10)),
        isFalse,
      );
      expect(
        r.isNewerThan(const AppVersion(name: '0.1.11', build: 11)),
        isFalse,
      );
    });
  });

  group('releaseNotes', () {
    test('only the "Có gì mới" section, prefixes removed, no repeats', () {
      const body = '''
Intro text
- not a change

## Có gì mới
- feat(capture)!: chụp hóa đơn
* fix: sửa lỗi lưu
- docs: sửa lỗi lưu
- Ghi chú thường

## Cài đặt
- Android: mở link
''';
      expect(releaseNotes(body), [
        'Chụp hóa đơn',
        'Sửa lỗi lưu',
        'Ghi chú thường',
      ]);
    });

    test('old releases without the section have no notes', () {
      expect(
        releaseNotes('Nhánh main, commit abc.\n\n- Android: ...'),
        isEmpty,
      );
    });

    test('is capped', () {
      final body =
          '## Có gì mới\n${[for (var i = 0; i < 20; i++) '- m$i'].join('\n')}';
      expect(releaseNotes(body, limit: 5), hasLength(5));
    });
  });

  group('UpdateRepository', () {
    late Directory cache;
    setUp(() => cache = Directory.systemTemp.createTempSync('hk_update'));
    tearDown(() => cache.deleteSync(recursive: true));

    test('check: a newer release is available', () async {
      final fake = FakeUpdate();
      final status = (await fake.repository(cache).check())!;
      expect(status.installed.build, 8);
      expect(status.available?.tag, 'v0.1.9');
    });

    test('check: up to date', () async {
      final fake = FakeUpdate(
        installed: const AppVersion(name: '0.1.9', build: 9),
      );
      expect((await fake.repository(cache).check())!.available, isNull);
    });

    test('check: unsupported platforms do not call GitHub', () async {
      final fake = FakeUpdate(installed: null);
      expect(await fake.repository(cache).check(), isNull);
      expect(fake.apiCalls, 0);
    });

    test('check: no release yet (404) is not an error', () async {
      final fake = FakeUpdate(status: 404);
      expect((await fake.repository(cache).check())!.available, isNull);
    });

    test('check: offline or GitHub errors are network errors', () async {
      for (final fake in [FakeUpdate(offline: true), FakeUpdate(status: 403)]) {
        await expectLater(
          fake.repository(cache).check(),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.code,
              'code',
              UpdateErrorCode.network,
            ),
          ),
        );
      }
    });

    test('download: verified file in cache/updates, progress to 1', () async {
      final fake = FakeUpdate();
      final repo = fake.repository(cache);
      final release = ReleaseInfo.fromGitHub(fake.release)!;
      final progress = <double>[];
      final apk = await repo.download(release, onProgress: progress.add);
      expect(apk.path, '${cache.path}/updates/HouseKeeper-v0.1.9.apk');
      expect(apk.readAsBytesSync(), fakeApk);
      expect(progress, isNotEmpty);
      expect(progress.last, 1);
      expect(progress, orderedEquals([...progress]..sort()));
      expect(Directory('${cache.path}/updates').listSync().map((f) => f.path), [
        apk.path,
      ], reason: 'no .part file left');
    });

    test('download: reuses a complete earlier download', () async {
      final fake = FakeUpdate();
      final repo = fake.repository(cache);
      final release = ReleaseInfo.fromGitHub(fake.release)!;
      await repo.download(release);
      await repo.download(release);
      expect(fake.downloads, 1);
    });

    test('download: removes APKs of older releases', () async {
      final old = File('${cache.path}/updates/HouseKeeper-v0.1.7.apk')
        ..createSync(recursive: true)
        ..writeAsStringSync('old');
      final fake = FakeUpdate();
      await fake
          .repository(cache)
          .download(ReleaseInfo.fromGitHub(fake.release)!);
      expect(old.existsSync(), isFalse);
    });

    test('download: wrong bytes are rejected and deleted', () async {
      for (final served in [
        fakeApk.sublist(1), // too short
        [...fakeApk.sublist(1), 0], // right size, wrong SHA-256
        [...fakeApk, 1, 2, 3], // too long
      ]) {
        final fake = FakeUpdate(download: served);
        await expectLater(
          fake
              .repository(cache)
              .download(ReleaseInfo.fromGitHub(fake.release)!),
          throwsA(
            isA<UpdateException>().having(
              (e) => e.code,
              'code',
              UpdateErrorCode.badFile,
            ),
          ),
        );
        expect(Directory('${cache.path}/updates').listSync(), isEmpty);
      }
    });

    test('download: offline is a network error, nothing left', () async {
      final fake = FakeUpdate();
      final release = ReleaseInfo.fromGitHub(fake.release)!;
      final offline = FakeUpdate(offline: true);
      await expectLater(
        offline.repository(cache).download(release),
        throwsA(isA<UpdateException>()),
      );
      expect(Directory('${cache.path}/updates').listSync(), isEmpty);
    });

    test('install hands the file to the platform', () async {
      final fake = FakeUpdate(outcomes: [InstallOutcome.needsPermission]);
      final repo = fake.repository(cache);
      final apk = await repo.download(ReleaseInfo.fromGitHub(fake.release)!);
      expect(await repo.install(apk), InstallOutcome.needsPermission);
      expect(fake.installs, [apk.path]);
    });
  });
}
