import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/app/env.dart';
import 'package:material_ui/material_ui.dart';

/// Exposes the compile-time environment to the widget tree.
final appEnvProvider = Provider<AppEnv>((ref) => AppEnv.fromDefines());

/// Shared start-up path for `main.dart` (and future flavors).
///
/// Supabase initialisation is added in task #4 (auth); until then the app
/// runs fully offline with local data only.
Future<void> bootstrap(Widget Function() builder) async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ProviderScope(child: builder()));
}
