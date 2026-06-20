import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/model/prompt_templates.dart';

/// Lets the user edit the per-action prompt instructions. The JSON envelope
/// and the language rule are added automatically and are not editable here, to
/// keep parsing and language behavior safe.
class PromptsScreen extends StatefulWidget {
  const PromptsScreen({super.key});

  @override
  State<PromptsScreen> createState() => _PromptsScreenState();
}

class _PromptsScreenState extends State<PromptsScreen> {
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    final t = context.read<SettingsCubit>().state.templates;
    _controllers = {
      'grammar': TextEditingController(text: t.grammar),
      'synonyms': TextEditingController(text: t.synonyms),
      'advice': TextEditingController(text: t.advice),
      'summary': TextEditingController(text: t.summary),
      'transform': TextEditingController(text: t.transform),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  PromptTemplates _current() => PromptTemplates(
    grammar: _controllers['grammar']!.text,
    synonyms: _controllers['synonyms']!.text,
    advice: _controllers['advice']!.text,
    summary: _controllers['summary']!.text,
    transform: _controllers['transform']!.text,
  );

  Future<void> _save() async {
    await context.read<SettingsCubit>().savePrompts(_current());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Prompts saved.')));
  }

  Future<void> _reset() async {
    await context.read<SettingsCubit>().resetPrompts();
    if (!mounted) return;
    const defaults = PromptTemplates.defaults;
    _controllers['grammar']!.text = defaults.grammar;
    _controllers['synonyms']!.text = defaults.synonyms;
    _controllers['advice']!.text = defaults.advice;
    _controllers['summary']!.text = defaults.summary;
    _controllers['transform']!.text = defaults.transform;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Defaults restored.')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prompts'),
        actions: [
          TextButton(onPressed: _reset, child: const Text('Reset')),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'These are the instructions sent to the model for each '
                'action. The JSON format and the language rule are added '
                'automatically.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              _field('Grammar & syntax', 'grammar'),
              _field('Synonyms & repetitions', 'synonyms'),
              _field('Advice', 'advice'),
              _field('Summary', 'summary'),
              _field('Free prompt (transform)', 'transform'),
              const SizedBox(height: 4),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String label, String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: _controllers[key],
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
