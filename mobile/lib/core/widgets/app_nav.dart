import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../data/models/enums.dart';
import '../../features/auth/providers/auth_controller.dart';

/// Every tab of every role's bottom bar. A role only ever sees its own tabs
/// (see [navItemsFor]).
enum NavTab {
  // Customer
  home,
  services,
  bookings,
  garage,
  profile,
  // Driver
  jobs,
  history,
  earnings,
  // Everyone
  settings,
}

class NavItem {
  const NavItem(this.tab, this.label, this.icon, this.selectedIcon, this.route);

  final NavTab tab;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
}

const _settings = NavItem(
  NavTab.settings,
  'Settings',
  Icons.settings_outlined,
  Icons.settings,
  AppRoutes.settings,
);

/// The bottom-bar items a role is allowed to see, in order. Admins have none.
List<NavItem> navItemsFor(UserRole role) {
  switch (role) {
    case UserRole.customer:
      return const [
        NavItem(NavTab.home, 'Home', Icons.home_outlined, Icons.home,
            AppRoutes.customerHome),
        NavItem(NavTab.services, 'Services', Icons.grid_view_outlined,
            Icons.build_rounded, AppRoutes.browseServices),
        NavItem(NavTab.bookings, 'Bookings', Icons.event_note_outlined,
            Icons.event_note, AppRoutes.bookings),
        NavItem(NavTab.garage, 'My Garage', Icons.two_wheeler_outlined,
            Icons.two_wheeler, AppRoutes.vehicles),
        NavItem(NavTab.profile, 'Profile', Icons.person_outline, Icons.person,
            AppRoutes.profile),
      ];
    case UserRole.driver:
      return const [
        NavItem(NavTab.jobs, 'My Jobs', Icons.two_wheeler_outlined,
            Icons.two_wheeler, AppRoutes.driverHome),
        NavItem(NavTab.history, 'History', Icons.history, Icons.history,
            AppRoutes.driverHistory),
        NavItem(NavTab.earnings, 'Earnings', Icons.payments_outlined,
            Icons.payments, AppRoutes.driverEarnings),
        _settings,
      ];
    case UserRole.admin:
      // Admins use the sidebar / drawer (see AdminScaffold), not a bottom bar.
      return const [];
  }
}

/// The signed-in user's bottom navigation bar, to pass straight to
/// `Scaffold.bottomNavigationBar`. Null when nobody is signed in or [current]
/// is not one of the role's tabs (so a driver never gets a customer tab).
Widget? navFor(WidgetRef ref, NavTab current) {
  final role = ref.watch(authControllerProvider.select((s) => s.profile?.role));
  if (role == null) {
    return null;
  }
  final items = navItemsFor(role);
  if (!items.any((i) => i.tab == current)) {
    return null;
  }
  return AppBottomNav(items: items, current: current);
}

class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.items, required this.current});

  final List<NavItem> items;
  final NavTab current;

  @override
  Widget build(BuildContext context) {
    final selected = items.indexWhere((i) => i.tab == current);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bar = NavigationBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      selectedIndex: selected < 0 ? 0 : selected,
      onDestinationSelected: (index) {
        final item = items[index];
        if (item.tab != current) {
          context.go(item.route);
        }
      },
      destinations: [
        for (final item in items)
          NavigationDestination(
            key: ValueKey('nav-${item.tab.name}'),
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon),
            label: item.label,
          ),
      ],
    );
    // A white sheet with rounded top corners and a soft upward shadow, as in
    // the reference; the selected tab sits in a pale-blue pill.
    return DecoratedBox(
      key: const ValueKey('app-bottom-nav'),
      decoration: BoxDecoration(
        color: dark ? Theme.of(context).colorScheme.surfaceContainerLow : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x1A1D4ED8),
                  blurRadius: 18,
                  offset: Offset(0, -4),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: bar,
      ),
    );
  }
}
