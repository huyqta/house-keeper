import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/auth/presentation/auth_scaffold.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Đăng nhập bằng tên đăng nhập + mật khẩu lưu trên máy.
class LoginScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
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
      await ref
          .read(authRepositoryProvider)
          .login(username: _username.text, password: _password.text);
      // The router redirects to /home once the session is stored.
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(l10n, e));
      _password.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? l10n.nameRequired : null;
    return AuthScaffold(
      title: l10n.loginTitle,
      subtitle: l10n.loginSubtitle,
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthFieldLabel(l10n.usernameLabel),
                TextFormField(
                  key: const Key('login-username'),
                  controller: _username,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  style: AppTextStyles.input,
                  validator: required,
                ),
                const SizedBox(height: AppSpacing.m),
                AuthFieldLabel(l10n.passwordLabel),
                PasswordField(
                  key: const Key('login-password'),
                  controller: _password,
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      (v == null || v.isEmpty) ? l10n.nameRequired : null,
                  onSubmitted: _submit,
                ),
              ],
            ),
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: AppSpacing.l),
          AuthErrorText(error),
        ],
        const SizedBox(height: AppSpacing.xl),
        HkPrimaryButton(
          label: l10n.loginAction,
          onPressed: _busy ? null : _submit,
        ),
        const SizedBox(height: AppSpacing.s),
        TextButton(
          onPressed: _busy ? null : () => context.go(Routes.register),
          child: Text(l10n.toRegister),
        ),
      ],
    );
  }
}
