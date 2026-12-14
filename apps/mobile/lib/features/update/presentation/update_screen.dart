import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/update/data/update_repository.dart';
import 'package:housekeeper/features/update/domain/release.dart';
import 'package:housekeeper/features/update/presentation/update_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The first thing the app shows: while the launch check runs, a splash;
/// if a newer build exists, its details with "Cập nhật" / "Để sau";
/// otherwise (or after "Để sau") [child], i.e. sign-in or the home screen.
class LaunchUpdateGate extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LaunchUpdateGate> createState() => _LaunchUpdateGateState();
}

class _LaunchUpdateGateState extends ConsumerState<LaunchUpdateGate> {
  var _later = false;

  @override
  Widget build(BuildContext context) {
    if (_later) return widget.child;
    final check = ref.watch(launchUpdateProvider);
    if (check.isLoading) {
      return const Material(key: Key('update-checking'), child: _Splash());
    }
    final release = check.value;
    if (release == null) return widget.child;
    final installed = ref.watch(installedVersionProvider).value;
    return Material(
      color: context.hk.background,
      child: SafeArea(
        child: UpdatePanel(
          release: release,
          installed: installed,
          onLater: () => setState(() => _later = true),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return ColoredBox(
      color: hk.background,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.l,
          children: [
            Text(
              l10n.appTitle,
              style: AppTextStyles.title.copyWith(color: hk.primary),
            ),
            CircularProgressIndicator(color: hk.primary),
            Text(
              l10n.updateChecking,
              style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thêm → Cập nhật ứng dụng: checks on demand.
class UpdateCheckScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final status = ref.watch(updateStatusProvider);
    Widget message(String text, {bool retry = false}) => Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.l,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: hk.textSecondary),
            ),
            if (retry)
              TextButton(
                onPressed: () => ref.invalidate(updateStatusProvider),
                child: Text(l10n.retry),
              ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.updateScreenTitle)),
      body: switch (status) {
        AsyncValue(isLoading: true) => const HkLoadingView(),
        AsyncValue(hasError: true) => message(
          l10n.updateCheckFailed,
          retry: true,
        ),
        AsyncValue(value: null) => message(l10n.updateUnsupported),
        AsyncValue(value: final UpdateStatus s) => switch (s.available) {
          final release? => UpdatePanel(
            release: release,
            installed: s.installed,
          ),
          null => message(l10n.updateUpToDate(s.installed.name), retry: true),
        },
      },
    );
  }
}

/// Release details and the install button.
class UpdatePanel extends ConsumerStatefulWidget {
  const new({
    required this.release,
    required this.installed,
    this.onLater,
    super.key,
  });

  final ReleaseInfo release;
  final AppVersion? installed;

  /// Shows "Để sau" (launch screen only).
  final VoidCallback? onLater;

  @override
  ConsumerState<UpdatePanel> createState() => _UpdatePanelState();
}

class _UpdatePanelState extends ConsumerState<UpdatePanel> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // After "Install unknown apps" the user comes back here: carry on.
    _lifecycle = AppLifecycleListener(
      onResume: () =>
          unawaited(ref.read(updateInstallerProvider.notifier).resumed()),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final release = widget.release;
    final state = ref.watch(updateInstallerProvider);
    final downloading = state is InstallDownloading;

    final status = switch (state) {
      InstallIdle() => null,
      InstallDownloading(:final progress) => l10n.updateDownloading(
        (progress * 100).floor(),
      ),
      InstallNeedsPermission() => l10n.updateNeedsPermission,
      InstallStarted() => l10n.updateInstallerOpened,
      InstallFailed(code: UpdateErrorCode.network) => l10n.updateNetworkError,
      InstallFailed(code: UpdateErrorCode.badFile) => l10n.updateBadFile,
      InstallFailed(code: UpdateErrorCode.installFailed) =>
        l10n.updateInstallFailed,
    };

    final published = release.publishedAt;
    final size = NumberFormat('#,##0.0', 'vi').format(release.apkSize / 1e6);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            children: [
              const SizedBox(height: AppSpacing.xxl),
              Icon(Icons.system_update, size: 56, color: hk.primary),
              const SizedBox(height: AppSpacing.l),
              Semantics(
                header: true,
                child: Text(
                  l10n.updateTitle,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title.copyWith(color: hk.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(
                l10n.updateVersion(release.version),
                key: const Key('update-version'),
                textAlign: TextAlign.center,
                style: AppTextStyles.heading.copyWith(color: hk.primary),
              ),
              if (widget.installed case final installed?) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  l10n.updateInstalled(installed.name),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: hk.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                published == null
                    ? l10n.updateSize(size)
                    : l10n.updatePublished(DateVi.full(published), size),
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xxl),
              HkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.s,
                  children: [
                    Text(
                      l10n.updateWhatsNew,
                      style: AppTextStyles.rowTitle.copyWith(
                        color: hk.textPrimary,
                      ),
                    ),
                    if (release.notes.isEmpty)
                      Text(
                        l10n.updateNoNotes,
                        style: AppTextStyles.body.copyWith(
                          color: hk.textSecondary,
                        ),
                      )
                    else
                      for (final note in release.notes)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.s,
                          children: [
                            Text(
                              '•',
                              style: AppTextStyles.body.copyWith(
                                color: hk.primary,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                note,
                                style: AppTextStyles.body.copyWith(
                                  color: hk.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Text(
                l10n.updateDataKept,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.s,
            AppSpacing.screen,
            AppSpacing.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.s,
            children: [
              if (state case InstallDownloading(:final progress))
                LinearProgressIndicator(
                  value: progress,
                  color: hk.primary,
                  backgroundColor: hk.primarySoft,
                ),
              if (status != null)
                Text(
                  status,
                  key: const Key('update-status'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: state is InstallFailed
                        ? Theme.of(context).colorScheme.error
                        : hk.textSecondary,
                  ),
                ),
              HkPrimaryButton(
                key: const Key('update-install'),
                label: l10n.updateNow,
                onPressed: downloading
                    ? null
                    : () => unawaited(
                        ref
                            .read(updateInstallerProvider.notifier)
                            .start(release),
                      ),
              ),
              if (widget.onLater case final onLater?)
                TextButton(
                  key: const Key('update-later'),
                  onPressed: downloading ? null : onLater,
                  child: Text(l10n.updateLater),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
