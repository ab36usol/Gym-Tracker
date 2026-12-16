import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/constants/layout.dart';
import 'package:gym_tracker/core/platform/window_controller.dart';
import 'package:gym_tracker/core/router/app_routes.dart';
import 'package:material_ui/material_ui.dart';

/// Responsive navigation shell:
/// width < [Breakpoints.compact] -> bottom [NavigationBar] (phone layout),
/// otherwise -> [NavigationRail].
///
/// Debug builds on desktop: Ctrl+Alt+M (or the rail button) toggles the window
/// between phone size (400x850) and desktop size.
class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) => navigationShell.goBranch(
    index,
    // Tapping the active tab again returns to the branch's root.
    initialLocation: index == navigationShell.currentIndex,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final windowController = ref.watch(windowControllerProvider);
    final showDebugResize = kDebugMode && windowController.canResize;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < Breakpoints.compact;

        Future<void> toggleWindowSize() => windowController.setSize(
          compact ? DebugWindowSizes.desktop : DebugWindowSizes.phone,
        );

        final Widget scaffold = compact
            ? Scaffold(
                body: navigationShell,
                bottomNavigationBar: NavigationBar(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _onSelect,
                  destinations: [
                    for (final d in appDestinations)
                      NavigationDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.selectedIcon),
                        label: d.label,
                      ),
                  ],
                ),
              )
            : Scaffold(
                body: Row(
                  children: [
                    NavigationRail(
                      selectedIndex: navigationShell.currentIndex,
                      onDestinationSelected: _onSelect,
                      labelType: NavigationRailLabelType.all,
                      trailing: showDebugResize
                          ? Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: IconButton(
                                tooltip:
                                    'Debug: Handy-Größe 400×850 (Strg+Alt+M)',
                                icon: const Icon(Icons.phone_android),
                                onPressed: toggleWindowSize,
                              ),
                            )
                          : null,
                      destinations: [
                        for (final d in appDestinations)
                          NavigationRailDestination(
                            icon: Icon(d.icon),
                            selectedIcon: Icon(d.selectedIcon),
                            label: Text(d.label),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(child: navigationShell),
                  ],
                ),
              );

        if (!showDebugResize) return scaffold;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.keyM,
              control: true,
              alt: true,
            ): () =>
                unawaited(toggleWindowSize()),
          },
          child: Focus(autofocus: true, child: scaffold),
        );
      },
    );
  }
}
