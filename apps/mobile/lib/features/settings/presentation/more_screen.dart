import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/features/ai_settings/data/ai_settings.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:housekeeper/features/household/domain/household.dart';
import 'package:housekeeper/features/update/presentation/update_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Thêm: menu of secondary features.
class MoreScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final household =
        ref.watch(householdProvider).value ??
        ref.watch(currentHouseholdProvider).requireValue;
    final account = ref.watch(authStateProvider).value?.account;
    final version = ref.watch(installedVersionProvider).value;

    Widget item(
      IconData icon,
      String title, {
      String? subtitle,
      VoidCallback? onTap,
    }) => ListTile(
      leading: Icon(icon, color: onTap == null ? hk.textSecondary : hk.primary),
      title: Text(
        title,
        style: AppTextStyles.rowTitle.copyWith(
          color: onTap == null ? hk.textSecondary : hk.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle ?? l10n.comingSoonShort,
        style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
      ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
      enabled: onTap != null,
      onTap: onTap,
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.l,
          AppSpacing.l,
          AppSpacing.l,
          AppSpacing.xxl,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Semantics(
              header: true,
              child: Text(
                l10n.moreTitle,
                style: AppTextStyles.title.copyWith(color: hk.textPrimary),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          HkCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                item(
                  Icons.home_outlined,
                  l10n.moreHousehold,
                  subtitle: l10n.moreHouseholdSubtitle(
                    household.name,
                    household.memberName,
                  ),
                  onTap: () => _editHousehold(context, ref, household),
                ),
                item(
                  Icons.category_outlined,
                  l10n.moreCategories,
                  subtitle: '',
                  onTap: () => context.push(Routes.categories),
                ),
                item(
                  Icons.auto_awesome_outlined,
                  l10n.moreAi,
                  subtitle: switch (ref.watch(aiSettingsProvider).value) {
                    AiSettings(isReady: true, :final model?) => l10n.moreAiOn(
                      model,
                    ),
                    _ => l10n.moreAiOff,
                  },
                  onTap: () => context.push(Routes.aiSettings),
                ),
                if (version != null)
                  item(
                    Icons.system_update_outlined,
                    l10n.moreUpdate,
                    subtitle: l10n.moreUpdateSubtitle(version.name),
                    onTap: () => context.push(Routes.update),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          HkCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                item(Icons.photo_library_outlined, l10n.moreAlbum),
                item(Icons.download_outlined, l10n.moreZalo),
                item(Icons.group_outlined, l10n.moreMembers),
                item(Icons.cloud_outlined, l10n.moreStorage),
                item(Icons.ios_share, l10n.moreExport),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          HkCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (account != null)
                  ListTile(
                    leading: Icon(Icons.person_outline, color: hk.primary),
                    title: Text(
                      l10n.moreAccount,
                      style: AppTextStyles.rowTitle.copyWith(
                        color: hk.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      l10n.moreAccountSubtitle(account.username),
                      style: AppTextStyles.caption.copyWith(
                        color: hk.textSecondary,
                      ),
                    ),
                  ),
                ListTile(
                  key: const Key('logout'),
                  leading: Icon(Icons.logout, color: hk.primary),
                  title: Text(
                    l10n.logout,
                    style: AppTextStyles.rowTitle.copyWith(
                      color: hk.textPrimary,
                    ),
                  ),
                  onTap: () => _logout(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(
            l10n.localDataNote,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
          ),
        ],
      ),
    );
  }

  Future<void> _editHousehold(
    BuildContext context,
    WidgetRef ref,
    LocalHousehold h,
  ) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _HouseholdDialog(household: h),
    );
    if (result == null) return;
    await ref
        .read(householdRepositoryProvider)
        .rename(
          householdId: h.id,
          householdName: result.$1,
          memberName: result.$2,
          memberId: h.memberId,
        );
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logoutConfirmTitle),
        content: Text(l10n.logoutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );
    // The router sends the user to /login once the session is gone.
    if (ok ?? false) await ref.read(authRepositoryProvider).logout();
  }
}

/// Owns its controllers so they outlive the dialog's closing animation.
class _HouseholdDialog extends StatefulWidget {
  const new({required this.household});

  final LocalHousehold household;

  @override
  State<_HouseholdDialog> createState() => _HouseholdDialogState();
}

class _HouseholdDialogState extends State<_HouseholdDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _household = TextEditingController(text: widget.household.name);
  late final _member = TextEditingController(text: widget.household.memberName);

  @override
  void dispose() {
    _household.dispose();
    _member.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? l10n.nameRequired : null;
    return AlertDialog(
      title: Text(l10n.editHousehold),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.m,
          children: [
            TextFormField(
              controller: _household,
              decoration: InputDecoration(labelText: l10n.householdNameLabel),
              validator: required,
            ),
            TextFormField(
              controller: _member,
              decoration: InputDecoration(labelText: l10n.memberNameLabel),
              validator: required,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              Navigator.pop(context, (
                _household.text.trim(),
                _member.text.trim(),
              ));
            }
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
