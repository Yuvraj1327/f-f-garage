import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/service_icon.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/experience.dart';
import '../../experience/providers/experience_providers.dart';

// ---- Search with suggestions -------------------------------------------------

/// One line in the search suggestions: a service, or a category / problem word
/// found in the catalogue.
class SearchSuggestion {
  const SearchSuggestion.service(GarageService service)
      : label = '',
        service = service,
        isService = true;

  const SearchSuggestion.keyword(this.label)
      : service = null,
        isService = false;

  final String label;
  final GarageService? service;
  final bool isService;

  String get text => isService ? service!.name : label;
}

/// Suggestions for [query] from the active catalogue: services whose name,
/// category, repair group or description match, then the matching categories.
/// Nothing is invented; with no catalogue there are no suggestions.
List<SearchSuggestion> searchSuggestions(
  List<GarageService> services,
  String query, {
  int limit = 6,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final byName = <GarageService>[];
  final byOther = <GarageService>[];
  final keywords = <String>{};
  for (final s in services) {
    if (s.name.toLowerCase().contains(q)) {
      byName.add(s);
      continue;
    }
    final fields = [
      s.category,
      s.repairGroup ?? '',
      s.shortDescription ?? '',
      s.description ?? '',
    ];
    if (fields.any((f) => f.toLowerCase().contains(q))) byOther.add(s);
    for (final k in [s.category, s.repairGroup ?? '']) {
      if (k.isNotEmpty && k.toLowerCase().contains(q)) keywords.add(k);
    }
  }
  return [
    for (final k in keywords) SearchSuggestion.keyword(k),
    for (final s in [...byName, ...byOther]) SearchSuggestion.service(s),
  ].take(limit).toList();
}

/// "Search services": suggestions while typing; Enter opens the service list
/// for what was typed, a suggestion opens that service (or category).
class HomeSearchField extends StatefulWidget {
  const HomeSearchField({super.key, required this.services});

  final List<GarageService> services;

  @override
  State<HomeSearchField> createState() => _HomeSearchFieldState();
}

class _HomeSearchFieldState extends State<HomeSearchField> {
  void _openList(String text) {
    final query = text.trim();
    context.push(
      query.isEmpty
          ? AppRoutes.browseServices
          : Uri(
              path: AppRoutes.browseServices,
              queryParameters: {'q': query},
            ).toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RawAutocomplete<SearchSuggestion>(
      optionsBuilder: (value) => searchSuggestions(widget.services, value.text),
      displayStringForOption: (option) => option.text,
      onSelected: (option) {
        if (option.isService) {
          context.push(AppRoutes.serviceDetail(option.service!.id));
        } else {
          _openList(option.label);
        }
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        return TextField(
          key: const ValueKey('home-search'),
          controller: controller,
          focusNode: focusNode,
          textInputAction: TextInputAction.search,
          onSubmitted: _openList,
          decoration: const InputDecoration(
            hintText: 'Search services, e.g. brake, oil change',
            prefixIcon: Icon(Icons.search),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        final scheme = Theme.of(context).colorScheme;
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            color: scheme.surface,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width - 32,
                maxHeight: 280,
              ),
              child: ListView(
                key: const ValueKey('search-suggestions'),
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  for (final option in options)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        option.isService
                            ? serviceIconFor(option.service!.category)
                            : Icons.search,
                        color: scheme.primary,
                      ),
                      title: Text(option.text),
                      subtitle: option.isService
                          ? Text(option.service!.category)
                          : const Text('Category'),
                      onTap: () => onSelected(option),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---- Banner carousel ----------------------------------------------------------

/// Admin banners as a swipeable carousel with page dots. With none configured
/// it shows the garage's own "Book a service" picture, so Home is never bare.
class HomeBannerCarousel extends ConsumerStatefulWidget {
  const HomeBannerCarousel({super.key});

  @override
  ConsumerState<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends ConsumerState<HomeBannerCarousel> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open(HomeBanner banner) {
    switch (banner.destination) {
      case BannerDestination.services:
        context.push(AppRoutes.browseServices);
      case BannerDestination.bookings:
        context.go(AppRoutes.bookings);
      case BannerDestination.garage:
        context.go(AppRoutes.vehicles);
      case BannerDestination.offers:
        context.push(AppRoutes.offers);
      case BannerDestination.support:
        context.push(AppRoutes.support);
      case BannerDestination.service:
        final id = banner.serviceId;
        context.push(
          id == null ? AppRoutes.browseServices : AppRoutes.serviceDetail(id),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final banners = ref.watch(bannersProvider).valueOrNull ?? const [];
    if (banners.isEmpty) return const _DefaultBanner();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 16 / 8,
            child: PageView.builder(
              key: const ValueKey('banner-carousel'),
              controller: _controller,
              itemCount: banners.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) =>
                  _BannerSlide(banner: banners[i], onTap: _open),
            ),
          ),
        ),
        if (banners.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < banners.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _page ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BannerSlide extends StatelessWidget {
  const _BannerSlide({required this.banner, required this.onTap});

  final HomeBanner banner;
  final void Function(HomeBanner) onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final image = banner.imageUrl;
    final hasImage = image != null;
    // Text sits on a navy scrim over a picture, on brand blue without one.
    final onDark = Colors.white;
    return Semantics(
      button: true,
      label: banner.title,
      child: InkWell(
        key: ValueKey('banner-${banner.id}'),
        onTap: () => onTap(banner),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: AppColors.primary),
              )
            else
              const ColoredBox(color: AppColors.primary),
            if (hasImage)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [Color(0xCC0F172A), Color(0x330F172A)],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: 0.7,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        banner.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge?.copyWith(
                          color: onDark,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (banner.subtitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          banner.subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(color: onDark),
                        ),
                      ],
                      if (banner.ctaLabel != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            banner.ctaLabel!,
                            style: textTheme.labelLarge?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The garage's own banner (shown when no admin banner is configured). The
/// picture's left half is a pale-blue fade, so the navy text sits on it in both
/// themes.
class _DefaultBanner extends StatelessWidget {
  const _DefaultBanner();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 1672 / 940,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              BrandAssets.homeBanner,
              key: const ValueKey('home-banner'),
              fit: BoxFit.cover,
              alignment: Alignment.centerRight,
              semanticLabel: 'A mechanic servicing a scooter and a bike at a '
                  'customer\'s doorstep',
              errorBuilder: (context, error, stack) =>
                  const ColoredBox(color: Color(0xFFDBEAFE)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.58,
                child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reliable Two Wheeler Service At Your Doorstep',
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Book service, track in real time, ride worry free.',
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () => context.push(AppRoutes.browseServices),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(130, 44),
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Book a service'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Quick services -------------------------------------------------------------

/// Shortcuts built from the live catalogue: only the ones that exist show.
class QuickServices extends StatelessWidget {
  const QuickServices({super.key, required this.services});

  final List<GarageService> services;

  @override
  Widget build(BuildContext context) {
    final consult = services
        .where((s) => s.name.toLowerCase().contains('consult'))
        .firstOrNull;
    final hasMechanic = services.any((s) => s.catalogTab == CatalogTab.mechanic);
    final hasPackages = services.any((s) => s.catalogTab == CatalogTab.package);
    final tiles = <_QuickTile>[
      if (hasMechanic)
        _QuickTile(
          key: const ValueKey('quick-mechanic'),
          icon: Icons.engineering_outlined,
          title: 'Book a Mechanic',
          route: AppRoutes.servicesTab(CatalogTab.mechanic.apiValue),
        ),
      if (hasPackages)
        _QuickTile(
          key: const ValueKey('quick-packages'),
          icon: Icons.inventory_2_outlined,
          title: 'Service Packages',
          route: AppRoutes.servicesTab(CatalogTab.package.apiValue),
        ),
      if (consult != null)
        _QuickTile(
          key: const ValueKey('quick-consultation'),
          icon: Icons.forum_outlined,
          title: 'Mechanic Consultation',
          route: AppRoutes.serviceDetail(consult.id),
        ),
    ];
    if (tiles.isEmpty) return const SizedBox.shrink();
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final tile in tiles) Expanded(child: tile),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    super.key,
    required this.icon,
    required this.title,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String route;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(route),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
          child: Column(
            children: [
              CircleAvatar(
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.primary,
                child: Icon(icon),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Offers ---------------------------------------------------------------------

/// A horizontal strip of the coupons the customer can use. Hidden when there
/// are none (or the list cannot be loaded).
class OffersStrip extends ConsumerWidget {
  const OffersStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offers = ref.watch(availableCouponsProvider).valueOrNull ?? const [];
    if (offers.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: 112,
      child: ListView.separated(
        key: const ValueKey('offers-strip'),
        scrollDirection: Axis.horizontal,
        itemCount: offers.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final c = offers[i];
          return SizedBox(
            width: 220,
            child: Card(
              key: ValueKey('home-offer-${c.code}'),
              margin: EdgeInsets.zero,
              color: scheme.primaryContainer,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(AppRoutes.offers),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.offerLabel,
                        style: textTheme.titleMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Code ${c.code}',
                        style: textTheme.labelLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        [
                          if (c.minOrderAmount > 0)
                            'Min. ${formatMoney(c.minOrderAmount)}',
                          if (c.endsAt != null)
                            'Till ${formatDate(c.endsAt!)}',
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---- How it works -----------------------------------------------------------------

/// The four steps of a booking, in plain words.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  static const _steps = <(IconData, String, String)>[
    (Icons.search, 'Choose a service', 'Pick what your bike or scooter needs.'),
    (Icons.event_available_outlined, 'Pick a time', 'Select your address and a slot.'),
    (Icons.engineering_outlined, 'We come to you', 'A mechanic is assigned and tracked in the app.'),
    (Icons.verified_outlined, 'Pay after service', 'Approve any extras, then pay the balance.'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('how-it-works'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text('How it works', style: textTheme.titleLarge),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: scheme.primaryContainer,
                      foregroundColor: scheme.primary,
                      child: Icon(_steps[i].$1, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${i + 1}. ${_steps[i].$2}',
                              style: textTheme.titleSmall),
                          Text(_steps[i].$3, style: textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
