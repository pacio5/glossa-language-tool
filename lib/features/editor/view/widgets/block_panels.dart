import 'package:flutter/material.dart';

/// Translate mode control bar: From/To language selectors + Translate button.
class TranslateControls extends StatelessWidget {
  const TranslateControls({
    required this.source,
    required this.target,
    required this.languages,
    required this.analyzing,
    required this.onSourceChanged,
    required this.onTargetChanged,
    required this.onTranslate,
    super.key,
  });

  /// Empty source means auto-detect.
  final String source;
  final String? target;
  final List<String> languages;
  final bool analyzing;
  final ValueChanged<String> onSourceChanged;
  final ValueChanged<String> onTargetChanged;
  final VoidCallback onTranslate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final targetValue = target != null && languages.contains(target)
        ? target
        : null;
    final canTranslate = !analyzing && targetValue != null;

    if (languages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'Add at least one language in Settings to translate.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: _LanguageDropdown(
              label: 'From',
              value: source,
              // Source allows auto-detect (empty value).
              options: ['', ...languages],
              onChanged: (l) => onSourceChanged(l ?? ''),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.arrow_forward, size: 16),
          ),
          Expanded(
            child: _LanguageDropdown(
              label: 'To',
              value: targetValue,
              options: languages,
              onChanged: (l) {
                if (l != null) onTargetChanged(l);
              },
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: canTranslate ? onTranslate : null,
            icon: analyzing
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.translate, size: 17),
            label: Text(analyzing ? 'Translating…' : 'Translate'),
          ),
        ],
      ),
    );
  }
}

/// Translate mode output sheet: read-only translation + Replace/Copy.
class TranslationSheet extends StatelessWidget {
  const TranslationSheet({
    required this.translation,
    required this.analyzing,
    required this.onReplace,
    required this.onCopy,
    super.key,
  });

  final String? translation;
  final bool analyzing;
  final VoidCallback onReplace;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: analyzing
                    ? const Center(child: CircularProgressIndicator())
                    : translation == null
                    ? Center(
                        child: Text(
                          'The translation will appear here.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        child: Text(
                          translation!,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.6,
                          ),
                        ),
                      ),
              ),
              if (translation != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onReplace,
                        icon: const Icon(Icons.swap_horiz, size: 17),
                        label: const Text('Replace text'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: onCopy,
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageDropdown extends StatelessWidget {
  const _LanguageDropdown({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final l in options)
          DropdownMenuItem(
            value: l,
            child: Text(l.isEmpty ? 'Automatic' : l),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

/// Summary mode panel: summary text + Insert/Copy.
class SummaryView extends StatelessWidget {
  const SummaryView({
    required this.summary,
    required this.analyzing,
    required this.onInsert,
    required this.onCopy,
    super.key,
  });

  final String? summary;
  final bool analyzing;
  final VoidCallback onInsert;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (analyzing) return const _PanelLoading();
    if (summary == null) {
      return const _PanelHint('Press "Summarize" to generate the summary.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(summary!, style: theme.textTheme.bodyMedium),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: onInsert,
                icon: const Icon(Icons.south, size: 17),
                label: const Text('Insert below'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy'),
            ),
          ],
        ),
      ],
    );
  }
}

/// Free prompt mode panel: instruction + preview + apply.
class FreeformView extends StatelessWidget {
  const FreeformView({
    required this.controller,
    required this.preview,
    required this.analyzing,
    required this.onTransform,
    required this.onApply,
    required this.onCancel,
    super.key,
  });

  final TextEditingController controller;
  final String? preview;
  final bool analyzing;
  final ValueChanged<String> onTransform;
  final VoidCallback onApply;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Instruction',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'E.g. "make it more formal", "translate to Spanish"',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onSubmitted: onTransform,
        ),
        const SizedBox(height: 9),
        FilledButton.icon(
          onPressed: analyzing ? null : () => onTransform(controller.text),
          icon: analyzing
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_fix_high, size: 17),
          label: Text(analyzing ? 'Transforming…' : 'Transform'),
        ),
        if (preview != null) ...[
          const SizedBox(height: 16),
          Text(
            'Preview',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border.all(color: theme.dividerColor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(preview!, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onApply,
                  child: const Text('Apply all'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onCancel,
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _PanelLoading extends StatelessWidget {
  const _PanelLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class _PanelHint extends StatelessWidget {
  const _PanelHint(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
  }
}
