import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:housekeeper/core/net/http.dart';
import 'package:housekeeper/features/update/data/update_repository.dart';
import 'package:housekeeper/features/update/domain/release.dart';

/// Bytes standing in for a downloaded APK.
final List<int> fakeApk = utf8.encode('PK fake apk ' * 50);

/// A `releases/latest` answer like GitHub's.
Map<String, Object?> releaseJson({
  String tag = 'v0.1.9',
  List<int>? apk,
  String body = '''
## Có gì mới

- feat(update): kiểm tra bản mới khi mở app
- fix(android): bỏ lintVital cho module plugin

## Cài đặt

- Android: ...''',
  bool digest = true,
  String publishedAt = '2026-12-14T03:00:00Z',
}) {
  final bytes = apk ?? fakeApk;
  return {
    'tag_name': tag,
    'html_url': 'https://github.com/o/r/releases/tag/$tag',
    'draft': false,
    'prerelease': false,
    'published_at': publishedAt,
    'body': body,
    'assets': [
      {
        'name': 'HouseKeeper-unsigned.ipa',
        'size': 10,
        'browser_download_url': 'https://example.com/ipa',
      },
      {
        'name': 'HouseKeeper.apk',
        'size': bytes.length,
        'browser_download_url':
            'https://github.com/o/r/releases/download/$tag/HouseKeeper.apk',
        if (digest) 'digest': 'sha256:${sha256.convert(bytes)}',
      },
    ],
  };
}

/// Native side, GitHub API and download, all in memory.
class FakeUpdate implements AppUpdatePlatform {
  new({
    this.installed = const AppVersion(name: '0.1.8', build: 8),
    Map<String, Object?>? release,
    this.status = 200,
    this.offline = false,
    List<int>? download,
    List<InstallOutcome>? outcomes,
  }) : release = release ?? releaseJson(),
       download = download ?? fakeApk,
       outcomes = outcomes ?? [InstallOutcome.started];

  /// `null`: a platform without in-app updates.
  final AppVersion? installed;
  final Map<String, Object?> release;
  final int status;
  final bool offline;

  /// What the APK URL serves.
  final List<int> download;

  /// Answers to successive install calls (the last one repeats).
  final List<InstallOutcome> outcomes;

  final installs = <String>[];
  int apiCalls = 0;
  int downloads = 0;

  @override
  Future<AppVersion?> installedVersion() async => installed;

  @override
  Future<InstallOutcome> install(String apkPath) async {
    installs.add(apkPath);
    return outcomes[(installs.length - 1).clamp(0, outcomes.length - 1)];
  }

  Future<HttpResult> transport(
    String method,
    Uri url,
    Map<String, String> headers,
    String? body,
  ) async {
    apiCalls++;
    if (offline) throw const SocketException('offline');
    return (status: status, body: jsonEncode(release));
  }

  Stream<List<int>> bytes(Uri url) async* {
    downloads++;
    if (offline) throw const SocketException('offline');
    // Several chunks, so progress moves.
    const chunk = 100;
    for (var i = 0; i < download.length; i += chunk) {
      yield download.sublist(i, (i + chunk).clamp(0, download.length));
    }
  }

  UpdateRepository repository(Directory cache) => UpdateRepository(
    platform: this,
    cacheDir: () async => cache,
    transport: transport,
    bytes: bytes,
    repo: 'o/r',
  );
}
