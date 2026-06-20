import 'package:flutter/material.dart';

/// Circular badge of the text score (0–100), color by threshold.
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({required this.score, this.compact = false, super.key});

  final int score;

  /// On narrow screens shows only the ring, without label.
  final bool compact;

  Color _color(ThemeData theme) {
    if (score >= 85) return theme.colorScheme.primary;
    if (score >= 65) return const Color(0xFFC9921F); // amber
    return const Color(0xFFC0392B); // red
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _color(theme);
    return Row(
      children: [
        SizedBox(
          width: 34,
          height: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: score / 100,
                  strokeWidth: 4,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ),
              Text(
                '$score',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (!compact) ...[
          const SizedBox(width: 6),
          Text(
            'Score',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
