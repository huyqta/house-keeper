import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts the four tab branches above [HkBottomNav].
class ShellScaffold extends ConsumerStatefulWidget {
  const new({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<ShellScaffold> createState() => _ShellScaffoldState();
}

class _ShellScaffoldState extends ConsumerState<ShellScaffold> {
  @override
  void initState() {
    super.initState();
    // Read photos left in the queue (taken offline or before a key was
    // added) once the signed-in app is showing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(analysisRunnerProvider).run());
    });
  }

  StatefulNavigationShell get shell => widget.shell;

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
        onCapture: () => context.push(Routes.capture),
      ),
    );
  }
}
