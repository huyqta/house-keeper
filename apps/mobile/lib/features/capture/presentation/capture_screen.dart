import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

// Camera-screen colours from mockup Capture.dc.html.
const _bg = Color(0xFF111413);
const _frame = Color(0xFFF2B544);
const _muted = Color(0xFFB9BFBA);
const _glass = Color(0x1FFFFFFF);

/// Chụp hóa đơn (/capture). The system camera and photo picker do the
/// capturing; this page picks the document kind and hands photos on.
class CaptureScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  KindHint _hint = KindHint.receipt;
  var _busy = false;

  Future<void> _take(Future<List<Uint8List>> Function() pick) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final photos = await pick();
    if (photos.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      final results = await ref.read(captureActionProvider)(photos, _hint);
      if (!mounted) return;
      final ids = [for (final r in results) r.entryId];
      if (results.every((r) => r.duplicate)) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.captureDuplicate)));
      }
      context.pushReplacement(Routes.review(ids));
    } on ImagePrepException {
      messenger.showSnackBar(SnackBar(content: Text(l10n.captureUnreadable)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final picker = ref.watch(photoPickerProvider);
    final aiReady = ref.watch(aiSettingsProvider).value?.isReady ?? true;

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      _RoundButton(
                        icon: Icons.close,
                        tooltip: l10n.close,
                        onPressed: () => context.pop(),
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.captureTitle,
                            textAlign: TextAlign.center,
                            style: AppTextStyles.heading.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSizes.minTouch),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.l),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final (hint, label) in [
                        (KindHint.receipt, l10n.captureKindReceipt),
                        (KindHint.transfer, l10n.captureKindTransfer),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.s),
                          child: _KindChip(
                            label: label,
                            selected: _hint == hint,
                            onTap: () => setState(() => _hint = hint),
                          ),
                        ),
                    ],
                  ),
                ),
                const Expanded(child: _Viewfinder()),
                if (!aiReady)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _NoKeyNotice(
                      onAddKey: () => context.push(Routes.aiSettings),
                    ),
                  )
                else
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x8C000000),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        l10n.captureHint,
                        style: AppTextStyles.body.copyWith(
                          fontSize: 13,
                          color: const Color(0xFFE9ECE8),
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(40, 16, 40, 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Labelled(
                        label: l10n.captureGallery,
                        child: _SquareButton(
                          key: const Key('capture-gallery'),
                          icon: Icons.photo_library_outlined,
                          tooltip: l10n.captureGallery,
                          onPressed: () => _take(picker.gallery),
                        ),
                      ),
                      _Shutter(
                        tooltip: l10n.captureShutter,
                        onPressed: () => _take(picker.camera),
                      ),
                      _Labelled(
                        label: l10n.captureManual,
                        child: _RoundButton(
                          key: const Key('capture-manual'),
                          icon: Icons.edit_outlined,
                          tooltip: l10n.captureManual,
                          size: 56,
                          onPressed: () =>
                              context.pushReplacement(Routes.newEntry),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_busy)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0xB3000000),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: AppSpacing.l,
                    children: [
                      const CircularProgressIndicator(color: _frame),
                      Text(
                        l10n.captureProcessing,
                        style: AppTextStyles.body.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _KindChip extends StatelessWidget {
  const new({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? Colors.white : _glass,
      borderRadius: BorderRadius.circular(AppRadius.chip),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: AppTextStyles.label.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? _bg : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Amber corner frame with a receipt sketch, as in the mockup.
class _Viewfinder extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: 310 / 420,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Stack(
          children: [
            for (final a in [
              Alignment.topLeft,
              Alignment.topRight,
              Alignment.bottomLeft,
              Alignment.bottomRight,
            ])
              Align(alignment: a, child: _Corner(a)),
            Center(
              child: Icon(
                Icons.receipt_long_outlined,
                size: 96,
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Corner extends StatelessWidget {
  const new(this.alignment);

  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: _frame, width: 4);
    const r = Radius.circular(14);
    final top = alignment.y < 0;
    final left = alignment.x < 0;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        border: Border(
          top: top ? side : BorderSide.none,
          bottom: top ? BorderSide.none : side,
          left: left ? side : BorderSide.none,
          right: left ? BorderSide.none : side,
        ),
        borderRadius: BorderRadius.only(
          topLeft: top && left ? r : Radius.zero,
          topRight: top && !left ? r : Radius.zero,
          bottomLeft: !top && left ? r : Radius.zero,
          bottomRight: !top && !left ? r : Radius.zero,
        ),
      ),
    );
  }
}

class _NoKeyNotice extends StatelessWidget {
  const new({required this.onAddKey});

  final VoidCallback onAddKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: hk.attentionSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.captureNoKey,
              style: AppTextStyles.body.copyWith(
                fontSize: 13,
                color: hk.attentionText,
              ),
            ),
          ),
          TextButton(
            onPressed: onAddKey,
            child: Text(
              l10n.captureAddKey,
              style: TextStyle(color: hk.attentionText),
            ),
          ),
        ],
      ),
    );
  }
}

class _Labelled extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.s,
    children: [
      child,
      ExcludeSemantics(
        child: Text(
          label,
          style: AppTextStyles.caption.copyWith(color: _muted),
        ),
      ),
    ],
  );
}

class _RoundButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
    this.size = AppSizes.minTouch,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: _glass,
        foregroundColor: Colors.white,
      ),
      icon: Icon(icon),
    ),
  );
}

class _SquareButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 56,
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFF3A3F3C),
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x99FFFFFF), width: 2),
        ),
      ),
      icon: Icon(icon),
    ),
  );
}

class _Shutter extends StatelessWidget {
  const new({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        key: const Key('capture-shutter'),
        onTap: onPressed,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    ),
  );
}
