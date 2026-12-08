import 'package:flutter/material.dart';

import '../../../app/router/app_routes.dart';

/// How a destination opens.
enum AdminNavAction {
  /// Replace the current admin screen (top-level section).
  go,

  /// Open on top, so Back returns to the admin screen (Admin Profile).
  push,

  /// Ask "Sign out?" and end the session.
  signOut,
}

/// Every destination reachable from the admin sidebar and the More menu.
///
enum AdminSection {
  dashboard('Dashboard', Icons.dashboard_outlined, Icons.dashboard,
      AppRoutes.adminHome),
  bookings('Bookings', Icons.receipt_long_outlined, Icons.receipt_long,
      AppRoutes.adminBookings),
  drivers('Drivers', Icons.badge_outlined, Icons.badge, AppRoutes.adminDrivers),
  customers('Customers', Icons.groups_outlined, Icons.groups,
      AppRoutes.adminCustomers),
  services(
      'Services', Icons.build_outlined, Icons.build, AppRoutes.adminServices),
  coupons('Coupons', Icons.local_offer_outlined, Icons.local_offer,
      AppRoutes.adminCoupons),
  banners('Banners', Icons.view_carousel_outlined, Icons.view_carousel,
      AppRoutes.adminBanners),
  reviews('Reviews', Icons.star_outline, Icons.star, AppRoutes.adminReviews),
  areas('Service Areas', Icons.location_on_outlined, Icons.location_on,
      AppRoutes.adminAreas),
  availability('Availability', Icons.event_available_outlined,
      Icons.event_available, AppRoutes.adminAvailability),
  garage('Garage Details', Icons.storefront_outlined, Icons.storefront,
      AppRoutes.settingsGarage),
  payments('Payments', Icons.account_balance_wallet_outlined,
      Icons.account_balance_wallet, AppRoutes.adminPayments),
  analytics('Revenue Analytics', Icons.insights_outlined, Icons.insights,
      AppRoutes.adminAnalytics),
  refunds('Refunds', Icons.assignment_return_outlined, Icons.assignment_return,
      AppRoutes.adminRefunds),
  reports('Reports', Icons.assessment_outlined, Icons.assessment,
      AppRoutes.adminReports),
  notifications('Notifications', Icons.notifications_outlined,
      Icons.notifications, AppRoutes.adminNotifications),
  settings(
      'Settings', Icons.settings_outlined, Icons.settings, AppRoutes.settings),
  profile('Admin Profile', Icons.account_circle_outlined, Icons.account_circle,
      AppRoutes.profile,
      action: AdminNavAction.push),
  logout('Logout', Icons.logout, Icons.logout, '',
      action: AdminNavAction.signOut);

  const AdminSection(
    this.label,
    this.icon,
    this.selectedIcon,
    this.route, {
    this.action = AdminNavAction.go,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;
  final AdminNavAction action;
}

/// The groups of the sidebar and of the More menu, in order.
const List<(String, List<AdminSection>)> adminNavGroups = [
  ('Overview', [AdminSection.dashboard]),
  (
    'Operations',
    [AdminSection.bookings, AdminSection.drivers, AdminSection.customers]
  ),
  (
    'Catalogue & Marketing',
    [
      AdminSection.services,
      AdminSection.coupons,
      AdminSection.banners,
      AdminSection.reviews,
    ]
  ),
  (
    'Business Setup',
    [
      AdminSection.areas,
      AdminSection.availability,
      AdminSection.garage,
    ]
  ),
  (
    'Finance & Reports',
    [
      AdminSection.payments,
      AdminSection.analytics,
      AdminSection.refunds,
      AdminSection.reports,
    ]
  ),
  (
    'System',
    [
      AdminSection.notifications,
      AdminSection.settings,
      AdminSection.profile,
      AdminSection.logout,
    ]
  ),
];

/// True when [path] is one of the top-level admin screens drawn inside
/// `AdminScaffold` (dashboard, bookings, ..., settings). Those lay themselves out
/// for wide windows (a full sidebar), so the app does not narrow them. Every other
/// page (a booking, a form, a customer's own screens) keeps the readable width.
bool isAdminShellPath(String path) => AdminSection.values.any(
      (s) => s.action == AdminNavAction.go && s.route == path,
    );

/// The four sections with their own bottom-bar tab; every other section lives
/// behind "More".
const List<AdminSection> adminBottomTabs = [
  AdminSection.dashboard,
  AdminSection.bookings,
  AdminSection.drivers,
  AdminSection.services,
];

/// The fixed bottom navigation of the phone layout: four sections and More.
/// A section without a tab of its own (Coupons, Payments...) highlights More.
class AdminBottomNav extends StatelessWidget {
  const AdminBottomNav({
    super.key,
    required this.section,
    required this.onSelect,
    required this.onMore,
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSelect;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final tab = adminBottomTabs.indexOf(section);
    final selected = tab < 0 ? adminBottomTabs.length : tab;
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: NavigationBar(
        key: const ValueKey('admin-bottom-nav'),
        selectedIndex: selected,
        onDestinationSelected: (index) {
          if (index == adminBottomTabs.length) {
            onMore();
          } else {
            onSelect(adminBottomTabs[index]);
          }
        },
        destinations: [
          for (final s in adminBottomTabs)
            NavigationDestination(
              key: ValueKey('admin-tab-${s.name}'),
              icon: Icon(s.icon),
              selectedIcon: Icon(s.selectedIcon),
              label: s.label,
            ),
          const NavigationDestination(
            key: ValueKey('admin-tab-more'),
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

/// Opens the More menu: every management screen that has no bottom tab, in the
/// sidebar's groups. [onSelect] runs after the sheet has closed.
Future<void> showAdminMoreSheet(
  BuildContext context, {
  required AdminSection current,
  required ValueChanged<AdminSection> onSelect,
}) async {
  final picked = await showModalBottomSheet<AdminSection>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.88,
    ),
    builder: (_) => _MoreMenu(current: current),
  );
  if (picked != null) onSelect(picked);
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.current});

  final AdminSection current;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('admin-more-menu'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
          child: Text('More', style: textTheme.titleLarge),
        ),
        for (final (label, sections) in adminNavGroups)
          if (sections.any((s) => !adminBottomTabs.contains(s))) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
              child: Text(
                label.toUpperCase(),
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final s
                      in sections.where((s) => !adminBottomTabs.contains(s)))
                    _MoreTile(section: s, selected: s == current),
                ],
              ),
            ),
          ],
      ],
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.section, required this.selected});

  final AdminSection section;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final danger = section.action == AdminNavAction.signOut;
    final color = danger
        ? scheme.error
        : (selected ? scheme.primary : scheme.onSurfaceVariant);
    return Semantics(
      selected: selected,
      child: ListTile(
        key: ValueKey('more-${section.name}'),
        selected: selected,
        selectedTileColor: scheme.primaryContainer,
        leading:
            Icon(selected ? section.selectedIcon : section.icon, color: color),
        title: Text(
          section.label,
          style: TextStyle(
            color: danger ? scheme.error : (selected ? scheme.primary : null),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        trailing: danger ? null : const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).pop(section),
      ),
    );
  }
}
