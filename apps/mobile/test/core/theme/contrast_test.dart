import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  const c = HkColors.light;

  // Text/background pairs used by the design system (AI_GUIDE: ≥ 4.5:1).
  final pairs = <String, (Color, Color)>{
    'textPrimary / background': (c.textPrimary, c.background),
    'textPrimary / surface': (c.textPrimary, c.surface),
    'textSecondary / surface': (c.textSecondary, c.surface),
    'textSecondary / background': (c.textSecondary, c.background),
    'primary (active tab) / surface': (c.primary, c.surface),
    'surface on primary (button)': (c.surface, c.primary),
    'onPrimaryMuted on primary card': (c.onPrimaryMuted, c.primary),
    'primaryDark / primarySoft': (c.primaryDark, c.primarySoft),
    'attentionText / surface': (c.attentionText, c.surface),
    'attentionText / attentionSoft': (c.attentionText, c.attentionSoft),
    'textPrimary / attentionSoft': (c.textPrimary, c.attentionSoft),
    'textPrimary / attention (badge)': (c.textPrimary, c.attention),
    'income / surface': (c.income, c.surface),
    'surface / textPrimary (selected chip)': (c.surface, c.textPrimary),
    for (final key in CategoryToneKey.values)
      'category ${key.name}': (c.tone(key).foreground, c.tone(key).background),
  };

  for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
    test('contrast ≥ 4.5: $name', () {
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
    });
  }
}
