import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Brand blues of the Home reference.
abstract final class HomeColors {
  static const Color blue = Color(0xFF1D5FE0);
  static const Color navy = Color(0xFF0B1F4B);
  static const Color softBlue = Color(0xFFE3EEFF);
  static const Color border = Color(0xFFE2EBF8);
}

/// The white, softly shadowed rounded card every Home section sits on.
class HomeCard extends StatelessWidget {
  const HomeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    this.color,
    this.radius = 16,
    this.margin = EdgeInsets.zero,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(radius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? (dark ? scheme.surfaceContainer : Colors.white),
        borderRadius: shape,
        border: Border.all(
          color: dark ? scheme.outlineVariant : HomeColors.border,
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
      child: Material(
        type: MaterialType.transparency,
        borderRadius: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// "🔥 Popular Services ........ See All ->" style heading.
class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle({
    super.key,
    required this.title,
    required this.icon,
    required this.iconColor,
    this.actionLabel,
    this.route,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final String? actionLabel;
  final String? route;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: dark ? null : HomeColors.navy,
                ),
              ),
            ),
          ),
          if (actionLabel != null && route != null)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => context.push(route!),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  children: [
                    Text(
                      actionLabel!,
                      style: textTheme.labelLarge?.copyWith(
                        color: HomeColors.blue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: HomeColors.blue,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
