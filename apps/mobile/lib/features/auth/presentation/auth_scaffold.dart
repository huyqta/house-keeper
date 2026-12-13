import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Onboarding-style page (mockup Storage.dc.html): eyebrow, 24/700 title,
/// 14px secondary description, then the form.
class AuthScaffold extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.children,
    super.key,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: hk.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            40,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            Text(
              l10n.authEyebrow,
              style: AppTextStyles.body.copyWith(
                fontSize: 13,
                color: hk.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTextStyles.title.copyWith(color: hk.textPrimary),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            Text(
              subtitle,
              style: AppTextStyles.body.copyWith(color: hk.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xl),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Label above a field, as in the entry form.
class AuthFieldLabel extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2),
    child: Text(
      text,
      style: AppTextStyles.label.copyWith(color: context.hk.textSecondary),
    ),
  );
}

/// Password field with a show/hide toggle.
class PasswordField extends StatefulWidget {
  const new({
    required this.controller,
    super.key,
    this.validator,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.autofillHints = const [AutofillHints.password],
  });

  final TextEditingController controller;
  final FormFieldValidator<String>? validator;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _obscure = true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      enableSuggestions: false,
      autocorrect: false,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      style: AppTextStyles.input,
      validator: widget.validator,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: InputDecoration(
        // Keeps the field as tall as the others; 44 px is still the minimum
        // touch target (AI_GUIDE accessibility).
        suffixIconConstraints: const BoxConstraints.tightFor(
          width: AppSizes.minTouch,
          height: AppSizes.minTouch,
        ),
        suffixIcon: IconButton(
          style: IconButton.styleFrom(
            minimumSize: const Size.square(AppSizes.minTouch),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          iconSize: 20,
          tooltip: _obscure ? l10n.showPassword : l10n.hidePassword,
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}

/// Inline error under the form, announced to screen readers.
class AuthErrorText extends StatelessWidget {
  const new(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: BoxDecoration(
          color: hk.attentionSoft,
          border: Border.all(color: hk.attentionBorder),
          borderRadius: BorderRadius.circular(AppRadius.input),
        ),
        child: Text(
          message,
          style: AppTextStyles.body.copyWith(color: hk.attentionText),
        ),
      ),
    );
  }
}

/// Vietnamese message for a failed sign-in or sign-up.
String authErrorMessage(AppLocalizations l10n, Object error) => switch (error) {
  AuthException(error: AuthError.invalidUsername) => l10n.usernameInvalid,
  AuthException(error: AuthError.usernameTaken) => l10n.usernameTaken,
  AuthException(error: AuthError.weakPassword) => l10n.passwordTooShort(
    Credentials.minPasswordLength,
  ),
  AuthException(error: AuthError.invalidCredentials) => l10n.invalidCredentials,
  _ => l10n.errorGeneric,
};
