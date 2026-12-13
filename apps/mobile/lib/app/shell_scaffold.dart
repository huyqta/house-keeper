import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts the four tab branches above [HkBottomNav].
class ShellScaffold extends StatelessWidget {
  const new({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: HkBottomNav(
        current: HkTab.values[shell.currentIndex],
        onTabSelected: (tab) => shell.goBranch(
          tab.index,
          // Tapping the active tab returns to its root.
          initialLocation: tab.index == shell.currentIndex,
        ),
        onCapture: () => context.push(Routes.newEntry),
      ),
    );
  }
}
