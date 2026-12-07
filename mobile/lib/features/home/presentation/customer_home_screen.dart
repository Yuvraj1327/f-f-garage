import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../booking/presentation/cart_bar.dart';
import '../../../app/router/app_routes.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/catalog.dart';
import '../../auth/providers/auth_controller.dart';
import '../../catalog/presentation/pincode_check_card.dart';
import '../../catalog/presentation/service_card.dart';
import '../../catalog/providers/catalog_providers.dart';
import '../../experience/providers/experience_providers.dart';
import '../../notifications/presentation/notification_bell.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import 'home_location_card.dart';
import 'home_promo_sections.dart';
import 'home_sections.dart';

/// Customer landing screen, top to bottom: header, greeting, location, search,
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
    final textTheme = Theme.of(context).textTheme;
    final services =
        ref.watch(browseServicesProvider(null)).valueOrNull ?? const [];
    final vehicle = ref.watch(selectedVehicleProvider);
    final recentIds = ref.watch(recentlyViewedProvider);

    // Popular: the garage's own order, services that can be booked right now.
    final bookable = [
      for (final s in services)
        if (activePackages(s).isNotEmpty) s,
    ];
    final popular = bookable.take(4).toList();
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
      for (final id in recentIds)
        ...bookable.where((s) => s.id == id),
    ].take(4).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            BrandLogo(size: 32),
            SizedBox(width: 10),
            Text('F&F Garage'),
          ],
        ),
        actions: [
          const CartIconButton(),
          const NotificationBell(),
          IconButton(
            key: const ValueKey('home-profile'),
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.go(AppRoutes.profile),
          ),
        ],
      ),
      bottomNavigationBar: navFor(ref, NavTab.home),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refresh(ref),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Hello, ${profile?.displayName ?? 'there'}',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Doorstep bike and scooter servicing.',
                style: textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              const HomeLocationCard(),
              const SizedBox(height: 8),
              HomeSearchField(services: services),
              const SizedBox(height: 8),
              const _VehicleCard(),
              const SizedBox(height: 8),
              const HomeBannerCarousel(),
              const SizedBox(height: 8),
              QuickServices(services: services),
              const PincodeCheckCard(),
              if (popular.isNotEmpty) ...[
                SectionHeader(
                  title: 'Popular Services',
                  actionLabel: 'See All',
                  onAction: () => context.push(AppRoutes.browseServices),
                ),
                for (final service in popular) ServiceCard(service: service),
              ],
              const _OffersSection(),
              if (recommended.isNotEmpty) ...[
                SectionHeader(
                  title: 'Recommended for ${vehicle!.make} ${vehicle.model}',
                ),
                for (final service in recommended) ServiceCard(service: service),
              ],
              if (recent.isNotEmpty) ...[
                const SectionHeader(title: 'Recently viewed'),
                for (final service in recent) ServiceCard(service: service),
              ],
              const SizedBox(height: 8),
              const HowItWorksSection(),
              const SizedBox(height: 16),
              const WhyChooseSection(),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Offers & Coupons" heading above the strip; nothing when there are none.
class _OffersSection extends ConsumerWidget {
  const _OffersSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(availableCouponsProvider).valueOrNull ?? const [];
    if (offers.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Offers & Coupons',
          actionLabel: 'See All',
          onAction: () => context.push(AppRoutes.offers),
        ),
        const OffersStrip(),
        const SizedBox(height: 8),
      ],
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('home-vehicle'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => vehicle == null
            ? context.push(AppRoutes.vehicleNew)
            : context.go(AppRoutes.vehicles),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.primary,
                child: const Icon(Icons.two_wheeler),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vehicle == null ? 'Add Your Vehicle' : vehicle.title,
                      style: textTheme.titleMedium,
                    ),
                    Text(
                      vehicle == null
                          ? 'Save your bike or scooter to book faster'
                          : '${vehicle.make} ${vehicle.model} - '
                              '${vehicle.registrationPretty}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Text(
                vehicle == null ? 'Add' : 'Change',
                style: textTheme.labelLarge?.copyWith(color: scheme.primary),
              ),
              Icon(Icons.chevron_right, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
