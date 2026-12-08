import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/service_icon.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/enums.dart';
import '../../../data/models/experience.dart';
import '../../experience/providers/experience_providers.dart';
import 'home_hero_banner.dart';
import 'home_style.dart';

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

OutlineInputBorder _searchBorder(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color, width: width),
    );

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
        final dark = Theme.of(context).brightness == Brightness.dark;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: dark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x141D4ED8),
                      blurRadius: 14,
                      offset: Offset(0, 4),
                    ),
                  ],
          ),
          child: TextField(
            key: const ValueKey('home-search'),
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.search,
            onSubmitted: _openList,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Search services, e.g. oil change, brake, battery...',
              hintStyle:
                  const TextStyle(fontSize: 14.5, color: Color(0xFF64748B)),
              prefixIcon: const Icon(Icons.search, size: 26),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              border: _searchBorder(HomeColors.border),
              enabledBorder: _searchBorder(HomeColors.border),
              focusedBorder: _searchBorder(HomeColors.blue, 1.6),
            ),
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

/// The F&F hero banner first, then the admin banners, as a swipeable carousel
/// with page dots. With no admin banner configured only the hero shows, so
/// Home is never bare.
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
    final scheme = Theme.of(context).colorScheme;
    final count = banners.length + 1;
    return Column(
      children: [
        AspectRatio(
          aspectRatio: HomeHeroBanner.aspectRatio,
          child: count == 1
              ? HomeHeroBanner(
                  onBook: () => context.push(AppRoutes.browseServices),
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: PageView.builder(
                    key: const ValueKey('banner-carousel'),
                    controller: _controller,
                    itemCount: count,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => i == 0
                        ? HomeHeroBanner(
                            onBook: () =>
                                context.push(AppRoutes.browseServices),
                          )
                        : _BannerSlide(banner: banners[i - 1], onTap: _open),
                  ),
                ),
        ),
        if (count > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color:
                          i == _page ? scheme.primary : scheme.outlineVariant,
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

// ---- Quick services -------------------------------------------------------------

/// The five shortcuts under the banner: Book a Mechanic, Service Packages,
/// Schedule Service, Consultation (Call) and Offers & Coupons.
class QuickServices extends StatelessWidget {
  const QuickServices({super.key, required this.services});

  final List<GarageService> services;

  @override
  Widget build(BuildContext context) {
    final consult = services
        .where((s) => s.name.toLowerCase().contains('consult'))
        .firstOrNull;
    final tiles = <_QuickTile>[
      _QuickTile(
        key: const ValueKey('quick-mechanic'),
        icon: Icons.build_outlined,
        lines: 'Book a\nMechanic',
        route: AppRoutes.servicesTab(CatalogTab.mechanic.apiValue),
      ),
      _QuickTile(
        key: const ValueKey('quick-packages'),
        icon: Icons.layers_outlined,
        lines: 'Service\nPackages',
        route: AppRoutes.servicesTab(CatalogTab.package.apiValue),
      ),
      const _QuickTile(
        key: ValueKey('quick-schedule'),
        icon: Icons.calendar_month_outlined,
        lines: 'Schedule\nService',
        route: AppRoutes.browseServices,
      ),
      _QuickTile(
        key: const ValueKey('quick-consultation'),
        icon: Icons.headset_mic_outlined,
        lines: 'Consultation\n(Call)',
        route: consult == null
            ? AppRoutes.support
            : AppRoutes.serviceDetail(consult.id),
      ),
      const _QuickTile(
        key: ValueKey('quick-offers'),
        icon: Icons.local_offer_outlined,
        lines: 'Offers &\nCoupons',
        route: AppRoutes.offers,
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: tiles[i]),
          ],
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    super.key,
    required this.icon,
    required this.lines,
    required this.route,
  });

  final IconData icon;

  /// The label on two lines.
  final String lines;
  final String route;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: lines.replaceAll('\n', ' '),
      child: ExcludeSemantics(
        child: HomeCard(
          onTap: () => context.push(route),
          radius: 14,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 28, color: HomeColors.blue),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  lines,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: dark ? null : HomeColors.navy,
                  ),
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
                          if (c.endsAt != null) 'Till ${formatDate(c.endsAt!)}',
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

/// The five steps of a booking in one row: Choose Service, Pick a Time, We
/// Come to You, Make Payment, Service Completed.
class HowItWorksSection extends StatelessWidget {
  const HowItWorksSection({super.key});

  static const _steps = <(IconData, String, String, Color)>[
    (
      Icons.event_available_outlined,
      'Choose\nService',
      'Pick what\nyou need',
      HomeColors.blue
    ),
    (
      Icons.location_on_outlined,
      'Pick a\nTime',
      'Select date\n& slot',
      HomeColors.blue
    ),
    (
      Icons.engineering_outlined,
      'We Come\nto You',
      'Our mechanic\nvisits',
      HomeColors.blue
    ),
    (
      Icons.credit_card_outlined,
      'Make\nPayment',
      'Pay\nsecurely',
      HomeColors.blue
    ),
    (
      Icons.check_circle,
      'Service\nCompleted',
      'Ride\nworry-free',
      Color(0xFF16A34A)
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final navy = dark ? Colors.white : HomeColors.navy;
    return Column(
      key: const ValueKey('how-it-works'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HomeSectionTitle(
          title: 'How It Works',
          icon: Icons.bolt,
          iconColor: HomeColors.blue,
        ),
        HomeCard(
          color: dark ? null : const Color(0xFFF1F6FF),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _steps.length; i++) ...[
                Expanded(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: _steps[i].$4 == HomeColors.blue
                            ? HomeColors.softBlue
                            : Colors.transparent,
                        child:
                            Icon(_steps[i].$1, size: 22, color: _steps[i].$4),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _steps[i].$2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _steps[i].$3,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 9.5,
                            height: 1.2,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < _steps.length - 1)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Icon(Icons.chevron_right,
                        size: 14, color: Color(0xFF475569)),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
