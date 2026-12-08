import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_routes.dart';
import '../../features/booking/presentation/cart_bar.dart';
import '../../features/notifications/presentation/notification_bell.dart';
import 'brand_logo.dart';

/// Shared pieces of the customer screens' look (the UI reference): the F&F
/// logo lock-up, the round header buttons, the pale-blue and the deep-blue
/// headers. Sizes follow the screen width so they fit narrow and wide phones.

/// 1.0 on a 390dp phone; narrower and wider screens scale it a little.
double headerScale(BuildContext context) =>
    (MediaQuery.of(context).size.width / 390).clamp(0.85, 1.25);

/// Style of the round white header buttons (cart, bell, profile).
ButtonStyle headerCircleStyle(
  BuildContext context, {
  Color? foreground,
  bool onBlue = false,
  bool compact = false,
}) {
  final scheme = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  final s = headerScale(context) * (compact ? 0.86 : 1);
  return IconButton.styleFrom(
    backgroundColor: onBlue
        ? Colors.white.withValues(alpha: 0.16)
        : (dark ? scheme.surfaceContainerHighest : Colors.white),
    foregroundColor:
        foreground ?? (dark ? Colors.white : const Color(0xFF0B1F4B)),
    shadowColor: const Color(0x331D4ED8),
    elevation: onBlue ? 0 : 3,
    fixedSize: Size.square(42 * s),
    minimumSize: Size.square(42 * s),
    padding: EdgeInsets.zero,
    shape: const CircleBorder(),
  );
}

/// Logo, a thin divider, "F&F Garage" and "Two Wheeler Service".
class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.onBlue = false,
    this.divider = true,
    this.compact = false,
  });

  /// White text, for use on the deep-blue header.
  final bool onBlue;
  final bool divider;

  /// A smaller logo and name, for headers that should stay short.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = headerScale(context) * (compact ? 0.8 : 1);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final navy = onBlue || dark ? Colors.white : const Color(0xFF0B1F4B);
    final muted = onBlue
        ? Colors.white.withValues(alpha: 0.85)
        : (dark
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : const Color(0xFF475569));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandLogo(size: 48 * s),
        SizedBox(width: 10 * s),
        if (divider) ...[
          Container(
              width: 1, height: 40 * s, color: navy.withValues(alpha: 0.18)),
          SizedBox(width: 10 * s),
        ],
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'F&F Garage',
                  maxLines: 1,
                  style: textTheme.titleLarge?.copyWith(
                    fontSize: 22 * s,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: navy,
                  ),
                ),
                Text(
                  'Two Wheeler Service',
                  maxLines: 1,
                  style: textTheme.bodyMedium?.copyWith(
                    fontSize: 13 * s,
                    height: 1.2,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The round cart / notification / profile buttons at the right of a header.
/// [cart] and [profile] can be left out where the screen has no use for them.
class HeaderActions extends StatelessWidget {
  const HeaderActions({
    super.key,
    this.cart = true,
    this.profile = true,
    this.onBlue = false,
    this.compact = false,
  });

  final bool cart;
  final bool profile;
  final bool onBlue;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = headerScale(context) * (compact ? 0.86 : 1);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final navy = onBlue || dark ? Colors.white : const Color(0xFF0B1F4B);
    final style = headerCircleStyle(context, onBlue: onBlue, compact: compact);
    final iconSize = 24.0 * s;
    final gap = SizedBox(width: 8 * s);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (cart) ...[
          CartIconButton(style: style, iconSize: iconSize, iconColor: navy),
          gap,
        ],
        NotificationBell(
          style: style,
          iconSize: iconSize,
          iconColor: navy,
          dotBadge: true,
        ),
        if (profile) ...[
          gap,
          IconButton(
            key: const ValueKey('header-profile'),
            tooltip: 'Profile',
            style: style,
            iconSize: iconSize,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.go(AppRoutes.profile),
          ),
        ],
      ],
    );
  }
}

/// The picture behind every page header: a pale-blue sky with a soft hill and
/// a line-art scooter at the right (assets/images/header_bg.jpg). It is cropped
/// to fill the header, always keeping the scooter in view.
class HeaderBackground extends StatelessWidget {
  const HeaderBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ExcludeSemantics(
        child: Image.asset(
          BrandAssets.headerBg,
          fit: BoxFit.cover,
          alignment: Alignment.centerRight,
          errorBuilder: (context, error, stack) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// The top of a page: the header picture with rounded bottom corners, under
/// the status bar. Put the logo, buttons and title in [child]. [compact] trims
/// the padding for a shorter header.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.child,
    this.bottomPadding = 14,
    this.compact = false,
    this.safeTop = true,
  });

  final Widget child;
  final double bottomPadding;
  final bool compact;

  /// Leave room for the status bar (false when something above already does).
  final bool safeTop;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final s = headerScale(context);
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [scheme.surfaceContainerHigh, scheme.surface]
              : const [Color(0xFFEAF3FF), Color(0xFFFFFFFF), Color(0xFFDCEBFF)],
          stops: dark ? null : const [0, 0.5, 1],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Stack(
        children: [
          if (!dark) const HeaderBackground(),
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              (safeTop ? media.padding.top : 0) + (compact ? 6 : 10) * s,
              16,
              bottomPadding * s,
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}
