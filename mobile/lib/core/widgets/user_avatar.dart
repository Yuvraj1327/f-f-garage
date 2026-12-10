import 'package:flutter/material.dart';

/// A round picture of a person: their photo when they have one, otherwise the
/// first letter of their name. The letter is drawn underneath, so it shows while
/// the photo loads and stays if the photo cannot be loaded.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.radius = 28,
    this.backgroundColor,
    this.foregroundColor,
    this.border,
  });

  /// Used for the letter.
  final String name;
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final BoxBorder? border;

  String get _initial {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = imageUrl;
    final diameter = radius * 2;
    return ExcludeSemantics(
      child: Container(
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: backgroundColor ?? scheme.primaryContainer,
          border: border,
        ),
        child: ClipOval(
          child: SizedBox(
            width: diameter,
            height: diameter,
            child: Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                Center(
                  child: Text(
                    _initial,
                    style: TextStyle(
                      fontSize: radius * 0.95,
                      fontWeight: FontWeight.w700,
                      color: foregroundColor ?? scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                if (url != null && url.isNotEmpty)
                  Image.network(
                    url,
                    key: const ValueKey('user-avatar-image'),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    // The letter underneath stays visible when this fails.
                    errorBuilder: (context, error, stack) =>
                        const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
