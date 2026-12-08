import 'package:flutter/material.dart';

import '../../../core/widgets/brand_logo.dart';

/// The F&F hero banner of the customer Home: the supplied promotional picture
/// ("Two Wheeler Care at Your Home", the mechanic and the "Book a Service"
/// button) shown whole, with rounded corners, scaled to the available width so
/// it looks the same on every screen size. Tapping it opens [onBook].
class HomeHeroBanner extends StatelessWidget {
  const HomeHeroBanner({super.key, required this.onBook});

  /// The banner (its "Book a Service" button) was tapped.
  final VoidCallback onBook;

  /// Width / height of the picture (assets/images/home_hero.jpg).
  static const double aspectRatio = 2172 / 724;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              BrandAssets.homeHero,
              key: const ValueKey('home-banner'),
              fit: BoxFit.cover,
              semanticLabel: 'Two wheeler care at your home. A mechanic '
                  'servicing a motorcycle at a customer\'s doorstep.',
              errorBuilder: (context, error, stack) =>
                  const ColoredBox(color: Color(0xFF165BDA)),
            ),
            Semantics(
              button: true,
              label: 'Book a Service',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('hero-book'),
                  onTap: onBook,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
