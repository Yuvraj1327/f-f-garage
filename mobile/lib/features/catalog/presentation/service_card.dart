import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/brand_logo.dart' show BrandAssets;
import '../../../core/widgets/service_icon.dart';
import '../../../data/models/catalog.dart';
import '../../../data/models/enums.dart';
import '../../booking/providers/booking_providers.dart';
import '../../vehicles/providers/vehicle_providers.dart';

/// The packages a customer can buy now.
List<ServicePackage> activePackages(GarageService service) =>
    service.packages.where((p) => p.isActive).toList();

/// Adds [service] to the cart. With one package it goes straight in; with
/// several the customer picks one on the detail screen first.
void addServiceToCart(
    BuildContext context, WidgetRef ref, GarageService service) {
  final packages = activePackages(service);
  if (packages.isEmpty) {
    showSnack(context, 'This service cannot be booked right now.');
    return;
  }
  if (packages.length > 1) {
    context.push(AppRoutes.serviceDetail(service.id));
    return;
  }
  final flow = ref.read(bookingFlowProvider);
  final replacing = flow.service != null && flow.service!.id != service.id;
  ref.read(bookingFlowProvider.notifier).start(service, packages.first);
  showSnack(
    context,
    replacing
        ? 'Cart updated: a booking holds one service.'
        : '${service.name} added.',
  );
}

/// A service in the catalogue, as in the Services reference: picture at the
/// left, then name, short text, duration and a trust note; price and a blue
/// "Book Now" button at the right (under the text on a narrow phone).
///
/// The admin screens reuse this card: they pass [adminControls] (shown under the
/// card in place of Book Now) so the admin sees what customers see.
class ServiceCard extends ConsumerWidget {
  const ServiceCard({
    super.key,
    required this.service,
    this.footerColor,
    this.adminControls,
    this.onOpen,
  });

  final GarageService service;

  /// Unused: kept so existing callers still compile.
  final Color? footerColor;

  /// Management controls (admin). Null for customers.
  final Widget? adminControls;

  /// Where a tap goes; defaults to the customer detail screen.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final packages = activePackages(service);
    final cheapest = packages.isEmpty
        ? null
        : packages.reduce((a, b) => a.price <= b.price ? a : b);
    final inCart = ref.watch(bookingFlowProvider).service?.id == service.id;
    final vehicle =
        adminControls == null ? ref.watch(selectedVehicleProvider) : null;
    final fits =
        vehicle == null || service.supports(vehicle.make, vehicle.model);
    final open =
        onOpen ?? () => context.push(AppRoutes.serviceDetail(service.id));
    final discount = cheapest?.discountLabel;
    final offer = service.badge;
    final navy = dark ? null : const Color(0xFF0B1F4B);

    final price = cheapest == null
        ? Text('Not available right now', style: textTheme.bodySmall)
        : _Price(package: cheapest, from: packages.length > 1);
    final Widget? button = adminControls != null
        ? null
        : inCart
            ? FilledButton.icon(
                key: ValueKey('added-${service.id}'),
                style: FilledButton.styleFrom(
                  // The theme's buttons are full width; in a Row that is an
                  // infinite-width layout error.
                  minimumSize: const Size(112, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  backgroundColor: scheme.secondary,
                  foregroundColor: scheme.onSecondary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                onPressed: () {
                  ref.read(bookingFlowProvider.notifier).reset();
                  showSnack(context, '${service.name} removed.');
                },
                icon: const Icon(Icons.check, size: 18),
                label: const Text('Added'),
              )
            : FilledButton(
                key: ValueKey('add-${service.id}'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(112, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                onPressed: cheapest == null || !fits
                    ? null
                    : () => addServiceToCart(context, ref, service),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Book Now'),
                    SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              );

    return Container(
      key: ValueKey('service-${service.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainer : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? scheme.outlineVariant : const Color(0xFFE2EBF8),
        ),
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
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('details-${service.id}'),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(
                builder: (context, box) {
                  // Price and button beside the text when there is room.
                  final wide = box.maxWidth >= 520;
                  final priceRow = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: price),
                      if (discount != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text(
                            discount,
                            key: ValueKey('discount-${service.id}'),
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.secondaryOnSoft,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  );
                  // Beside the text on a wide screen; on a phone, one row
                  // under it: price at the left, Book Now at the right.
                  final trailing = wide
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            priceRow,
                            if (button != null) ...[
                              const SizedBox(height: 8),
                              button,
                            ],
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: priceRow,
                              ),
                            ),
                            if (button != null) ...[
                              const SizedBox(width: 8),
                              button,
                            ],
                          ],
                        );
                  final details = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: navy,
                        ),
                      ),
                      if (service.cardText != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            service.cardText!,
                            style:
                                textTheme.bodySmall?.copyWith(fontSize: 12.5),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (cheapest?.estimatedDurationMinutes != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            key: ValueKey('duration-${service.id}'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.schedule,
                                  size: 15, color: scheme.onSurfaceVariant),
                              const SizedBox(width: 4),
                              Text(
                                formatDuration(
                                    cheapest!.estimatedDurationMinutes!),
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      if (!fits)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Not available for your '
                            '${vehicle.make} ${vehicle.model}',
                            key: ValueKey('unsupported-${service.id}'),
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                          ),
                        ),
                    ],
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              ServiceImage(service: service, size: 96),
                              if (offer != null)
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  child: _Badge(text: offer),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: details),
                          if (wide) ...[
                            const SizedBox(width: 8),
                            trailing,
                          ],
                        ],
                      ),
                      if (!wide) ...[
                        const SizedBox(height: 10),
                        trailing,
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
          if (adminControls != null) adminControls!,
        ],
      ),
    );
  }
}

/// The 1:1 thumbnail of a service: the admin's picture, else the bundled one
/// for the three headline services, else the category icon in a light-blue
/// circle. Pictures are cropped to fill the square, never stretched.
class ServiceImage extends StatelessWidget {
  const ServiceImage({super.key, required this.service, this.size = 72});

  final GarageService service;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = ServiceThumb(category: service.category, size: size);
    final url = service.thumbnail;
    final asset = serviceAssetFor(service.name);
    final Widget? picture;
    if (url != null) {
      picture = Image.network(
        url,
        key: ValueKey('image-${service.id}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: service.name,
        errorBuilder: (context, error, stack) =>
            asset == null ? fallback : _assetSquare(asset),
      );
    } else if (asset != null) {
      picture = _assetSquare(asset);
    } else {
      picture = null;
    }
    if (picture == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(width: size, height: size, child: picture),
    );
  }

  Widget _assetSquare(ServiceAsset asset) => Image.asset(
        asset.square,
        key: ValueKey('asset-image-${service.id}'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: service.name,
        errorBuilder: (context, error, stack) =>
            ServiceThumb(category: service.category, size: size),
      );
}

/// The large 16:9 picture at the top of the service screen, edge to edge.
/// Same order as [ServiceImage]; with none it falls back to the vehicle banner.
class ServiceBanner extends StatelessWidget {
  const ServiceBanner({super.key, required this.service});

  final GarageService service;

  @override
  Widget build(BuildContext context) {
    final asset = serviceAssetFor(service.name);
    final url = service.banner;
    Widget fallback() => asset != null
        ? _assetBanner(asset)
        : _frame(ServiceBannerFallback(service: service));
    return KeyedSubtree(
      key: const ValueKey('service-banner'),
      child: url != null
          ? _frame(
              Image.network(
                url,
                fit: BoxFit.cover,
                semanticLabel: service.name,
                errorBuilder: (context, error, stack) => fallback(),
              ),
            )
          : fallback(),
    );
  }

  Widget _assetBanner(ServiceAsset asset) => _frame(
        Image.asset(
          asset.banner,
          fit: BoxFit.cover,
          semanticLabel: service.name,
        ),
      );

  Widget _frame(Widget child) => AspectRatio(aspectRatio: 16 / 9, child: child);
}

/// No picture at all: the vehicle picture (scooter or bike), full width.
class ServiceBannerFallback extends StatelessWidget {
  const ServiceBannerFallback({super.key, required this.service});

  final GarageService service;

  @override
  Widget build(BuildContext context) {
    final bike = service.vehicleType == VehicleType.bike;
    return Image.asset(
      bike ? BrandAssets.bike : BrandAssets.scooter,
      fit: BoxFit.cover,
      semanticLabel: service.name,
      errorBuilder: (context, error, stack) => ColoredBox(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Center(
          child: ServiceThumb(category: service.category, size: 96),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('offer-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.error,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(14),
          bottomRight: Radius.circular(10),
        ),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

/// "₹499", with the crossed-out original price when there is a discount.
class _Price extends StatelessWidget {
  const _Price({required this.package, required this.from});

  final ServicePackage package;
  final bool from;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        if (from) Text('from', style: textTheme.bodySmall),
        Text(
          formatMoney(package.price),
          style: textTheme.titleMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (package.hasDiscount)
          Text(
            formatMoney(package.originalPrice!),
            style: textTheme.bodySmall?.copyWith(
              decoration: TextDecoration.lineThrough,
            ),
          ),
      ],
    );
  }
}
