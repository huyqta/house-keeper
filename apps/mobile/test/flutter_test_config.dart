import 'dart:async';

import 'helpers/fonts.dart';

/// Runs before every test file: loads real fonts so goldens show
/// Be Vietnam Pro and Material icons instead of placeholder boxes.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await loadAppFonts();
  await testMain();
}
