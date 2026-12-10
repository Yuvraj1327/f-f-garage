import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/widgets/brand_logo.dart';

class _Slide {
  const _Slide({
    required this.title,
    required this.subtitle,
    required this.action,
    required this.route,
    required this.image,
  });

  final String title;
  final String subtitle;
  final String action;
  final String route;
  final String image;
}

const List<_Slide> _slides = [
  _Slide(
    title: 'Grow Your\nGarage Business',
    subtitle: 'Manage bookings, drivers\nand services in one place.',
    action: 'Manage Services',
    route: AppRoutes.adminServices,
    image: 'assets/images/services/book_mechanic_square.jpg',
  ),
  _Slide(
    title: 'Keep Every\nBooking Moving',
    subtitle: 'Confirm jobs and assign\na driver in a few taps.',
    action: 'View Bookings',
    route: AppRoutes.adminBookings,
    image: BrandAssets.scooter,
  ),
  _Slide(
    title: 'Reward Your\nCustomers',
    subtitle: 'Create coupons and offers\nthey will love.',
    action: 'Manage Coupons',
    route: AppRoutes.adminCoupons,
    image: BrandAssets.bike,
  ),
];

/// The blue promotional banner at the top of the admin dashboard: a few
/// swipeable slides, each with a button into the matching admin screen, and
/// page dots underneath.
class AdminHeroCarousel extends StatefulWidget {
  const AdminHeroCarousel({super.key});

  @override
  State<AdminHeroCarousel> createState() => _AdminHeroCarouselState();
}

class _AdminHeroCarouselState extends State<AdminHeroCarousel> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SizedBox(
          height: 164,
          child: PageView.builder(
            key: const ValueKey('admin-hero'),
            controller: _controller,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => _SlideCard(slide: _slides[i]),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          key: const ValueKey('admin-hero-dots'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: i == _page ? scheme.primary : scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _SlideCard extends StatelessWidget {
  const _SlideCard({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF0A3A8C), Color(0xFF1D5BD8), Color(0xFF3B82F6)],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The picture fades into the blue from its left edge.
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: 190,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  colors: [Colors.transparent, Colors.black],
                  stops: [0, 0.55],
                ).createShader(rect),
                child: Image.asset(
                  slide.image,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, stack) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 120, 16),
              // Scales the text block down on a narrow or short banner
              // instead of overflowing.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        slide.title,
                        style: textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        slide.subtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const ValueKey('admin-hero-action'),
                            onTap: () => context.go(slide.route),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 9),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      slide.action,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.labelLarge?.copyWith(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(Icons.arrow_forward,
                                      size: 16, color: scheme.primary),
                                ],
                              ),
                            ),
                          ),
                        ),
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
