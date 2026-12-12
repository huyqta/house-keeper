import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/shell_scaffold.dart';
import 'package:housekeeper/features/ask/presentation/ask_screen.dart';
import 'package:housekeeper/features/capture/presentation/capture_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:housekeeper/features/settings/presentation/more_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Route paths (AI_GUIDE "Màn hình và điều hướng").
abstract final class Routes {
  static const home = '/home';
  static const ledger = '/ledger';
  static const ask = '/ask';
  static const more = '/more';
  static const capture = '/capture';
}

GoRouter createRouter({String initialLocation = Routes.home}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    routes: [
      // Four tabs keep their own navigation stacks.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.ledger,
                builder: (_, _) => const LedgerScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.ask, builder: (_, _) => const AskScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.more, builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),
      // Full-screen flows open above the shell.
      GoRoute(
        path: Routes.capture,
        parentNavigatorKey: rootKey,
        pageBuilder: (_, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const CaptureScreen(),
        ),
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});
