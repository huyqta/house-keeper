import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';
import 'package:housekeeper/features/auth/presentation/auth_scaffold.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tạo tài khoản trên máy. Shown on first launch, and from the login page
/// for another family member.
class RegisterScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final household = ref.read(currentHouseholdProvider).requireValue;
      await ref
          .read(authRepositoryProvider)
          .register(
            householdId: household.id,
            username: _username.text,
            displayName: _displayName.text,
            password: _password.text,
          );
    } on Object catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final hasAccounts =
        ref.watch(authStateProvider).value?.hasAccounts ?? false;
    return AuthScaffold(
      title: l10n.registerTitle,
      subtitle: l10n.registerSubtitle,
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthFieldLabel(l10n.usernameLabel),
                TextFormField(
                  key: const Key('register-username'),
                  controller: _username,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.newUsername],
                  textInputAction: TextInputAction.next,
                  style: AppTextStyles.input,
                  decoration: InputDecoration(
                    helperText: l10n.usernameHelp,
                    helperMaxLines: 2,
                  ),
                  validator: (v) => Credentials.isValidUsername(v ?? '')
                      ? null
                      : l10n.usernameInvalid,
                ),
                const SizedBox(height: AppSpacing.m),
                AuthFieldLabel(l10n.displayNameLabel),
                TextFormField(
                  key: const Key('register-display-name'),
                  controller: _displayName,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  textInputAction: TextInputAction.next,
                  style: AppTextStyles.input,
                  decoration: InputDecoration(hintText: l10n.displayNameHint),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.nameRequired
                      : null,
                ),
                const SizedBox(height: AppSpacing.m),
                AuthFieldLabel(l10n.passwordLabel),
                PasswordField(
                  key: const Key('register-password'),
                  controller: _password,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: (v) => Credentials.isValidPassword(v ?? '')
                      ? null
                      : l10n.passwordTooShort(Credentials.minPasswordLength),
                ),
                const SizedBox(height: AppSpacing.m),
                AuthFieldLabel(l10n.passwordConfirmLabel),
                PasswordField(
                  key: const Key('register-confirm'),
                  controller: _confirm,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      v == _password.text ? null : l10n.passwordMismatch,
                  onSubmitted: _submit,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        Text(
          l10n.passwordRecoveryNote,
          style: AppTextStyles.caption.copyWith(color: hk.textSecondary),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.l),
          AuthErrorText(error),
        ],
        const SizedBox(height: AppSpacing.xl),
        HkPrimaryButton(
          label: l10n.registerAction,
          onPressed: _busy ? null : _submit,
        ),
        if (hasAccounts) ...[
          const SizedBox(height: AppSpacing.s),
          TextButton(
            onPressed: _busy ? null : () => context.go(Routes.login),
            child: Text(l10n.toLogin),
          ),
        ],
      ],
    );
  }
}
