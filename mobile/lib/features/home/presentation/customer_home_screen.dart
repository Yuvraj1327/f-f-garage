import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/catalog.dart';
import '../../auth/providers/auth_controller.dart';
import '../../catalog/presentation/pincode_check_card.dart';
import '../../catalog/presentation/service_card.dart';
import '../../catalog/providers/catalog_providers.dart';
import '../../experience/providers/experience_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import 'home_header.dart';
import 'home_location_card.dart';
import 'home_promo_sections.dart';
import 'home_reference_sections.dart';
import 'home_style.dart';
import 'home_sections.dart';
import 'home_upcoming_booking.dart';

/// Customer landing screen, top to bottom: header with greeting, location, search,
/// selected vehicle, banners, quick services, popular and recommended services,
/// offers, recently viewed, how it works and why choose us. Every service,
/// price, banner and coupon comes from the backend; a section whose data is
/// empty or fails to load is left out, so Home is never broken by one call.
class CustomerHomeScreen extends ConsumerWidget {
  const CustomerHomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(bannersProvider);
    ref.invalidate(availableCouponsProvider);
    ref.invalidate(vehiclesProvider);
    final services = ref.refresh(browseServicesProvider(null).future);
    await services;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider.select((s) => s.profile));
    final services =
        ref.watch(browseServicesProvider(null)).valueOrNull ?? const [];
    final vehicle = ref.watch(selectedVehicleProvider);
    final recentIds = ref.watch(recentlyViewedProvider);

    // Popular: the garage's own order, services that can be booked right now.
    final bookable = [
      for (final s in services)
        if (activePackages(s).isNotEmpty) s,
    ];
    final popular = bookable.take(6).toList();
    final popularIds = {for (final s in popular) s.id};
    // Recommended: more services that fit the selected vehicle's make and model.
    final recommended = vehicle == null
        ? const <GarageService>[]
        : [
            for (final s in bookable)
              if (!popularIds.contains(s.id) &&
                  s.vehicleType == vehicle.type &&
                  s.supports(vehicle.make, vehicle.model))
                s,
          ].take(3).toList();
    final recent = [
      for (final id in recentIds) ...bookable.where((s) => s.id == id),
    ].take(4).toList();

    // Everything below the header keeps the page's 16dp side margin; the header
    // itself runs edge to edge.
    final body = <Widget>[
      const HomeLocationCard(),
      const SizedBox(height: 10),
      const _VehicleCard(),
      const SizedBox(height: 10),
      HomeSearchField(services: services),
      const SizedBox(height: 14),
      const HomeBannerCarousel(),
      const SizedBox(height: 10),
      QuickServices(services: services),
      const MaintenanceReminderCard(),
      const UpcomingBookingCard(),
      if (popular.isNotEmpty) ...[
        const SizedBox(height: 16),
        const HomeSectionTitle(
          title: 'Popular Services',
          icon: Icons.local_fire_department,
          iconColor: Color(0xFFF97316),
          actionLabel: 'See All',
          route: AppRoutes.browseServices,
        ),
        PopularServicesRow(services: popular),
      ],
      const CouponPromoCard(),
      const SizedBox(height: 10),
      const HowItWorksSection(),
      const SizedBox(height: 10),
      const WhyChooseSection(),
      if (recommended.isNotEmpty) ...[
        const SizedBox(height: 10),
        HomeSectionTitle(
          title: 'Recommended for ${vehicle!.make} ${vehicle.model}',
          icon: Icons.thumb_up_alt_outlined,
          iconColor: HomeColors.blue,
        ),
        for (final service in recommended) ServiceCard(service: service),
      ],
      if (recent.isNotEmpty) ...[
        const SizedBox(height: 10),
        const HomeSectionTitle(
          title: 'Recently viewed',
          icon: Icons.history,
          iconColor: HomeColors.blue,
        ),
        for (final service in recent) ServiceCard(service: service),
      ],
      const SizedBox(height: 10),
      const PincodeCheckCard(),
      const SizedBox(height: 16),
    ];

    return Scaffold(
      bottomNavigationBar: navFor(ref, NavTab.home),
      // The header paints under the status bar itself, so no top safe area.
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              HomeHeader(name: profile?.displayName ?? 'there'),
              const SizedBox(height: 12),
              for (final child in body)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: child,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Add Your Vehicle", or the vehicle that will be serviced with a way to
/// change it.
class _VehicleCard extends ConsumerWidget {
  const _VehicleCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicle = ref.watch(selectedVehicleProvider);
    final textTheme = Theme.of(context).textTheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return HomeCard(
      key: const ValueKey('home-vehicle'),
      onTap: () => vehicle == null
          ? context.push(AppRoutes.vehicleNew)
          : context.go(AppRoutes.vehicles),
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: HomeColors.softBlue,
            foregroundColor: HomeColors.blue,
            child: Icon(Icons.two_wheeler, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vehicle == null ? 'Add Your Vehicle' : vehicle.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: dark ? null : HomeColors.navy,
                  ),
                ),
                Text(
                  vehicle == null
                      ? 'Save your bike or scooter to book faster'
                      : '${(vehicle.nickname ?? '').isNotEmpty ? '${vehicle.make} ${vehicle.model}' : vehicleLabel(vehicle.type)} • '
                          '${vehicle.registrationPretty}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (vehicle == null)
            const Text(
              'Add',
              style: TextStyle(
                color: HomeColors.blue,
                fontWeight: FontWeight.w700,
              ),
            ),
          Icon(
            vehicle == null ? Icons.chevron_right : Icons.keyboard_arrow_down,
            color: dark ? null : HomeColors.navy,
          ),
        ],
      ),
    );
  }
}
