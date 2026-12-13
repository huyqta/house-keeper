import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/ai_settings/data/ai_settings.dart';
import 'package:housekeeper/features/auth/presentation/auth_scaffold.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/presentation/capture_labels.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Đọc hóa đơn bằng AI (/more/ai): the user's own Gemini key (BYOK).
class AiSettingsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends ConsumerState<AiSettingsScreen> {
  final _key = TextEditingController();
  var _editing = false;
  var _busy = false;
  String? _error;
  String? _ok;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (_key.text.trim().isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _ok = null;
    });
    try {
      await ref.read(aiSettingsProvider.notifier).saveKey(_key.text);
      final model = ref.read(aiSettingsProvider).value?.model ?? '';
      _key.clear();
      setState(() {
        _editing = false;
        _ok = l10n.aiKeyOk(model);
      });
      ref.invalidate(availableModelsProvider);
    } on GeminiException catch (e) {
      setState(() => _error = l10n.aiError(e.code.name));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.aiKeyRemoveTitle),
        content: Text(l10n.aiKeyRemoveBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.aiKeyRemove),
          ),
        ],
      ),
    );
    if (ok ?? false) {
      await ref.read(aiSettingsProvider.notifier).clear();
      setState(() => _ok = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    return Scaffold(
      backgroundColor: hk.background,
      appBar: AppBar(
        backgroundColor: hk.background,
        title: Text(l10n.aiSettingsTitle),
      ),
      body: HkAsyncView(
        value: ref.watch(aiSettingsProvider),
        data: (settings) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              l10n.aiSettingsIntro,
              style: AppTextStyles.body.copyWith(color: hk.textSecondary),
            ),
            const SizedBox(height: AppSpacing.l),
            if (settings.apiKey == null || _editing)
              ..._keyForm(l10n, hk)
            else
              _CurrentKey(
                settings: settings,
                onChange: () => setState(() => _editing = true),
                onRemove: _remove,
              ),
            if (_ok case final ok?) ...[
              const SizedBox(height: AppSpacing.m),
              Row(
                spacing: 6,
                children: [
                  Icon(Icons.check_circle_outline, color: hk.primaryDark),
                  Expanded(
                    child: Text(
                      ok,
                      style: AppTextStyles.body.copyWith(color: hk.primaryDark),
                    ),
                  ),
                ],
              ),
            ],
            if (_error case final error?) ...[
              const SizedBox(height: AppSpacing.m),
              AuthErrorText(error),
            ],
            const SizedBox(height: AppSpacing.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.s,
              children: [
                Icon(Icons.lock_outline, size: 18, color: hk.textSecondary),
                Expanded(
                  child: Text(
                    l10n.aiPrivacyNote,
                    style: AppTextStyles.caption.copyWith(
                      color: hk.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _keyForm(AppLocalizations l10n, HkColors hk) => [
    SelectableText(
      l10n.aiSettingsGetKey,
      style: AppTextStyles.body.copyWith(color: hk.textPrimary),
    ),
    const SizedBox(height: AppSpacing.m),
    AuthFieldLabel(l10n.aiKeyLabel),
    PasswordField(
      key: const Key('ai-key'),
      controller: _key,
      autofillHints: const [],
      textInputAction: TextInputAction.done,
      onSubmitted: _save,
    ),
    const SizedBox(height: AppSpacing.l),
    HkPrimaryButton(
      key: const Key('ai-key-save'),
      label: l10n.aiKeySave,
      onPressed: _busy ? null : _save,
    ),
    if (_busy) ...[
      const SizedBox(height: AppSpacing.m),
      const LinearProgressIndicator(),
    ],
  ];
}

class _CurrentKey extends ConsumerWidget {
  const new({
    required this.settings,
    required this.onChange,
    required this.onRemove,
  });

  final AiSettings settings;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final models = ref.watch(availableModelsProvider).value ?? const [];
    final current = settings.model;
    final options = {...models, ?current}.toList()..sort();
    return HkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.m,
        children: [
          Text(
            l10n.aiKeyCurrent(settings.keyHint ?? ''),
            style: AppTextStyles.rowTitle.copyWith(color: hk.textPrimary),
          ),
          DropdownButtonFormField<String>(
            key: const Key('ai-model'),
            initialValue: current,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.aiModelLabel),
            items: [
              for (final m in options)
                DropdownMenuItem(value: m, child: Text(m)),
            ],
            onChanged: (m) {
              if (m == null) return;
              unawaited(ref.read(aiSettingsProvider.notifier).setModel(m));
            },
          ),
          Row(
            spacing: AppSpacing.s,
            children: [
              Expanded(
                child: HkSecondaryButton(
                  label: l10n.aiKeyChange,
                  onPressed: onChange,
                ),
              ),
              Expanded(
                child: HkSecondaryButton(
                  label: l10n.aiKeyRemove,
                  onPressed: onRemove,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
