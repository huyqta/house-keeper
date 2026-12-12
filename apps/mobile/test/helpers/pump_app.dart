import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/app.dart';
import 'package:housekeeper/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps [child] with the app theme and Vietnamese localisation.
Widget themed(Widget child, {double width = 390}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light(),
  locale: appLocale,
  localizationsDelegates: appLocalizationsDelegates,
  supportedLocales: const [appLocale],
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: width, child: child),
    ),
  ),
);

extension PumpApp on WidgetTester {
  Future<void> pumpThemed(Widget child, {Size surface = const Size(390, 200)}) {
    view
      ..physicalSize = surface * 2
      ..devicePixelRatio = 2;
    addTearDown(view.reset);
    return pumpWidget(themed(child, width: surface.width));
  }
}
