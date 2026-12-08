import 'package:flutter/material.dart';

/// Five stars with [rating] of them filled. Read-only; see [StarPicker] to choose.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.rating, this.size = 18});

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFF5A623);
    return Semantics(
      label: '$rating out of 5 stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(
                i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                size: size,
                color:
                    i <= rating ? gold : Theme.of(context).colorScheme.outline,
              ),
          ],
        ),
      ),
    );
  }
}

/// Tap a star to choose a rating from 1 to 5.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.rating, required this.onChanged});

  /// 0 when nothing is chosen yet.
  final int rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFF5A623);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            key: ValueKey('star-$i'),
            tooltip: '$i star${i == 1 ? '' : 's'}',
            iconSize: 36,
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged(i),
            icon: Icon(
              i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= rating ? gold : Theme.of(context).colorScheme.outline,
            ),
          ),
      ],
    );
  }
}
