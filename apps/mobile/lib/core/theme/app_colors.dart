import 'package:material_ui/material_ui.dart';

/// Raw palette taken from the mockups (`docs/mockups/*.dc.html`).
///
/// Widgets must not use these constants directly: read colours through
/// [HkColors] (`context.hk`) so a dark theme can be added later.
abstract final class AppPalette {
  static const primary = Color(0xFF0F6B5C);
  static const primaryDark = Color(0xFF0A4F44);
  static const primarySoft = Color(0xFFE3F1EE);
  static const attention = Color(0xFFF2B544);
  static const attentionSoft = Color(0xFFFFF4DB);
  static const attentionBorder = Color(0xFFE9B44C);
  static const attentionText = Color(0xFF8A5A00);
  static const income = Color(0xFF1E6B30);
  static const background = Color(0xFFF6F7F4);
  static const surface = Color(0xFFFFFFFF);
  static const textPrimary = Color(0xFF1B1F1D);
  static const textSecondary = Color(0xFF5B635F);
  static const border = Color(0xFFDDE1DB);
  static const divider = Color(0xFFEEF0EC);
  static const cameraBg = Color(0xFF111413);

  /// Bottom navigation top border and thumbnail outlines (#E3E6E1 in mockups).
  static const outline = Color(0xFFE3E6E1);

  /// Text on the primary-coloured summary card (#CDE7E1 in mockups).
  static const onPrimaryMuted = Color(0xFFCDE7E1);

  /// Pending banner border (#F2D49A in Main mockup).
  static const attentionBannerBorder = Color(0xFFF2D49A);
}

/// Background / foreground pair for a category icon.
@immutable
class CategoryTone {
  const new({required this.background, required this.foreground});

  final Color background;
  final Color foreground;

  CategoryTone lerpTo(CategoryTone other, double t) => CategoryTone(
    background: Color.lerp(background, other.background, t)!,
    foreground: Color.lerp(foreground, other.foreground, t)!,
  );
}

/// Category colour families from AI_GUIDE "Design system".
enum CategoryToneKey { food, education, transport, income, utilities }

/// Semantic colour tokens exposed as a [ThemeExtension].
@immutable
class HkColors extends ThemeExtension<HkColors> {
  const new({
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.attention,
    required this.attentionSoft,
    required this.attentionBorder,
    required this.attentionText,
    required this.attentionBannerBorder,
    required this.income,
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.divider,
    required this.outline,
    required this.onPrimaryMuted,
    required this.cameraBg,
    required this.categoryTones,
  });

  static const light = HkColors(
    primary: AppPalette.primary,
    primaryDark: AppPalette.primaryDark,
    primarySoft: AppPalette.primarySoft,
    attention: AppPalette.attention,
    attentionSoft: AppPalette.attentionSoft,
    attentionBorder: AppPalette.attentionBorder,
    attentionText: AppPalette.attentionText,
    attentionBannerBorder: AppPalette.attentionBannerBorder,
    income: AppPalette.income,
    background: AppPalette.background,
    surface: AppPalette.surface,
    textPrimary: AppPalette.textPrimary,
    textSecondary: AppPalette.textSecondary,
    border: AppPalette.border,
    divider: AppPalette.divider,
    outline: AppPalette.outline,
    onPrimaryMuted: AppPalette.onPrimaryMuted,
    cameraBg: AppPalette.cameraBg,
    categoryTones: {
      CategoryToneKey.food: CategoryTone(
        background: Color(0xFFE3F1EE),
        foreground: Color(0xFF0A4F44),
      ),
      CategoryToneKey.education: CategoryTone(
        background: Color(0xFFDCE0F5),
        foreground: Color(0xFF2E3A7A),
      ),
      CategoryToneKey.transport: CategoryTone(
        background: Color(0xFFF1E4F3),
        foreground: Color(0xFF6B2E73),
      ),
      CategoryToneKey.income: CategoryTone(
        background: Color(0xFFE1F3E4),
        foreground: Color(0xFF1E6B30),
      ),
      CategoryToneKey.utilities: CategoryTone(
        background: Color(0xFFFFF4DB),
        foreground: Color(0xFF8A5A00),
      ),
    },
  );

  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color attention;
  final Color attentionSoft;
  final Color attentionBorder;
  final Color attentionText;
  final Color attentionBannerBorder;
  final Color income;
  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color divider;
  final Color outline;
  final Color onPrimaryMuted;
  final Color cameraBg;
  final Map<CategoryToneKey, CategoryTone> categoryTones;

  CategoryTone tone(CategoryToneKey key) => categoryTones[key]!;

  @override
  HkColors copyWith({Color? primary, Color? surface, Color? background}) =>
      HkColors(
        primary: primary ?? this.primary,
        primaryDark: primaryDark,
        primarySoft: primarySoft,
        attention: attention,
        attentionSoft: attentionSoft,
        attentionBorder: attentionBorder,
        attentionText: attentionText,
        attentionBannerBorder: attentionBannerBorder,
        income: income,
        background: background ?? this.background,
        surface: surface ?? this.surface,
        textPrimary: textPrimary,
        textSecondary: textSecondary,
        border: border,
        divider: divider,
        outline: outline,
        onPrimaryMuted: onPrimaryMuted,
        cameraBg: cameraBg,
        categoryTones: categoryTones,
      );

  @override
  HkColors lerp(HkColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return HkColors(
      primary: l(primary, other.primary),
      primaryDark: l(primaryDark, other.primaryDark),
      primarySoft: l(primarySoft, other.primarySoft),
      attention: l(attention, other.attention),
      attentionSoft: l(attentionSoft, other.attentionSoft),
      attentionBorder: l(attentionBorder, other.attentionBorder),
      attentionText: l(attentionText, other.attentionText),
      attentionBannerBorder: l(
        attentionBannerBorder,
        other.attentionBannerBorder,
      ),
      income: l(income, other.income),
      background: l(background, other.background),
      surface: l(surface, other.surface),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      border: l(border, other.border),
      divider: l(divider, other.divider),
      outline: l(outline, other.outline),
      onPrimaryMuted: l(onPrimaryMuted, other.onPrimaryMuted),
      cameraBg: l(cameraBg, other.cameraBg),
      categoryTones: {
        for (final key in CategoryToneKey.values)
          key: tone(key).lerpTo(other.tone(key), t),
      },
    );
  }
}

extension HkThemeX on BuildContext {
  /// Semantic colour tokens of the current theme.
  HkColors get hk => Theme.of(this).extension<HkColors>()!;
}
