import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/providers.dart';

class _NavDestination {
  const _NavDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.location,
    required this.child,
  });

  static const double desktopBreakpoint = 840;

  final String location;
  final Widget child;

  List<_NavDestination> _destinations(bool isAdmin) {
    return [
      const _NavDestination(
        path: '/',
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
      ),
      const _NavDestination(
        path: '/geschiedenis',
        label: 'Geschiedenis',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
      ),
      const _NavDestination(
        path: '/fruit',
        label: 'Fruit',
        icon: Icons.apple_outlined,
        selectedIcon: Icons.apple,
      ),
      if (isAdmin)
        const _NavDestination(
          path: '/beheer',
          label: 'Beheer',
          icon: Icons.admin_panel_settings_outlined,
          selectedIcon: Icons.admin_panel_settings,
        ),
    ];
  }

  int _selectedIndex(List<_NavDestination> destinations) {
    final index = destinations.indexWhere((d) {
      if (d.path == '/') return location == '/';
      return location.startsWith(d.path);
    });
    return index >= 0 ? index : 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    final isAdmin = auth.member?.isAdmin ?? false;
    final destinations = _destinations(isAdmin);
    final selectedIndex = _selectedIndex(destinations);
    final brightness = Theme.of(context).brightness;
    final isDesktop = MediaQuery.sizeOf(context).width >= desktopBreakpoint;

    void onDestinationSelected(int index) {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      context.go(destinations[index].path);
    }

    final appBar = AppBar(
      title: Text(destinations[selectedIndex].label),
      actions: [
        IconButton(
          key: const Key('theme-toggle'),
          tooltip: brightness == Brightness.dark
              ? 'Lichte modus'
              : 'Donkere modus',
          icon: Icon(
            brightness == Brightness.dark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
          ),
          onPressed: () =>
              ref.read(themeModeProvider.notifier).toggle(brightness),
        ),
        IconButton(
          key: const Key('logout-button'),
          tooltip: 'Uitloggen',
          icon: const Icon(Icons.logout),
          onPressed: () => ref.read(authStateProvider.notifier).signOut(),
        ),
      ],
    );

    if (isDesktop) {
      return Scaffold(
        appBar: appBar,
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
