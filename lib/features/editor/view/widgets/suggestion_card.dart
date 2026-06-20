import 'package:flutter/material.dart';
import 'package:glossa/features/editor/model/editor_models.dart';

/// Card for an item in the panel: category, severity, explanation,
/// original→correction and accept/reject actions.
class SuggestionCard extends StatelessWidget {
  const SuggestionCard({
    required this.suggestion,
    required this.focused,
    required this.onAccept,
    required this.onReject,
    required this.onTap,
    super.key,
  });

  final Suggestion suggestion;
  final bool focused;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cat = suggestion.category;
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: focused ? cat.color : theme.dividerColor,
          width: focused ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(radius: 4, backgroundColor: cat.color),
                  const SizedBox(width: 7),
                  Text(cat.label, style: theme.textTheme.labelMedium),
                  const Spacer(),
                  _SeverityChip(
                    severity: suggestion.severity,
                    color: cat.color,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                suggestion.explanation,
                style: theme.textTheme.bodySmall,
              ),
              if (suggestion.hasReplacement) ...[
                const SizedBox(height: 9),
                _ReplacementRow(
                  original: suggestion.original,
                  replacement: suggestion.replacement,
                  tint: cat.color,
                ),
              ],
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: onAccept,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      child: const Text('Accept'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: const Text('Ignore'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeverityChip extends StatelessWidget {
  const _SeverityChip({required this.severity, required this.color});

  final Severity severity;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        severity.label,
        style: theme.textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

class _ReplacementRow extends StatelessWidget {
  const _ReplacementRow({
    required this.original,
    required this.replacement,
    required this.tint,
  });

  final String original;
  final String replacement;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFeatures: const [],
      height: 1.3,
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 7,
      runSpacing: 4,
      children: [
        Text(
          original,
          style: mono?.copyWith(
            decoration: TextDecoration.lineThrough,
            color: theme.colorScheme.error,
          ),
        ),
        Icon(Icons.arrow_forward, size: 13, color: theme.hintColor),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(replacement, style: mono),
        ),
      ],
    );
  }
}
