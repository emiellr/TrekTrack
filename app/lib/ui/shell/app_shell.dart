import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/trektrack_wordmark.dart';
import 'editorial_layout.dart';

export 'editorial_layout.dart';
export '../widgets/trektrack_wordmark.dart';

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

  static const double desktopBreakpoint = EditorialLayout.desktopBreakpoint;
  static const double maxContentWidth = EditorialLayout.maxContentWidth;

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
    final palette = context.editorialPalette;
    final isDesktop = EditorialLayout.isDesktop(context);

    void onDestinationSelected(int index) {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      context.go(destinations[index].path);
    }

    void goHome() {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      context.go('/');
    }

    void openNewReceipt() {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      context.push('/bonnetje/nieuw');
    }

    final themeToggleButton = IconButton(
      key: const Key('theme-toggle'),
      tooltip: brightness == Brightness.dark ? 'Lichte modus' : 'Donkere modus',
      icon: Icon(
        brightness == Brightness.dark
            ? Icons.light_mode_outlined
            : Icons.dark_mode_outlined,
      ),
      onPressed: () => ref.read(themeModeProvider.notifier).toggle(brightness),
    );

    final logoutButton = IconButton(
      key: const Key('logout-button'),
      tooltip: 'Uitloggen',
      icon: const Icon(Icons.logout),
      onPressed: () => ref.read(authStateProvider.notifier).signOut(),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: palette.canvas,
        body: Column(
          children: [
            _DesktopEditorialHeader(
              destinations: destinations,
              selectedIndex: selectedIndex,
              onDestinationSelected: onDestinationSelected,
              onWordmarkTap: goHome,
              onNewReceiptTap: openNewReceipt,
              themeToggleButton: themeToggleButton,
              logoutButton: logoutButton,
            ),
            Expanded(
              child: EditorialContentColumn(
                key: const Key('desktop-content-column'),
                child: child,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 12,
        title: TrekTrackWordmark(
          key: const Key('app-wordmark'),
          fontSize: 21,
          onTap: goHome,
        ),
        actions: [
          themeToggleButton,
          logoutButton,
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: palette.border,
          ),
        ),
      ),
      body: child,
      bottomNavigationBar: DecoratedBox(
        key: const Key('mobile-bottom-nav-border'),
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(
            top: BorderSide(color: palette.border, width: 1),
          ),
        ),
        child: NavigationBar(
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
      ),
    );
  }
}

class _DesktopEditorialHeader extends StatelessWidget {
  const _DesktopEditorialHeader({
    required this.destinations,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onWordmarkTap,
    required this.onNewReceiptTap,
    required this.themeToggleButton,
    required this.logoutButton,
  });

  final List<_NavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onWordmarkTap;
  final VoidCallback onNewReceiptTap;
  final Widget themeToggleButton;
  final Widget logoutButton;

  @override
  Widget build(BuildContext context) {
    final palette = context.editorialPalette;

    return DecoratedBox(
      key: const Key('desktop-editorial-header'),
      decoration: BoxDecoration(
        color: palette.canvas,
        border: Border(
          bottom: BorderSide(color: palette.border, width: 1),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  TrekTrackWordmark(
                    key: const Key('app-wordmark'),
                    fontSize: 22,
                    onTap: onWordmarkTap,
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < destinations.length; i++) ...[
                              _DesktopNavLink(
                                label: destinations[i].label,
                                selected: i == selectedIndex,
                                onTap: () => onDestinationSelected(i),
                              ),
                              if (i < destinations.length - 1)
                                const SizedBox(width: 4),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    key: const Key('new-receipt-button'),
                    onPressed: onNewReceiptTap,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nieuw bonnetje'),
                    style: AppButtonStyles.primary(context).copyWith(
                      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
                        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      ),
                      minimumSize: const WidgetStatePropertyAll<Size>(
                        Size(0, 40),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  themeToggleButton,
                  logoutButton,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopNavLink extends StatelessWidget {
  const _DesktopNavLink({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.editorialPalette;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      selected: selected,
      button: true,
      child: TextButton(
        onPressed: onTap,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll<double>(0),
          shadowColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
          surfaceTintColor:
              const WidgetStatePropertyAll<Color>(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
          shape: const WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder()),
          padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          ),
          minimumSize: const WidgetStatePropertyAll<Size>(Size(0, 38)),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (selected) return palette.warmCream;
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.pressed)) {
              return palette.ink.withValues(alpha: 0.06);
            }
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (selected ||
                states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return palette.ink;
            }
            return palette.inkMuted;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusRing, width: 2);
            }
            return BorderSide.none;
          }),
          textStyle: WidgetStatePropertyAll<TextStyle?>(
            textTheme.labelLarge?.copyWith(
              fontFamily: AppTypography.fontFamily,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
