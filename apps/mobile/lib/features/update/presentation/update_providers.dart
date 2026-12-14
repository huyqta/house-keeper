import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/features/update/data/update_repository.dart';
import 'package:housekeeper/features/update/domain/release.dart';
import 'package:meta/meta.dart';
import 'package:path_provider/path_provider.dart';

final appUpdatePlatformProvider = Provider<AppUpdatePlatform>(
  (_) => const ChannelUpdatePlatform(),
);

final updateRepositoryProvider = Provider<UpdateRepository>(
  (ref) => UpdateRepository(
    platform: ref.watch(appUpdatePlatformProvider),
    cacheDir: getTemporaryDirectory,
  ),
);

/// The installed version; `null` where in-app updates are not supported.
final installedVersionProvider = FutureProvider<AppVersion?>(
  (ref) => ref.watch(appUpdatePlatformProvider).installedVersion(),
);

/// How long the launch screen waits for GitHub before opening the app.
const launchCheckBudget = Duration(seconds: 5);

/// The check run once at launch. Never fails: offline, slow or unsupported
/// all mean "nothing to offer", so the app always opens.
final launchUpdateProvider = FutureProvider<ReleaseInfo?>((ref) async {
  try {
    final status = await ref
        .read(updateRepositoryProvider)
        .check()
        .timeout(launchCheckBudget);
    return status?.available;
  } on UpdateException {
    return null;
  } on TimeoutException {
    return null;
  }
});

/// The check behind Thêm → Cập nhật ứng dụng; errors are shown there.
final FutureProvider<UpdateStatus?> updateStatusProvider =
    FutureProvider.autoDispose<UpdateStatus?>(
      (ref) => ref.read(updateRepositoryProvider).check(),
    );

// ----------------------------------------------------------------- install

/// Where an update is between "Cập nhật" and the system installer.
@immutable
sealed class InstallState {
  const new();
}

final class InstallIdle extends InstallState {
  const new();
}

final class InstallDownloading extends InstallState {
  const new(this.progress);

  /// 0…1.
  final double progress;
}

/// Android showed "Install unknown apps"; installing resumes when the user
/// comes back.
final class InstallNeedsPermission extends InstallState {
  const new(this.apk);

  final File apk;
}

/// The system installer is open.
final class InstallStarted extends InstallState {
  const new();
}

final class InstallFailed extends InstallState {
  const new(this.code);

  final UpdateErrorCode code;
}

class UpdateInstaller extends Notifier<InstallState> {
  @override
  InstallState build() => const InstallIdle();

  bool get busy => state is InstallDownloading;

  /// Downloads [release] (checked against GitHub's size and SHA-256) and
  /// opens the installer.
  Future<void> start(ReleaseInfo release) async {
    if (busy) return;
    final repo = ref.read(updateRepositoryProvider);
    state = const InstallDownloading(0);
    try {
      var shown = 0;
      final apk = await repo.download(
        release,
        onProgress: (p) {
          // One rebuild per percent is plenty.
          final percent = (p * 100).floor();
          if (percent == shown || !ref.mounted) return;
          shown = percent;
          state = InstallDownloading(p);
        },
      );
      await _install(apk);
    } on UpdateException catch (e) {
      if (ref.mounted) state = InstallFailed(e.code);
    }
  }

  /// Call when the app returns to the foreground: finishes an install that
  /// waited for the "Install unknown apps" permission.
  Future<void> resumed() async {
    if (state case InstallNeedsPermission(:final apk)) {
      try {
        await _install(apk);
      } on UpdateException catch (e) {
        if (ref.mounted) state = InstallFailed(e.code);
      }
    }
  }

  Future<void> _install(File apk) async {
    final outcome = await ref.read(updateRepositoryProvider).install(apk);
    if (!ref.mounted) return;
    state = switch (outcome) {
      InstallOutcome.started => const InstallStarted(),
      InstallOutcome.needsPermission => InstallNeedsPermission(apk),
    };
  }
}

final updateInstallerProvider = NotifierProvider<UpdateInstaller, InstallState>(
  UpdateInstaller.new,
);
