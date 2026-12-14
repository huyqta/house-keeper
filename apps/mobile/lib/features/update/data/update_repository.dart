import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:housekeeper/core/net/http.dart';
import 'package:housekeeper/features/update/domain/release.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

/// GitHub repository whose releases carry the APK (public, no token).
/// Forks can point the app at their own releases with
/// `--dart-define=HK_UPDATE_REPO=owner/name`.
const updateRepo = String.fromEnvironment(
  'HK_UPDATE_REPO',
  defaultValue: 'huyqta/house-keeper',
);

enum UpdateErrorCode {
  /// No connection, timeout, GitHub unavailable or rate-limited.
  network,

  /// The download does not match the size / SHA-256 GitHub reported.
  badFile,

  /// The system refused to open the installer.
  installFailed,
}

class UpdateException implements Exception {
  const new(this.code, [this.detail]);

  final UpdateErrorCode code;
  final String? detail;

  @override
  String toString() =>
      'UpdateException(${code.name}${detail == null ? '' : ': $detail'})';
}

enum InstallOutcome {
  /// The system installer is on screen.
  started,

  /// Android opened "Install unknown apps" for HouseKeeper; once the user
  /// allows it, installing again works.
  needsPermission,
}

/// The installed version and the newest release (if any).
@immutable
class UpdateStatus {
  const new({required this.installed, this.latest});

  final AppVersion installed;
  final ReleaseInfo? latest;

  /// The newer release, or `null` when up to date.
  ReleaseInfo? get available =>
      latest != null && latest!.isNewerThan(installed) ? latest : null;
}

/// Native half (Android `MainActivity`).
abstract interface class AppUpdatePlatform {
  /// `null` where the app cannot update itself (iOS, desktop, tests).
  Future<AppVersion?> installedVersion();

  Future<InstallOutcome> install(String apkPath);
}

/// Talks to `MainActivity` over the `vn.housekeeper/app_update` channel.
/// Only Android installs APKs; elsewhere [installedVersion] is `null`.
class ChannelUpdatePlatform implements AppUpdatePlatform {
  const new();

  static const _channel = MethodChannel('vn.housekeeper/app_update');

  @override
  Future<AppVersion?> installedVersion() async {
    if (!Platform.isAndroid) return null;
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('version');
      final name = info?['name'];
      final code = info?['code'];
      if (name is! String || code is! int) return null;
      return AppVersion(name: name, build: code);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<InstallOutcome> install(String apkPath) async {
    try {
      final r = await _channel.invokeMethod<String>('install', {
        'path': apkPath,
      });
      return r == 'needs_permission'
          ? InstallOutcome.needsPermission
          : InstallOutcome.started;
    } on PlatformException catch (e) {
      throw UpdateException(UpdateErrorCode.installFailed, e.message);
    }
  }
}

/// Bytes of [url]; errors on a non-200 answer.
typedef ByteSource = Stream<List<int>> Function(Uri url);

/// `dart:io` download that follows GitHub's redirect to its file host and
/// fails if the connection stalls for 30 s.
Stream<List<int>> ioByteSource(Uri url) async* {
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..userAgent = 'HouseKeeper-app';
  try {
    final res = await (await client.getUrl(url)).close();
    if (res.statusCode != HttpStatus.ok) {
      throw HttpException('HTTP ${res.statusCode}', uri: url);
    }
    yield* res.timeout(const Duration(seconds: 30));
  } finally {
    client.close(force: true);
  }
}

class UpdateRepository {
  new({
    required this.platform,
    required this.cacheDir,
    HttpTransport? transport,
    ByteSource? bytes,
    this.repo = updateRepo,
  }) : _send = transport ?? ioTransport,
       _bytes = bytes ?? ioByteSource;

  final AppUpdatePlatform platform;
  final String repo;

  /// App cache folder (`getTemporaryDirectory` on the phone).
  final Future<Directory> Function() cacheDir;
  final HttpTransport _send;
  final ByteSource _bytes;

  /// `null` when this platform cannot update itself. Throws
  /// [UpdateException] (network) when GitHub cannot be reached.
  Future<UpdateStatus?> check() async {
    final installed = await platform.installedVersion();
    if (installed == null) return null;
    return UpdateStatus(installed: installed, latest: await latestRelease());
  }

  /// The release GitHub marks "latest"; `null` if there is none (404) or it
  /// has no usable APK.
  Future<ReleaseInfo?> latestRelease() async {
    final HttpResult res;
    try {
      res = await _send(
        'GET',
        Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
        const {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
          'User-Agent': 'HouseKeeper-app',
        },
        null,
      );
    } on IOException catch (e) {
      throw UpdateException(UpdateErrorCode.network, '$e');
    } on TimeoutException catch (e) {
      throw UpdateException(UpdateErrorCode.network, '$e');
    }
    if (res.status == HttpStatus.notFound) return null;
    if (res.status != HttpStatus.ok) {
      throw UpdateException(UpdateErrorCode.network, 'HTTP ${res.status}');
    }
    try {
      return ReleaseInfo.fromGitHub(jsonDecode(res.body));
    } on FormatException {
      return null;
    }
  }

  /// Downloads the APK into `<cache>/updates/` (the folder the Android
  /// FileProvider shares with the installer), removing older downloads.
  /// Reuses a complete earlier download of the same release.
  /// [onProgress] gets 0…1.
  Future<File> download(
    ReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = Directory(p.join((await cacheDir()).path, 'updates'));
    await dir.create(recursive: true);
    final target = File(p.join(dir.path, 'HouseKeeper-${release.tag}.apk'));
    await for (final f in dir.list()) {
      if (f is File && f.path != target.path) await f.delete();
    }
    if (target.existsSync() && await _matches(target, release)) {
      onProgress?.call(1);
      return target;
    }

    final part = File('${target.path}.part');
    final sink = part.openWrite();
    final digest = _DigestSink();
    final hasher = sha256.startChunkedConversion(digest);
    var received = 0;
    try {
      await for (final chunk in _bytes(release.apkUrl)) {
        sink.add(chunk);
        hasher.add(chunk);
        received += chunk.length;
        if (received > release.apkSize) break;
        onProgress?.call(received / release.apkSize);
      }
    } on IOException catch (e) {
      await _discard(sink, part);
      throw UpdateException(UpdateErrorCode.network, '$e');
    } on TimeoutException catch (e) {
      await _discard(sink, part);
      throw UpdateException(UpdateErrorCode.network, '$e');
    }
    await sink.close();
    hasher.close();

    final hash = digest.value.toString();
    if (received != release.apkSize ||
        (release.apkSha256 != null && hash != release.apkSha256)) {
      await part.delete();
      throw UpdateException(
        UpdateErrorCode.badFile,
        '$received/${release.apkSize} bytes, sha256 $hash',
      );
    }
    return await part.rename(target.path);
  }

  /// Hands the APK to the system installer. Android itself refuses an APK
  /// signed with a different key, so only our own builds can update us.
  Future<InstallOutcome> install(File apk) => platform.install(apk.path);

  static Future<bool> _matches(File f, ReleaseInfo r) async {
    if (await f.length() != r.apkSize) return false;
    if (r.apkSha256 == null) return true;
    return (await sha256.bind(f.openRead()).first).toString() == r.apkSha256;
  }

  static Future<void> _discard(IOSink sink, File part) async {
    try {
      await sink.close();
    } on IOException {
      // The file is removed below anyway.
    }
    if (part.existsSync()) await part.delete();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
