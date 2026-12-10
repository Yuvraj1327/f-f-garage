import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';

/// The banner at the top of the admin dashboard: the supplied picture
/// ("Manage Your Garage Business - Bookings, Drivers, Services") shown whole,
/// with rounded corners, scaled to the available width. Tapping it opens
/// Services. If the picture is missing, a plain blue banner with the same words
/// is drawn instead, so the dashboard never breaks.
class AdminHomeBanner extends StatelessWidget {
  const AdminHomeBanner({super.key});

  /// Where the picture lives (bundled through `assets/images/`).
  static const String asset = 'assets/images/admin_home_banner.png';

  /// Width / height of the picture.
  static const double aspectRatio = 2243 / 701;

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
              asset,
              key: const ValueKey('admin-banner'),
              fit: BoxFit.cover,
              semanticLabel:
                  'Manage your garage business: bookings, drivers, services.',
              errorBuilder: (context, error, stack) => const _FallbackBanner(),
            ),
            Semantics(
              button: true,
              label: 'Manage services',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const ValueKey('admin-banner-action'),
                  onTap: () => context.go(AppRoutes.adminServices),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FallbackBanner extends StatelessWidget {
  const _FallbackBanner();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFEAF2FF), Color(0xFFBFD8FF)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manage Your\nGarage Business',
                      style: textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF0A2A6B),
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bookings • Drivers • Services',
                      style: textTheme.bodyMedium
                          ?.copyWith(color: const Color(0xFF475A7D)),
                    ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.two_wheeler, size: 56, color: Color(0xFF1D5BD8)),
          ],
        ),
      ),
    );
  }
}
