import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/brand_logo.dart';
import 'home_style.dart';

/// "Why Choose F&F Garage": the four reasons in one row.
class WhyChooseSection extends StatelessWidget {
  const WhyChooseSection({super.key});

  static const _items = <(IconData, String)>[
    (Icons.local_shipping_outlined, 'Doorstep\nConvenience'),
    (Icons.verified_outlined, 'Verified\nMechanics'),
    (Icons.paid_outlined, 'Transparent\nPricing'),
    (Icons.shield_outlined, 'Quality\nService'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      key: const ValueKey('promo-why-choose'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HomeSectionTitle(
          title: 'Why Choose F&F Garage',
          icon: Icons.verified_user,
          iconColor: HomeColors.blue,
        ),
        // Four equal columns: round icon over a centred two-line label.
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final item in _items)
              Expanded(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: HomeColors.softBlue,
                      child: Icon(item.$1, size: 24, color: HomeColors.blue),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: dark ? null : HomeColors.navy,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// "Reliable scooter servicing": the scooter-repair picture with a short pitch
/// and a shortcut to the service list.
class ScooterServiceSection extends StatelessWidget {
  const ScooterServiceSection({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const ValueKey('promo-scooter'),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              const _PromoImage(
                asset: BrandAssets.promoScooter,
                imageKey: ValueKey('promo-scooter-image'),
                label: 'A mechanic servicing a scooter in a bright garage',
              ),
              Positioned(
                left: 12,
                top: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: Text(
                      'SCOOTER CARE',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text('Reliable scooter servicing',
                      style: textTheme.titleLarge),
                ),
                const SizedBox(height: 6),
                Text(
                  'From oil changes to brake checks, we keep your scooter '
                  'running smoothly, right outside your home.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                const _CheckLine('Genuine parts and clear service packages'),
                const _CheckLine('Live tracking from booking to completion'),
                const _CheckLine('Pay securely once the work is done'),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  key: const ValueKey('promo-scooter-cta'),
                  onPressed: () => context.push(AppRoutes.browseServices),
                  icon: const Icon(Icons.two_wheeler),
                  label: const Text('View services'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 16:9 picture shown whole (the files are 16:9, so nothing is cropped).
class _PromoImage extends StatelessWidget {
  const _PromoImage({
    required this.asset,
    required this.imageKey,
    required this.label,
  });

  final String asset;
  final Key imageKey;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Image.asset(
        asset,
        key: imageKey,
        fit: BoxFit.cover,
        semanticLabel: label,
        errorBuilder: (context, error, stack) => const ColoredBox(
          color: AppColors.primarySoft,
          child: Center(
            child: Icon(Icons.two_wheeler, size: 56, color: AppColors.primary),
          ),
        ),
      ),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.check_circle, size: 18, color: AppColors.success),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
