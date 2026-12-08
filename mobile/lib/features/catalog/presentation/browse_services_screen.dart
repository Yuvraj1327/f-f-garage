import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_nav.dart';
import '../../../core/widgets/async_view.dart';
import '../../../core/widgets/filter_pill.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/enums.dart';
import '../../../core/widgets/brand_ui.dart';
import '../../booking/presentation/cart_bar.dart';
import '../../home/presentation/home_style.dart';
import '../../vehicles/presentation/vehicle_switcher.dart';
import '../providers/catalog_providers.dart';
import 'service_card.dart';

/// The Services tab: the customer's vehicle, a search box, a sort menu and five
/// tabs (All, Book a Mechanic, Service Packages, Specific Repair, Engine
/// Repair). Every price comes from the catalogue API. A sticky bar appears once
/// a service is added.
class BrowseServicesScreen extends ConsumerStatefulWidget {
  const BrowseServicesScreen({
    super.key,
    this.initialQuery = '',
    this.initialTab,
  });

  /// A search typed on Home.
  final String initialQuery;

  /// The tab to open on (a Home shortcut); null = All.
  final CatalogTab? initialTab;

  @override
  ConsumerState<BrowseServicesScreen> createState() =>
      _BrowseServicesScreenState();
}

class _BrowseServicesScreenState extends ConsumerState<BrowseServicesScreen> {
  late final TextEditingController _search =
      TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery;
  ServiceSort _sort = ServiceSort.recommended;

  /// The tabs: null is "All".
  static const List<CatalogTab?> _tabs = [null, ...CatalogTab.values];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// The cart bar (once something is added) above the tab bar.
  Widget _bottomBar() {
    final nav = navFor(ref, NavTab.services);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The tab bar below already keeps clear of the screen edge.
        MediaQuery.removePadding(
          context: context,
          removeBottom: nav != null,
          child: const CartBar(),
        ),
        if (nav != null) nav,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = ref.watch(catalogVehicleTypeProvider);
    final services = ref.watch(browseServicesProvider(type));
    final s = headerScale(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DefaultTabController(
      length: _tabs.length,
      initialIndex: _tabs.indexOf(widget.initialTab),
      child: Scaffold(
        bottomNavigationBar: _bottomBar(),
        body: Column(
          children: [
            // The title, the buttons and the search box, on the header picture.
            PageHeader(
              compact: true,
              bottomPadding: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'Our Services',
                                style: TextStyle(
                                  fontSize: 24 * s,
                                  fontWeight: FontWeight.w800,
                                  color: dark ? Colors.white : HomeColors.navy,
                                ),
                              ),
                            ),
                            Text(
                              'Professional two wheeler care.',
                              style: TextStyle(
                                fontSize: 13 * s,
                                height: 1.3,
                                color: dark
                                    ? Colors.white70
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const HeaderActions(compact: true),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _SearchPill(
                    controller: _search,
                    query: _query,
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                    sort: _sort,
                    onSort: (value) => setState(() => _sort = value),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: VehicleSwitcher(),
                    ),
                    const SizedBox(height: 8),
                    _CategoryChips(labels: [
                      for (final tab in _tabs) tab?.label ?? 'All Services',
                    ]),
                    Expanded(
                      child: AsyncView<List<GarageService>>(
                        value: services,
                        loading: const ListSkeleton(),
                        onRetry: () =>
                            ref.invalidate(browseServicesProvider(type)),
                        builder: (all) => TabBarView(
                          children: [
                            for (final tab in _tabs)
                              _CatalogTabView(
                                tab: tab,
                                type: type,
                                all: all,
                                query: _query,
                                sort: _sort,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The white search box on the banner. Its right end holds the sort menu (and
/// a clear button while something is typed).
class _SearchPill extends StatelessWidget {
  const _SearchPill({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
    required this.sort,
    required this.onSort,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final ServiceSort sort;
  final ValueChanged<ServiceSort> onSort;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder none() => OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F1D4ED8),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        key: const ValueKey('service-search'),
        controller: controller,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        style: const TextStyle(fontSize: 15),
        decoration: InputDecoration(
          hintText: 'Search services (e.g. oil change, service...)',
          hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF64748B)),
          filled: true,
          fillColor: Colors.white,
          border: none(),
          enabledBorder: none(),
          focusedBorder: none(),
          prefixIcon: const Icon(Icons.search, size: 26),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (query.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: onClear,
                ),
              PopupMenuButton<ServiceSort>(
                key: const ValueKey('service-sort'),
                tooltip: 'Sort services',
                icon: const Icon(Icons.tune, color: HomeColors.blue),
                initialValue: sort,
                onSelected: onSort,
                itemBuilder: (_) => [
                  for (final option in ServiceSort.values)
                    CheckedPopupMenuItem(
                      value: option,
                      checked: option == sort,
                      child: Text(option.label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The category pills under the banner. They drive the surrounding
/// [DefaultTabController], so swiping the list changes the selected pill too.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.labels});

  final List<String> labels;

  static const _icons = [
    Icons.grid_view_rounded,
    Icons.build_outlined,
    Icons.layers_outlined,
    Icons.settings_outlined,
    Icons.precision_manufacturing_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 52,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => ListView.separated(
          key: const ValueKey('catalog-tabs'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          itemCount: labels.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final selected = controller.index == i;
            final fg = selected
                ? Colors.white
                : (dark ? Colors.white : HomeColors.navy);
            return Semantics(
              button: true,
              selected: selected,
              label: labels[i],
              child: ExcludeSemantics(
                child: Material(
                  color: selected
                      ? HomeColors.blue
                      : (dark ? const Color(0xFF1C1F24) : Colors.white),
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: selected ? HomeColors.blue : HomeColors.border,
                    ),
                  ),
                  elevation: selected ? 3 : 0,
                  shadowColor: const Color(0x331D4ED8),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => controller.animateTo(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          if (i > 0) ...[
                            Icon(_icons[i.clamp(0, _icons.length - 1)],
                                size: 18,
                                color: selected ? fg : HomeColors.blue),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// How the service lists are ordered.
enum ServiceSort {
  recommended('Recommended'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  duration('Shortest duration'),
  name('Name A-Z');

  const ServiceSort(this.label);

  final String label;

  /// [services] in this order ([recommended] keeps the garage's own order).
  List<GarageService> apply(List<GarageService> services) {
    final list = [...services];
    // Services with no price or duration go last.
    double price(GarageService s) => s.startingPrice ?? double.infinity;
    double minutes(GarageService s) {
      final times = s.packages
          .where((p) => p.isActive && p.estimatedDurationMinutes != null)
          .map((p) => p.estimatedDurationMinutes!);
      return times.isEmpty
          ? double.infinity
          : times.reduce((a, b) => a < b ? a : b).toDouble();
    }

    switch (this) {
      case ServiceSort.recommended:
        break;
      case ServiceSort.priceLow:
        list.sort((a, b) => price(a).compareTo(price(b)));
      case ServiceSort.priceHigh:
        list.sort((a, b) {
          final pa = a.startingPrice, pb = b.startingPrice;
          if (pa == null || pb == null) {
            return pa == pb ? 0 : (pa == null ? 1 : -1);
          }
          return pb.compareTo(pa);
        });
      case ServiceSort.duration:
        list.sort((a, b) => minutes(a).compareTo(minutes(b)));
      case ServiceSort.name:
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return list;
  }
}

class _CatalogTabView extends ConsumerStatefulWidget {
  const _CatalogTabView({
    required this.tab,
    required this.type,
    required this.all,
    required this.query,
    required this.sort,
  });

  /// Null = every service ("All").
  final CatalogTab? tab;
  final VehicleType type;
  final List<GarageService> all;
  final String query;
  final ServiceSort sort;

  @override
  ConsumerState<_CatalogTabView> createState() => _CatalogTabViewState();
}

class _CatalogTabViewState extends ConsumerState<_CatalogTabView>
    with AutomaticKeepAliveClientMixin {
  String? _group;

  /// The category chip chosen on the "All" tab.
  String? _category;

  @override
  bool get wantKeepAlive => true;

  bool _matches(GarageService s, String query) =>
      query.isEmpty ||
      s.name.toLowerCase().contains(query) ||
      s.category.toLowerCase().contains(query) ||
      (s.repairGroup ?? '').toLowerCase().contains(query) ||
      (s.shortDescription ?? '').toLowerCase().contains(query) ||
      (s.description ?? '').toLowerCase().contains(query);

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final query = widget.query.trim().toLowerCase();
    final inTab = [
      for (final s in widget.all)
        if (widget.tab == null || s.catalogTab == widget.tab) s,
    ];
    if (inTab.isEmpty) {
      return RefreshIndicator(
        onRefresh: () =>
            ref.refresh(browseServicesProvider(widget.type).future),
        child: ListView(
          children: [
            const SizedBox(height: 48),
            EmptyBlock(
              icon: Icons.build_outlined,
              message:
                  'No ${(widget.tab?.label ?? '').toLowerCase()} services for '
                  '${vehicleLabel(widget.type).toLowerCase()}s yet. '
                  'Please check back soon.',
            ),
          ],
        ),
      );
    }
    final isRepair = widget.tab == CatalogTab.repair;
    final categories = widget.tab == null
        ? ({for (final s in inTab) s.category}.toList()..sort())
        : const <String>[];
    final category = categories.contains(_category) ? _category : null;
    final groups = isRepair
        ? _orderedGroups(
            {
              for (final s in inTab)
                if (s.repairGroup != null) s.repairGroup!,
            },
            ref.watch(categoriesProvider).valueOrNull ?? const [],
          )
        : const <String>[];
    final selected = groups.contains(_group) ? _group : null;
    final shown = widget.sort.apply([
      for (final s in inTab)
        if ((selected == null || s.repairGroup == selected) &&
            (category == null || s.category == category) &&
            _matches(s, query))
          s,
    ]);
    final list = RefreshIndicator(
      onRefresh: () => ref.refresh(browseServicesProvider(widget.type).future),
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(12),
        children: [
          if (categories.length > 1)
            SizedBox(
              height: 48,
              child: ListView(
                key: const ValueKey('category-chips'),
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterPill(
                      label: 'All categories',
                      selected: category == null,
                      onSelected: () => setState(() => _category = null),
                    ),
                  ),
                  for (final c in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterPill(
                        key: ValueKey('category-$c'),
                        label: c,
                        selected: category == c,
                        onSelected: () => setState(() => _category = c),
                      ),
                    ),
                ],
              ),
            ),
          if (shown.isEmpty)
            const EmptyBlock(
              icon: Icons.search_off,
              message: 'No services match your search.',
            )
          else
            for (final service in shown) ServiceCard(service: service),
        ],
      ),
    );
    if (!isRepair || groups.isEmpty) return list;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _GroupRail(
          groups: groups,
          selected: selected,
          onSelected: (g) => setState(() => _group = g),
        ),
        Expanded(child: list),
      ],
    );
  }
}

/// Repair groups in the admin's category order; unknown ones go last, A-Z.
List<String> _orderedGroups(Set<String> names, List<ServiceCategory> ordered) {
  final rank = {
    for (var i = 0; i < ordered.length; i++) ordered[i].name.toLowerCase(): i,
  };
  final list = names.toList();
  list.sort((a, b) {
    final ra = rank[a.toLowerCase()] ?? 100000;
    final rb = rank[b.toLowerCase()] ?? 100000;
    return ra != rb ? ra.compareTo(rb) : a.compareTo(b);
  });
  return list;
}

/// The left rail of repair categories (Brakes, Cables, Battery ...).
class _GroupRail extends StatelessWidget {
  const _GroupRail({
    required this.groups,
    required this.selected,
    required this.onSelected,
  });

  final List<String> groups;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget item(String label, bool on, VoidCallback onTap) => InkWell(
          key: ValueKey('group-$label'),
          onTap: onTap,
          child: Container(
            width: 88,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              color: on ? scheme.primaryContainer : null,
              border: Border(
                left: BorderSide(
                  width: 3,
                  color: on ? scheme.primary : Colors.transparent,
                ),
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? scheme.primary : scheme.onSurface,
                  ),
            ),
          ),
        );
    return SizedBox(
      width: 88,
      child: ListView(
        children: [
          item('All', selected == null, () => onSelected(null)),
          for (final group in groups)
            item(group, selected == group, () => onSelected(group)),
        ],
      ),
    );
  }
}

/// A centred icon and message that can sit inside a list.
class EmptyBlock extends StatelessWidget {
  const EmptyBlock({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          Icon(icon, size: 40, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
