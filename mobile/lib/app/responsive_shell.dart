import 'package:flutter/material.dart';

/// Wraps every screen with three app-wide behaviours:
///  * content never stretches wider than [maxContentWidth] (tablets, web), unless
///    [fullWidth] says the screen lays itself out for wide windows (the admin
///    sidebar layout),
///  * text scaling is clamped so very large system fonts stay usable
///    (still honouring the user's setting up to [maxTextScale]),
///  * tapping outside a text field closes the keyboard.
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({super.key, required this.child, this.fullWidth = false});

  final Widget child;

  /// True for screens that handle wide windows themselves.
  final bool fullWidth;

  static const double maxContentWidth = 720;
  static const double maxTextScale = 1.6;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaler = media.textScaler.clamp(
      minScaleFactor: 0.85,
      maxScaleFactor: maxTextScale,
    );
    return MediaQuery(
      data: media.copyWith(textScaler: scaler),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        // The same widgets either way, so switching never remounts the pages.
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: fullWidth ? double.infinity : maxContentWidth,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
