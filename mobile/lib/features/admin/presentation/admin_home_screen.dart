import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../data/models/admin_management.dart';
import '../../../data/models/booking.dart';
import '../../../data/models/dashboard.dart';
import '../../../data/models/enums.dart';
import '../../auth/providers/auth_controller.dart';
import '../../booking/presentation/booking_widgets.dart';
import '../providers/admin_providers.dart';
import 'admin_hero_carousel.dart';
import 'admin_home_banner.dart';
import 'admin_scaffold.dart';

/// The admin dashboard: a welcome line, a promotional banner, real figures from
/// the server (bookings per status, revenue, active drivers), quick actions and
/// the newest bookings. Every management screen is in the sidebar, not
/// repeated here.
class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(adminDashboardProvider);
    ref.invalidate(adminRecentBookingsProvider);
    ref.invalidate(adminRevenueTrendProvider);
    await Future.wait([
      ref.read(adminDashboardProvider.future).then((_) {}, onError: (_) {}),
      ref
          .read(adminRecentBookingsProvider.future)
          .then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    final dashboard = ref.watch(adminDashboardProvider);
    final recent = ref.watch(adminRecentBookingsProvider);

    final breakdown = _Panel(
      title: 'Booking Status Breakdown',
      child: AsyncView<AdminDashboard>(
        value: dashboard,
        loading: const _PanelLoading(),
        onRetry: () => ref.invalidate(adminDashboardProvider),
        builder: (data) => _StatusBreakdown(data: data),
      ),
    );
    final recentList = _RecentBookingsSection(recent: recent);
    final revenueOverview = _Panel(
      title: 'Revenue Overview',
      action: const _AllTimeChip(),
      child: AsyncView<AdminDashboard>(
        value: dashboard,
        loading: const _PanelLoading(),
        onRetry: () => ref.invalidate(adminDashboardProvider),
        builder: (data) => _RevenueOverview(data: data),
      ),
    );
    const quick = _Panel(title: 'Quick Actions', child: _QuickActions());

    return AdminScaffold(
      section: AdminSection.dashboard,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final width = constraints.maxWidth - 32;
              final totalRevenue =
                  _TotalRevenueCard(dashboard: dashboard, ref: ref);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  _WelcomeRow(
                    // The name only, never the e-mail address.
                    who: (profile?.fullName?.trim().isNotEmpty ?? false)
                        ? profile!.fullName!.trim()
                        : 'Admin',
                  ),
                  const SizedBox(height: 16),
                  const AdminHeroCarousel(),
                  const SizedBox(height: 16),
                  _StatCards(dashboard: dashboard, width: width),
                  const SizedBox(height: 12),
                  totalRevenue,
                  const SizedBox(height: 16),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(children: [
                            revenueOverview,
                            const SizedBox(height: 16),
                            recentList,
                          ]),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: Column(children: [
                            quick,
                            const SizedBox(height: 16),
                            const AdminHomeBanner(),
                            const SizedBox(height: 16),
                            breakdown,
                          ]),
                        ),
                      ],
                    )
                  else ...[
                    revenueOverview,
                    const SizedBox(height: 16),
                    quick,
                    const SizedBox(height: 16),
                    const AdminHomeBanner(),
                    const SizedBox(height: 20),
                    recentList,
                    const SizedBox(height: 16),
                    breakdown,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// "Welcome back," with the admin's name, and the Admin role pill.
class _WelcomeRow extends StatelessWidget {
  const _WelcomeRow({required this.who});

  final String who;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Welcome back,', style: textTheme.titleMedium),
              Text(
                who,
                key: const ValueKey('admin-welcome-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const StatusBadge(
          label: 'Admin',
          tone: BadgeTone.warning,
          icon: Icons.workspace_premium,
        ),
      ],
    );
  }
}

/// A titled white card.
class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.child, this.action});

  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                if (action != null) action!,
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _PanelLoading extends StatelessWidget {
  const _PanelLoading();

  @override
  Widget build(BuildContext context) => const SizedBox(
        height: 96,
        child: Center(child: CircularProgressIndicator()),
      );
}

/// The dashboard's figures cover every booking so far, which this says.
class _AllTimeChip extends StatelessWidget {
  const _AllTimeChip();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      'All time',
      key: const ValueKey('revenue-range'),
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: scheme.primary,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

// ---- figures --------------------------------------------------------------------------

class _StatCards extends ConsumerWidget {
  const _StatCards({required this.dashboard, required this.width});

  final AsyncValue<AdminDashboard> dashboard;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = width >= 900 ? 4 : 2;
    const gap = 12.0;
    final cardWidth = (width - gap * (columns - 1)) / columns;
    final scheme = Theme.of(context).colorScheme;

    return dashboard.when(
      skipLoadingOnRefresh: true,
      loading: () => Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < 4; i++)
            SizedBox(
              key: ValueKey('stat-loading-$i'),
              width: cardWidth,
              height: 104,
              child: const SkeletonBox(height: 104, radius: 16),
            ),
        ],
      ),
      error: (error, _) => Card(
        margin: EdgeInsets.zero,
        child: ErrorView(
          message: errorMessage(error),
          onRetry: () => ref.invalidate(adminDashboardProvider),
        ),
      ),
      data: (data) {
        Widget card(String key, String label, String value, IconData icon,
                Color color, VoidCallback onTap) =>
            SizedBox(
              width: cardWidth,
              child: _StatCard(
                key: ValueKey(key),
                label: label,
                value: value,
                icon: icon,
                color: color,
                onTap: onTap,
              ),
            );
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            card(
                'stat-total',
                'Total Bookings',
                '${data.total}',
                Icons.event_available_outlined,
                scheme.primary,
                () => context.go(AppRoutes.adminBookings)),
            card(
                'stat-pending',
                'Pending',
                '${data.pending}',
                Icons.hourglass_empty,
                scheme.tertiary,
                () => context.go(AppRoutes.adminBookings)),
            card(
                'stat-completed',
                'Completed',
                '${data.completed}',
                Icons.check_circle_outline,
                scheme.secondary,
                () => context.go(AppRoutes.adminBookings)),
            card(
                'stat-drivers',
                'Active Drivers',
                '${data.activeDrivers}',
                Icons.badge_outlined,
                scheme.primary,
                () => context.go(AppRoutes.adminDrivers)),
          ],
        );
      },
    );
  }
}

/// A rounded icon tile in a soft tint of [color].
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, this.size = 40});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size * 0.52, color: color),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _IconTile(icon: icon, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child:
                          Text(label, style: textTheme.bodyMedium, maxLines: 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The net revenue so far, with a small chart of the last seven days.
class _TotalRevenueCard extends StatelessWidget {
  const _TotalRevenueCard({required this.dashboard, required this.ref});

  final AsyncValue<AdminDashboard> dashboard;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    // Nothing to show until the figures arrive; the stat cards above already
    // show the loading and error states.
    final data = dashboard.valueOrNull;
    if (data == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final trend = ref.watch(adminRevenueTrendProvider).valueOrNull;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('stat-revenue'),
        onTap: () => context.go(AppRoutes.adminPayments),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              _IconTile(
                  icon: Icons.account_balance_wallet_outlined,
                  color: scheme.primary,
                  size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total Revenue', style: textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatMoney(data.revenueNet),
                        style: textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              if (trend != null && trend.any((p) => p.net > 0)) ...[
                const SizedBox(width: 8),
                _Sparkbars(points: trend),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One bar per day, the newest darkest. Purely a glance at the week's shape;
/// the exact figures are on Revenue Analytics.
class _Sparkbars extends StatelessWidget {
  const _Sparkbars({required this.points});

  final List<RevenuePoint> points;

  static const double _height = 54;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tallest = points.fold<double>(0, (m, p) => p.net > m ? p.net : m);
    return Semantics(
      label: 'Net revenue for the last ${points.length} days',
      excludeSemantics: true,
      child: SizedBox(
        key: const ValueKey('revenue-sparkbars'),
        height: _height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < points.length; i++)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Container(
                  width: 10,
                  height: tallest <= 0
                      ? 6
                      : 6 +
                          (_height - 6) * (points[i].net / tallest).clamp(0, 1),
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(
                      alpha: 0.25 + 0.75 * (i + 1) / points.length,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---- status breakdown -----------------------------------------------------------------

const _statusOrder = [
  BookingStatus.pendingPayment,
  BookingStatus.confirmed,
  BookingStatus.assigned,
  BookingStatus.onTheWay,
  BookingStatus.inProgress,
  BookingStatus.completed,
  BookingStatus.cancelled,
];

Color _toneColor(BuildContext context, BadgeTone tone) {
  final scheme = Theme.of(context).colorScheme;
  switch (tone) {
    case BadgeTone.success:
      return scheme.secondary;
    case BadgeTone.warning:
      return scheme.tertiary;
    case BadgeTone.danger:
      return scheme.error;
    case BadgeTone.info:
    case BadgeTone.neutral:
      return scheme.primary;
  }
}

class _StatusBreakdown extends StatelessWidget {
  const _StatusBreakdown({required this.data});

  final AdminDashboard data;

  @override
  Widget build(BuildContext context) {
    if (data.total == 0) {
      return const _Empty(
        key: ValueKey('breakdown-empty'),
        icon: Icons.bar_chart,
        message: 'No bookings yet. The breakdown appears with the first one.',
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        for (final status in _statusOrder)
          Padding(
            key: ValueKey('status-row-${status.apiValue}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(bookingStatusLabel(status),
                          style: textTheme.bodyMedium),
                    ),
                    Text('${data.count(status)}', style: textTheme.titleSmall),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value: data.count(status) / data.total,
                    color: _toneColor(context, bookingStatusTone(status)),
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ---- recent bookings ------------------------------------------------------------------

/// "Recent Bookings" with View All, then one card per booking.
class _RecentBookingsSection extends ConsumerWidget {
  const _RecentBookingsSection({required this.recent});

  final AsyncValue<List<Booking>> recent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text('Recent Bookings',
                    style: textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800)),
              ),
            ),
            TextButton.icon(
              key: const ValueKey('view-all-bookings'),
              onPressed: () => context.go(AppRoutes.adminBookings),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.arrow_forward, size: 18),
              label: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        AsyncView<List<Booking>>(
          value: recent,
          loading: const _PanelLoading(),
          onRetry: () => ref.invalidate(adminRecentBookingsProvider),
          builder: (items) => _RecentBookings(items: items),
        ),
      ],
    );
  }
}

class _RecentBookings extends StatelessWidget {
  const _RecentBookings({required this.items});

  final List<Booking> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Card(
        margin: EdgeInsets.zero,
        child: _Empty(
          key: ValueKey('recent-empty'),
          icon: Icons.receipt_long_outlined,
          message: 'No bookings yet.',
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _BookingCard(booking: items[i]),
        ],
      ],
    );
  }
}

/// The vehicle on a booking ("Honda Activa 6G"), or the service when the
/// booking was made without one.
String _vehicleName(Booking b) {
  final name = [b.vehicleMake, b.vehicleModel]
      .whereType<String>()
      .where((part) => part.isNotEmpty)
      .join(' ');
  return name.isEmpty ? b.serviceName : name;
}

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "09 Dec 2026".
String _shortDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_monthNames[d.month - 1]} ${d.year}';

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});

  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final isBike = booking.vehicleType == VehicleType.bike;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Card(
      key: ValueKey('recent-${booking.id}'),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(AppRoutes.adminBooking(booking.id)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: Image.asset(
                    isBike ? BrandAssets.bike : BrandAssets.scooter,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) => ColoredBox(
                      color: scheme.primaryContainer,
                      child: Icon(Icons.two_wheeler, color: scheme.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.code,
                      style: textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _vehicleName(booking),
                      style: textTheme.bodyMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.event_outlined,
                            size: 14, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${_shortDate(booking.date)} • '
                            '${booking.slotStart.format()}',
                            style: textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (narrow) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: BookingStatusChip(status: booking.status),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (narrow)
                Icon(Icons.chevron_right, color: scheme.onSurfaceVariant)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    BookingStatusChip(status: booking.status),
                    const SizedBox(height: 6),
                    Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 32, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 8),
          Text(message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

// ---- revenue overview -----------------------------------------------------------------

/// Money collected, refunded and kept, straight from the payments the server
/// has recorded. Nothing is estimated or projected.
class _RevenueOverview extends StatelessWidget {
  const _RevenueOverview({required this.data});

  final AdminDashboard data;

  @override
  Widget build(BuildContext context) {
    if (data.revenueCollected <= 0) {
      return const _Empty(
        key: ValueKey('revenue-empty'),
        icon: Icons.payments_outlined,
        message:
            'No payments collected yet. Revenue appears with the first paid booking.',
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final divider = VerticalDivider(
      width: 24,
      thickness: 1,
      color: scheme.outlineVariant,
    );
    return InkWell(
      key: const ValueKey('view-payments'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => context.go(AppRoutes.adminPayments),
      child: IntrinsicHeight(
        child: Row(
          key: const ValueKey('revenue-figures'),
          children: [
            _Figure(
              icon: Icons.savings_outlined,
              color: scheme.secondary,
              label: 'Collected',
              value: data.revenueCollected,
            ),
            divider,
            _Figure(
              icon: Icons.undo,
              color: scheme.error,
              label: 'Refunded',
              value: data.revenueRefunded,
            ),
            divider,
            _Figure(
              icon: Icons.bar_chart,
              color: scheme.primary,
              label: 'Net Revenue',
              value: data.revenueNet,
            ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 4),
                Text(label, style: textTheme.bodySmall, maxLines: 1),
              ],
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(value),
              style:
                  textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

// ---- quick actions --------------------------------------------------------------------

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    Widget action(
            String key, IconData icon, String label, VoidCallback onTap) =>
        Expanded(
          child: _QuickAction(
              key: ValueKey(key), icon: icon, label: label, onTap: onTap),
        );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          action('quick-service', Icons.build_outlined, 'Add\nService',
              () => context.push(AppRoutes.adminServiceNew)),
          const SizedBox(width: 8),
          action('quick-driver', Icons.person_add_alt, 'Add\nDriver',
              () => context.push(AppRoutes.adminDriverNew)),
          const SizedBox(width: 8),
          action('quick-coupon', Icons.local_offer_outlined, 'Coupons',
              () => context.go(AppRoutes.adminCoupons)),
          const SizedBox(width: 8),
          action('quick-banner', Icons.campaign_outlined, 'Banners',
              () => context.go(AppRoutes.adminBanners)),
          const SizedBox(width: 8),
          action('quick-settings', Icons.settings_outlined, 'Settings',
              () => context.go(AppRoutes.settings)),
        ],
      ),
    );
  }
}

/// A blue tile: icon above a short label.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: Material(
        color: scheme.primaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 26, color: scheme.primary),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                          height: 1.15,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
