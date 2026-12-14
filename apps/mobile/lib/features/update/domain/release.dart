import 'package:meta/meta.dart';

/// The installed app: `versionName` / `versionCode` from the platform.
@immutable
class AppVersion {
  const new({required this.name, required this.build});

  final String name;

  /// Android versionCode. CI sets it to the build's run number, the same
  /// number as the last part of the release tag (`v0.1.<run>`).
  final int build;

  @override
  bool operator ==(Object other) =>
      other is AppVersion && other.name == name && other.build == build;

  @override
  int get hashCode => Object.hash(name, build);

  @override
  String toString() => '$name ($build)';
}

/// One GitHub release that carries an installable APK.
@immutable
class ReleaseInfo {
  const new({
    required this.tag,
    required this.version,
    required this.build,
    required this.apkUrl,
    required this.apkSize,
    this.apkSha256,
    this.publishedAt,
    this.notes = const [],
    this.pageUrl,
  });

  /// Reads `GET /repos/{owner}/{repo}/releases/latest`. Returns `null` for
  /// a release without a `v<x.y.z>` tag or without `HouseKeeper.apk`, and
  /// for drafts / pre-releases, so a half-made release is never offered.
  static ReleaseInfo? fromGitHub(Object? json) {
    if (json is! Map) return null;
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final tag = json['tag_name'];
    if (tag is! String) return null;
    final match = _tagPattern.firstMatch(tag);
    if (match == null) return null;
    final assets = json['assets'];
    if (assets is! List) return null;
    final apk = assets.whereType<Map<dynamic, dynamic>>().where(
      (a) => a['name'] == apkAssetName,
    );
    if (apk.isEmpty) return null;
    final url = apk.first['browser_download_url'];
    final size = apk.first['size'];
    if (url is! String || size is! int || size <= 0) return null;
    final digest = apk.first['digest'];
    return ReleaseInfo(
      tag: tag,
      version: match.group(1)!,
      build: int.parse(match.group(2)!),
      apkUrl: Uri.parse(url),
      apkSize: size,
      apkSha256: digest is String && digest.startsWith('sha256:')
          ? digest.substring(7).toLowerCase()
          : null,
      publishedAt: DateTime.tryParse('${json['published_at']}')?.toLocal(),
      notes: releaseNotes(json['body'] is String ? json['body'] as String : ''),
      pageUrl: json['html_url'] is String
          ? Uri.tryParse(json['html_url'] as String)
          : null,
    );
  }

  static const apkAssetName = 'HouseKeeper.apk';

  /// `v0.1.12` → version `0.1.12`, build `12`.
  static final _tagPattern = RegExp(r'^v((?:\d+\.)*(\d+))$');

  final String tag;
  final String version;
  final int build;
  final Uri apkUrl;
  final int apkSize;

  /// Hex SHA-256 GitHub computed for the asset, when it reports one.
  final String? apkSha256;
  final DateTime? publishedAt;

  /// Bullet points from the "Có gì mới" section, cleaned for display.
  final List<String> notes;
  final Uri? pageUrl;

  bool isNewerThan(AppVersion installed) => build > installed.build;
}

/// The heading CI writes above the change list (see build.yml).
const whatsNewHeading = 'Có gì mới';

/// Bullets under `## Có gì mới`, without Conventional Commit prefixes:
/// `- feat(capture): chụp hóa đơn` → `Chụp hóa đơn`. At most [limit].
List<String> releaseNotes(String body, {int limit = 12}) {
  final notes = <String>[];
  var inSection = false;
  for (final raw in body.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('#')) {
      final heading = line.replaceFirst(RegExp('^#+'), '').trim();
      inSection = heading == whatsNewHeading;
      continue;
    }
    if (!inSection || !(line.startsWith('- ') || line.startsWith('* '))) {
      continue;
    }
    var text = line.substring(2).replaceFirst(_conventional, '').trim();
    if (text.isEmpty) continue;
    text = text[0].toUpperCase() + text.substring(1);
    if (!notes.contains(text)) notes.add(text);
    if (notes.length == limit) break;
  }
  return notes;
}

final _conventional = RegExp(r'^[a-z]+(\([^)]*\))?!?:\s*');
