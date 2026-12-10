import 'package:flutter/material.dart';

/// "or" divider followed by the "Continue with Google" button, shared by the
/// customer sign-in and sign-up screens.
///
/// Uses the Material "G" glyph. Swap in Google's official logo asset if you
/// need to follow Google's branding guidelines to the letter.
class GoogleSignInSection extends StatelessWidget {
  const GoogleSignInSection({
    super.key,
    required this.busy,
    required this.onPressed,
  });

  /// True while any sign-in on the screen is in progress (disables the button).
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or',
                  style: textTheme.bodySmall?.copyWith(color: muted)),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const ValueKey('google-sign-in'),
          onPressed: busy ? null : onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            side: BorderSide(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          icon: const _GoogleG(),
          label: const Text('Continue with Google'),
        ),
      ],
    );
  }
}

/// A four-colour "G" drawn from text, so no extra image asset is needed.
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  static const _gradient = SweepGradient(
    colors: [
      Color(0xFF4285F4), // blue
      Color(0xFF4285F4),
      Color(0xFF34A853), // green
      Color(0xFF34A853),
      Color(0xFFFBBC05), // yellow
      Color(0xFFFBBC05),
      Color(0xFFEA4335), // red
      Color(0xFFEA4335),
      Color(0xFF4285F4),
    ],
    stops: [0, 0.12, 0.12, 0.37, 0.37, 0.55, 0.55, 0.97, 0.97],
  );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => _gradient.createShader(bounds),
        child: const Text(
          'G',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 24,
            height: 1,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
