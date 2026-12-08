import 'package:flutter/material.dart';

import '../../../core/widgets/brand_ui.dart';
import 'home_style.dart';

/// Header of the customer Home: the F&F logo and name, the round cart /
/// notification / profile buttons, then the greeting. A pale-blue gradient with
/// rounded bottom corners and a faint scooter; it runs edge to edge and scrolls
/// away with the page. Sizes follow the screen width.
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.name});

  /// Shown after "Hello,".
  final String name;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final s = headerScale(context);
    final navy = dark ? Colors.white : HomeColors.navy;
    final muted = dark ? scheme.onSurfaceVariant : const Color(0xFF475569);

    return KeyedSubtree(
      key: const ValueKey('home-header'),
      child: PageHeader(
        compact: true,
        bottomPadding: 10,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(child: BrandLockup(compact: true)),
                HeaderActions(compact: true),
              ],
            ),
            SizedBox(height: 8 * s),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'Hello, $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.headlineSmall?.copyWith(
                      fontSize: 21 * s,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                ),
                SizedBox(width: 6 * s),
                Text('👋', style: TextStyle(fontSize: 19 * s)),
              ],
            ),
            SizedBox(height: 0),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: media.size.width * 0.74),
              child: Text(
                'Doorstep bike & scooter servicing.',
                style: textTheme.bodyMedium?.copyWith(
                  fontSize: 13 * s,
                  height: 1.25,
                  color: muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
